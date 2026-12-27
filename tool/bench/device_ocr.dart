// The scanner's model on a real phone. Reads the pages next to the model
// files in the bench app's own folder and writes to the log:
//
//   flutter build apk --profile --target-platform android-arm64 -t tool/bench/device_ocr.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path_provider/path_provider.dart';

import 'ocr_prompts.dart';

int _mb(String key) {
  final line = File('/proc/self/status').readAsLinesSync().firstWhere((l) => l.startsWith('$key:'), orElse: () => '0');
  return (int.tryParse(RegExp(r'\d+').firstMatch(line)?[0] ?? '') ?? 0) ~/ 1024;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final log = ValueNotifier('…');
  void say(String s) {
    debugPrint(s);
    log.value = '${log.value}\n$s';
  }

  runApp(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: ValueListenableBuilder(valueListenable: log, builder: (_, s, _) => Text(s)),
          ),
        ),
      ),
    ),
  );
  try {
    final files = (await getExternalStorageDirectory())!.listSync().whereType<File>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final model = files.firstWhere((f) => f.path.endsWith('.gguf') && !f.path.contains('mmproj'));
    final pages = files.where((f) => RegExp(r'\.(png|jpg)$').hasMatch(f.path)).toList();
    say('AIBENCH start ${model.path.split('/').last} pages=${pages.length} rss=${_mb('VmRSS')}');
    for (final vision in files.where((f) => f.path.contains('mmproj'))) {
      final budget = vision.path.contains('Q8') ? 'q8' : 'f16';
      final sw = Stopwatch()..start();
      final engine = await LlamaEngine.load(
        LlamaModel(
          ModelSource.path(model.path),
          projector: ModelSource.path(vision.path),
          projectorImageMinTokens: 16,
          projectorImageMaxTokens: 2560,
        ),
        params: const ModelParams(
          contextSize: 4096,
          gpuLayers: 0,
          preferredBackend: GpuBackend.cpu,
          numberOfThreads: 4,
          numberOfThreadsBatch: 4,
        ),
      );
      say('AIBENCH budget=$budget load=${sw.elapsedMilliseconds}');
      for (final page in pages) {
        sw.reset();
        final out = StringBuffer();
        int? first;
        await for (final c in engine.create(
          [
            LlamaChatMessage.withContent(
              role: LlamaChatRole.user,
              content: [
                LlamaImageContent(path: page.path),
                LlamaTextContent(ocrPrompts['markdown']!),
              ],
            ),
          ],
          params: const GenerationParams(maxTokens: 900, temp: 0),
          enableThinking: false,
        )) {
          final piece = c.choices.firstOrNull?.delta.content ?? '';
          if (piece.isNotEmpty) first ??= sw.elapsedMilliseconds;
          out.write(piece);
        }
        final truth = File(page.path.replaceAll(RegExp(r'(_photo|_flat)?\.\w+$'), '.txt'));
        final t = truth.existsSync() ? plain(truth.readAsStringSync()) : '';
        final wrong = t.isEmpty ? -1 : 100 * distance(t.split(''), plain('$out').split('')) / t.length;
        say(
          'AIBENCH ${page.path.split('/').last} budget=$budget first=$first total=${sw.elapsedMilliseconds} '
          'wrong=${wrong.toStringAsFixed(1)}% rss=${_mb('VmRSS')} anon=${_mb('RssAnon')} peak=${_mb('VmHWM')}',
        );
      }
      await engine.dispose();
    }
    say('AIBENCH done');
  } on Object catch (e) {
    say('AIBENCH failed $e');
  }
}
