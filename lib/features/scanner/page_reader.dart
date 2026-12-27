import 'dart:typed_data';

import 'package:llamadart/llamadart.dart';

import '../ai_assistant/ai_engines.dart';
import '../ai_assistant/ai_gate.dart';
import '../model_management/model_catalog.dart';
import '../model_management/model_manager.dart';
import '../model_management/device_profile.dart';
import 'page_text.dart';

/// Thrown out of a reading the person stopped.
class ReadingStopped implements Exception {
  const ReadingStopped();
}

abstract interface class PageReader {
  /// The largest picture, in the model's tokens, worth reading in one go on
  /// this device.
  int get maxTokens;

  /// Reads the pages, each given as encoded pictures of its parts from top to
  /// bottom. [onText] receives page, part and the page's text so far. Reading
  /// ends early when [stopped] says so.
  Future<List<String>> read(
    List<List<Uint8List>> pages, {
    required bool Function() stopped,
    void Function(int page, int part, String text)? onText,
  });
}

/// A vision model through llama.cpp, in llamadart's worker isolate.
class LlamaPageReader implements PageReader {
  LlamaPageReader(this._models);
  final ModelManager _models;

  static const prompt =
      'Read all the text on this page exactly as written, in reading order. Do not translate, correct or add '
      'anything. Write headings with #, list items with -, and tables as Markdown tables.';

  /// Small parts on a slow processor, so that something appears soon and a
  /// long page shows progress.
  @override
  int get maxTokens => _models.profile.value.cpu == CpuClass.basic ? 640 : 2048;

  @override
  Future<List<String>> read(
    List<List<Uint8List>> pages, {
    required bool Function() stopped,
    void Function(int page, int part, String text)? onText,
  }) => AiGate.instance.run(() async {
    if (stopped()) throw const ReadingStopped();
    final option = _models.active(ModelKind.scanner);
    final vision = option?.part(PartRole.vision);
    final (path, live) = await readyToLoad(
      _models,
      option?.main,
      AiUnavailableReason.noScannerModel,
      extraMb: vision?.peakRamMb ?? 0,
    );
    if (!_models.partInstalled(vision)) throw const AiUnavailable(AiUnavailableReason.noScannerModel);
    final engine = await LlamaEngine.load(
      LlamaModel(
        ModelSource.path(path),
        projector: ModelSource.path(await _models.pathFor(vision!)),
        // The app decides the size; the engine keeps it.
        projectorImageMinTokens: 16,
        projectorImageMaxTokens: 2560,
      ),
      params: ModelParams(
        contextSize: 5120,
        numberOfThreads: aiThreads(live),
        numberOfThreadsBatch: aiThreads(live),
        gpuLayers: 0,
        preferredBackend: GpuBackend.cpu,
      ),
    );
    try {
      final done = <String>[];
      for (final (p, parts) in pages.indexed) {
        final texts = <String>[];
        for (final (i, part) in parts.indexed) {
          if (stopped()) throw const ReadingStopped();
          onText?.call(p, i, texts.join('\n\n'));
          final out = StringBuffer();
          final stream = engine.create(
            [
              LlamaChatMessage.withContent(
                role: LlamaChatRole.user,
                content: [
                  LlamaImageContent(bytes: part),
                  const LlamaTextContent(prompt),
                ],
              ),
            ],
            // Always the likeliest letter: reading is no place for ideas.
            params: const GenerationParams(maxTokens: 2400, temp: 0),
            enableThinking: false,
          );
          var checked = 0;
          await for (final chunk in stream) {
            if (stopped()) throw const ReadingStopped();
            final piece = chunk.choices.firstOrNull?.delta.content;
            if (piece == null || piece.isEmpty) continue;
            out.write(piece);
            onText?.call(p, i, [...texts, '$out'].join('\n\n'));
            if (out.length - checked < 60) continue;
            checked = out.length;
            if (PageText.withoutLoop('$out') != null) break;
          }
          texts.add(PageText.tidy('$out'));
        }
        done.add(texts.where((t) => t.isNotEmpty).join('\n\n'));
      }
      return done;
    } finally {
      await engine.dispose();
    }
  });
}
