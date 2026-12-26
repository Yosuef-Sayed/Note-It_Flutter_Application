import 'dart:io';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:llamadart/llamadart.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../domain/services/organizer_contract.dart';
import '../../domain/services/transcript_gate.dart';
import '../model_management/device_profile.dart';
import '../model_management/model_catalog.dart';
import '../model_management/model_manager.dart';
import 'ai_gate.dart';
import 'organizer_prompt.dart';
import 'prompt_memory.dart';

enum AiUnavailableReason { noSpeechModel, noOrganizerModel, noScannerModel, insufficientMemory }

class AiUnavailable implements Exception {
  const AiUnavailable(this.reason);
  final AiUnavailableReason reason;

  /// What to tell the person: which model is missing, or that memory is low.
  String get message => switch (reason) {
    AiUnavailableReason.noSpeechModel => 'capture_need_whisper'.tr,
    AiUnavailableReason.noOrganizerModel => 'capture_need_llm'.tr,
    AiUnavailableReason.noScannerModel => 'scan_need_model'.tr,
    AiUnavailableReason.insufficientMemory => 'ai_low_memory'.tr,
  };
  @override
  String toString() => 'AiUnavailable($reason)';
}

/// Offline text actions offered by the editor's AI toolbar.
enum AssistAction { summarize, rewrite, expand, fixGrammar, clarify }

abstract interface class Transcriber {
  /// The raw words heard in [wavPath]. Whether they make sense is for
  /// [TranscriptGate] to say.
  Future<String> transcribe(String wavPath, {String language = 'auto', void Function(int)? onProgress});
}

abstract interface class Organizer {
  Future<OrganizerResult> organize(TranscriptCheck check, OrganizerContext context);

  /// [onText] receives the answer as it is written.
  Future<String> assist(AssistAction action, String text, {void Function(String)? onText});
}

/// Threads for a model: the fast cores. A slow core holds the others up, as
/// each step waits for the last thread to finish.
int aiThreads(DeviceProfile d) => d.fastCores >= 2 ? math.min(d.fastCores, 6) : math.max(2, math.min(4, d.cores ~/ 2));

/// Path of [part], after making sure the file is there and that the phone has
/// the memory for it right now.
Future<(String, DeviceProfile)> readyToLoad(
  ModelManager models,
  ModelPart? part,
  AiUnavailableReason missing, {
  int extraMb = 0,
}) async {
  if (!models.partInstalled(part)) throw AiUnavailable(missing);
  final live = await models.device.refresh();
  if (!MemoryPolicy.canLoadNow(part!.peakRamMb + extraMb, live)) {
    throw const AiUnavailable(AiUnavailableReason.insufficientMemory);
  }
  final path = await models.pathFor(part);
  if (!await File(path).exists()) throw AiUnavailable(missing);
  return (path, live);
}

/// whisper.cpp via whisper_ggml, in a background isolate inside the plugin.
class WhisperTranscriber implements Transcriber {
  WhisperTranscriber(this._models);
  final ModelManager _models;

  @override
  Future<String> transcribe(String wavPath, {String language = 'auto', void Function(int)? onProgress}) =>
      AiGate.instance.run(() async {
        final option = _models.active(ModelKind.speech);
        final (path, live) = await readyToLoad(_models, option?.main, AiUnavailableReason.noSpeechModel);
        final vad = option!.part(PartRole.voiceActivity);
        final whisper = Whisper(model: WhisperModel.base, modelDir: File(path).parent.path);
        try {
          final res = await whisper.transcribe(
            transcribeRequest: TranscribeRequest(
              audio: wavPath,
              language: language,
              threads: aiThreads(live),
              isNoTimestamps: true,
              suppressNonSpeechTokens: true,
              // Cuts out silence. Whisper was trained on subtitles, and fills
              // silence with things subtitles say.
              vadModelPath: vad == null ? null : await _models.pathFor(vad),
              vadSpeechPadMs: 120,
              // Each half minute is heard on its own: a mistake in one can't
              // repeat itself through the rest. No initial prompt either; its
              // words tend to turn up in the transcript.
              maxContext: 0,
            ),
            modelPath: path,
            onProgress: onProgress,
          );
          return res.text;
        } finally {
          await whisper.releaseModel();
        }
      });
}

/// llama.cpp via llamadart, in its worker isolate.
class LlamaOrganizer implements Organizer {
  LlamaOrganizer(this._models, {PromptMemory? memory}) : _memory = memory ?? PromptMemory(sl<FileStorage>());
  final ModelManager _models;
  final PromptMemory _memory;

  static const _context = 4096;
  static final _arabicLetters = RegExp(r'[\u0621-\u064A]');

  /// The half of [option] that does the job for [language].
  static ModelPart partFor(ModelOption option, SpokenLanguage language, {required bool sorting}) {
    final arabic = switch (language) {
      SpokenLanguage.arabic || SpokenLanguage.mixed || SpokenLanguage.arabizi => true,
      _ => sorting && option.arabicSortsAll,
    };
    return (arabic ? option.part(PartRole.arabic) : null) ?? option.main;
  }

