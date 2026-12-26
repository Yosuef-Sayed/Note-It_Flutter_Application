import 'dart:io';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:llamadart/llamadart.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../domain/entities/entities.dart';
import '../../domain/services/organizer_contract.dart';
import '../model_management/device_profile.dart';
import '../model_management/model_manager.dart';

class AiUnavailable implements Exception {
  const AiUnavailable(this.reason);
  final AiUnavailableReason reason;

  /// What to tell the person: which model is missing, or that memory is low.
  String get message => switch (reason) {
    AiUnavailableReason.noSpeechModel => 'capture_need_whisper'.tr,
    AiUnavailableReason.noOrganizerModel || AiUnavailableReason.noTranslatorModel => 'capture_need_llm'.tr,
    AiUnavailableReason.insufficientMemory => 'ai_low_memory'.tr,
  };
  @override
  String toString() => 'AiUnavailable($reason)';
}

enum AiUnavailableReason { noSpeechModel, noOrganizerModel, noTranslatorModel, insufficientMemory }

/// Offline text actions offered by the editor's AI toolbar.
enum AssistAction { summarize, rewrite, expand, fixGrammar, clarify }

class TranscriptResult {
  const TranscriptResult(this.text, this.language);
  final String text;
  final String? language;
}

abstract interface class Transcriber {
  Future<TranscriptResult> transcribe(String wavPath, {String language = 'auto', void Function(int)? onProgress});
}

abstract interface class Organizer {
  /// [reminderSource] = the person's own words (e.g. the Arabic original when
  /// [text] is a translation), used to confirm explicit reminder requests.
  Future<List<OrganizedItem>> organize(String text, LocalDate today, {String? reminderSource, int weekStart = 6});
  Future<String> summarize(String text);
  Future<String> assist(AssistAction action, String text);
}

int _threads(DeviceProfile d) => math.max(2, math.min(6, d.cores - 2));

/// whisper.cpp via whisper_ggml. Inference runs in a background isolate
/// inside the plugin (`Isolate.run`), so the UI stays responsive.
class WhisperTranscriber implements Transcriber {
  WhisperTranscriber(this._models);
  final ModelManager _models;

  @override
  Future<TranscriptResult> transcribe(
    String wavPath, {
    String language = 'auto',
    void Function(int)? onProgress,
  }) async {
    final spec = _models.activeSpeech;
    if (spec == null) throw const AiUnavailable(AiUnavailableReason.noSpeechModel);
    final live = await _models.device.refresh();
    if (!MemoryPolicy.canLoadNow(spec, live)) throw const AiUnavailable(AiUnavailableReason.insufficientMemory);
    final path = await _models.pathFor(spec);
    if (!await File(path).exists()) throw const AiUnavailable(AiUnavailableReason.noSpeechModel);

    final whisper = Whisper(model: WhisperModel.base, modelDir: File(path).parent.path);
    try {
      final res = await whisper.transcribe(
        transcribeRequest: TranscribeRequest(
          audio: wavPath,
          language: language,
          threads: _threads(live),
          isNoTimestamps: true,
          suppressNonSpeechTokens: true,
          // Bias decoding toward the mixed Arabic/English vocabulary people
          // actually use in notes.
          initialPrompt: language == 'ar' ? 'ملاحظات ومهام: لازم، بكرة، يوم الجمعة.' : null,
        ),
        modelPath: path,
        onProgress: onProgress,
      );
      return TranscriptResult(_cleanTranscript(res.text), language == 'auto' ? null : language);
    } finally {
      // Free model memory before the organizer loads.
      await whisper.releaseModel();
    }
  }

  static String _cleanTranscript(String raw) => raw
      .replaceAll(RegExp(r'\[(BLANK_AUDIO|MUSIC|NOISE|SILENCE|.*?inaudible.*?)\]', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// llama.cpp via llamadart, constrained to [organizerSchema] by a grammar
/// generated from the JSON schema. Runs in llamadart's worker isolate.
class LlamaOrganizer implements Organizer {
  LlamaOrganizer(this._models);
  final ModelManager _models;

  /// Long inputs are chunked to fit; 4K tokens leaves room for prompt,
  /// few-shot example and a full JSON answer.
  static const _ctx = 4096;

  Future<LlamaEngine> _load() async {
    final spec = _models.activeOrganizer;
    if (spec == null) throw const AiUnavailable(AiUnavailableReason.noOrganizerModel);
    final live = await _models.device.refresh();
    if (!MemoryPolicy.canLoadNow(spec, live)) throw const AiUnavailable(AiUnavailableReason.insufficientMemory);
    final path = await _models.pathFor(spec);
    if (!await File(path).exists()) throw const AiUnavailable(AiUnavailableReason.noOrganizerModel);
    return LlamaEngine.load(
      LlamaModel(ModelSource.path(path)),
      params: ModelParams(
        contextSize: _ctx,
        numberOfThreads: _threads(live),
        numberOfThreadsBatch: _threads(live),
        gpuLayers: 0,
        preferredBackend: GpuBackend.cpu,
      ),
    );
  }

  bool get _isQwen3 => _models.activeOrganizer?.id.startsWith('qwen3') ?? false;

  @override
  Future<List<OrganizedItem>> organize(
    String transcript,
    LocalDate today, {
    String? reminderSource,
    int weekStart = 6,
  }) async {
    final engine = await _load();
    try {
      final items = <OrganizedItem>[];
      for (final chunk in OrganizerValidator.chunk(transcript)) {
        final output = LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(
          schema: organizerSchema,
          decoder: (j) => j,
          name: 'organized_items',
        );
        Map<String, dynamic>? json;
        try {
          json = await engine.createStructuredJson<Map<String, dynamic>>(
            [
              LlamaChatMessage.fromText(role: LlamaChatRole.system, text: organizerSystemPrompt),
              LlamaChatMessage.fromText(role: LlamaChatRole.user, text: organizerExampleUser),
              LlamaChatMessage.fromText(role: LlamaChatRole.assistant, text: organizerExampleAssistant),
              LlamaChatMessage.fromText(role: LlamaChatRole.user, text: chunk),
            ],
            output: output,
            params: const GenerationParams(maxTokens: 1800, temp: 0.1, topP: 0.9),
            enableThinking: !_isQwen3 ? true : false,
          );
        } catch (_) {
          json = null; // validator falls back to a note for this chunk
        }
        items.addAll(
          OrganizerValidator.validate(
            json,
            chunk,
            today,
            reminderSource: reminderSource ?? chunk,
            weekStart: weekStart,
          ),
        );
      }
      return items;
    } finally {
      await engine.dispose();
    }
  }

  static const _summarySchema = {
    'type': 'object',
    'properties': {
      'summary': {'type': 'string', 'maxLength': 800},
    },
    'required': ['summary'],
  };

  @override
  Future<String> summarize(String text) async {
    final engine = await _load();
    try {
      final input = text.length > 4500 ? text.substring(0, 4500) : text;
      final r = await engine.createStructuredJson<Map<String, dynamic>>(
        [
          LlamaChatMessage.fromText(
            role: LlamaChatRole.system,
            text: 'Summarize the note in 2-4 short sentences in the same language as the note. Return JSON.',
          ),
          LlamaChatMessage.fromText(role: LlamaChatRole.user, text: input),
        ],
        output: LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(schema: _summarySchema, decoder: (j) => j),
        params: const GenerationParams(maxTokens: 400, temp: 0.2),
        enableThinking: !_isQwen3,
      );
      final s = r['summary'];
      return s is String ? s.trim() : '';
    } finally {
      await engine.dispose();
    }
  }

  static const _assistSchema = {
    'type': 'object',
    'properties': {
      'text': {'type': 'string', 'maxLength': 6000},
    },
    'required': ['text'],
  };

  static String _instruction(AssistAction a) => switch (a) {
    AssistAction.summarize => 'Summarize the text in a few short sentences.',
    AssistAction.rewrite => 'Rewrite the text more clearly and naturally without changing its meaning.',
    AssistAction.expand => 'Expand and explain the text with helpful detail, keeping the original intent.',
    AssistAction.fixGrammar => 'Fix spelling, grammar and punctuation only. Keep the wording otherwise identical.',
    AssistAction.clarify => 'Improve clarity and structure. Keep all facts, names and numbers.',
  };

  @override
  Future<String> assist(AssistAction action, String text) async {
    final engine = await _load();
    try {
      final input = text.length > 6000 ? text.substring(0, 6000) : text;
      final r = await engine.createStructuredJson<Map<String, dynamic>>(
        [
          LlamaChatMessage.fromText(
            role: LlamaChatRole.system,
            text: '${_instruction(action)} Answer in the same language as the text. Return JSON.',
          ),
          LlamaChatMessage.fromText(role: LlamaChatRole.user, text: input),
        ],
        output: LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(schema: _assistSchema, decoder: (j) => j),
        params: const GenerationParams(maxTokens: 1600, temp: 0.3),
        enableThinking: !_isQwen3,
      );
      final out = r['text'];
      return out is String ? OrganizerValidator.clean(out, 6000) : '';
    } finally {
      await engine.dispose();
    }
  }
}