  /// Loads the half of the organizer for [language], runs [job] and frees the
  /// memory again.
  Future<T> _with<T>(SpokenLanguage language, Future<T> Function(LlamaEngine, ModelPart) job, {bool sorting = false}) =>
      AiGate.instance.run(() async {
        final option = _models.active(ModelKind.organizer);
        final part = option == null ? null : partFor(option, language, sorting: sorting);
        final (path, live) = await readyToLoad(_models, part, AiUnavailableReason.noOrganizerModel);
        final engine = await LlamaEngine.load(
          LlamaModel(ModelSource.path(path)),
          params: ModelParams(
            contextSize: _context,
            numberOfThreads: aiThreads(live),
            numberOfThreadsBatch: aiThreads(live),
            gpuLayers: 0,
            preferredBackend: GpuBackend.cpu,
          ),
        );
        try {
          return await job(engine, part!);
        } finally {
          await engine.dispose();
        }
      });

  @override
  Future<OrganizerResult> organize(TranscriptCheck check, OrganizerContext context) =>
      _with(check.language, (engine, part) async {
        await _prepare(engine, part, check.language);
        return organizeWith(engine, check, context);
      }, sorting: true);

  /// Has the chosen model read its instructions, so that the first recording
  /// doesn't wait for it. Does nothing when that was done before.
  Future<void> warmUp() async {
    try {
      for (final language in [SpokenLanguage.arabic, SpokenLanguage.english]) {
        await _with(language, (engine, part) => _prepare(engine, part, language), sorting: true);
      }
    } on Exception {
      // No model, or no memory for it now. The first recording does it then.
    }
  }

  Future<void> _prepare(LlamaEngine engine, ModelPart part, SpokenLanguage language) async => _memory.prepare(
    engine,
    model: part.id,
    use: arabicExamples(language) ? 'ar' : 'en',
    prefix: await organizerPrefix(engine, language),
  );

  static String _instruction(AssistAction a) => switch (a) {
    AssistAction.summarize => 'Summarize the text in a few short sentences.',
    AssistAction.rewrite => 'Rewrite the text so it reads naturally. Do not change its meaning.',
    AssistAction.expand => 'Develop the text: explain its points more fully. Do not invent facts, names or numbers.',
    AssistAction.fixGrammar => 'Correct spelling, grammar and punctuation. Change nothing else.',
    AssistAction.clarify => 'Make the text clearer and better organized. Keep every fact, name and number.',
  };

  @override
  Future<String> assist(AssistAction action, String text, {void Function(String)? onText}) {
    // The answer needs room in the same memory as the question. Longer texts
    // are worked through in pieces, which used to fail with "something went
    // wrong" once a note was longer than about a page.
    final parts = OrganizerValidator.chunk(text, maxChars: action == AssistAction.expand ? 1200 : 2200);
    return _with(TranscriptGate.detect(text), (engine, _) async {
      final done = <String>[];
      for (final part in parts) {
        final out = await _write(engine, action, part, (s) => onText?.call([...done, s].join('\n\n')));
        // An empty answer must not make a piece of the text disappear.
        done.add(out.isEmpty && action != AssistAction.summarize ? part : out);
      }
      final all = done.where((s) => s.isNotEmpty).join('\n\n');
      if (action != AssistAction.summarize || parts.length < 3) return all;
      final shorter = await _write(engine, action, all.length > 4000 ? all.substring(0, 4000) : all, onText);
      return shorter.isEmpty ? all : shorter;
    });
  }

  Future<String> _write(LlamaEngine engine, AssistAction action, String text, void Function(String)? onText) async {
    final arabic = _arabicLetters.hasMatch(text);
    final out = StringBuffer();
    final stream = engine.create(
      [
        LlamaChatMessage.fromText(
          role: LlamaChatRole.system,
          text:
              '${_instruction(action)} Write in ${arabic ? 'Arabic, in the same dialect as the text' : 'the language of the text'}. '
              'Reply with the resulting text only, without an introduction or remarks.',
        ),
        LlamaChatMessage.fromText(role: LlamaChatRole.user, text: text),
      ],
      params: const GenerationParams(maxTokens: 1500, temp: 0.2, topP: 0.9, penalty: 1.05),
      enableThinking: false,
    );
    await for (final chunk in stream) {
      final piece = chunk.choices.firstOrNull?.delta.content;
      if (piece == null || piece.isEmpty) continue;
      out.write(piece);
      onText?.call(tidy('$out'));
    }
    return tidy('$out');
  }

  /// Removes what models put around an answer: thoughts, code fences and
  /// quotation marks.
  static String tidy(String raw) {
    var s = raw.replaceAll(RegExp(r'<think>.*?(</think>|$)', dotAll: true), '').trim();
    final fence = RegExp(r'^```\w*\n(.*?)\n?```$', dotAll: true).firstMatch(s);
    if (fence != null) s = fence[1]!.trim();
    if (s.length > 1 && s.startsWith('"') && s.endsWith('"') && !s.substring(1, s.length - 1).contains('"')) {
      s = s.substring(1, s.length - 1).trim();
    }
    return OrganizerValidator.clean(s, 12000);
  }
}
