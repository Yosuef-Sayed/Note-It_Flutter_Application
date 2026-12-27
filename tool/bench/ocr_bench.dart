// Reads test pages with the scanner candidates and compares the text with
// what is really on them. Runs on a computer, with the app's own engine:
//
//   PAGES=dir MODELS=model.gguf+mmproj.gguf:prompt-id,... \
//     flutter test tool/bench/ocr_bench.dart
//
// SHOW=1 prints what was read. TOKENS=min-max sets the image budget.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart';

import 'ocr_prompts.dart';
import 'organizer_bench.dart' show loadEngine;

void main() {
  loadEngine();
  final env = Platform.environment;
  final pages = Directory(env['PAGES']!).listSync().whereType<File>().where((f) => !f.path.endsWith('.txt')).where((f) {
    final only = env['ONLY'];
    return only == null || f.path.contains(RegExp(only));
  }).toList()..sort((a, b) => a.path.compareTo(b.path));
  final range = (env['TOKENS'] ?? '').split('-').map(int.tryParse).toList();
  for (final spec in env['MODELS']!.split(',')) {
    final cut = spec.lastIndexOf(':');
    final files = spec.substring(0, cut).split('+'), prompt = ocrPrompts[spec.substring(cut + 1)]!;
    final name = files.first.split('/').last.split('.gguf').first;
    test(name, timeout: const Timeout(Duration(minutes: 6)), () async {
      final engine = await LlamaEngine.load(
        LlamaModel(
          ModelSource.path(files[0]),
          projector: ModelSource.path(files[1]),
          projectorImageMinTokens: range.length == 2 ? range[0] : null,
          projectorImageMaxTokens: range.length == 2 ? range[1] : null,
        ),
        params: const ModelParams(contextSize: 8192),
      );
      var chars = 0, charErrors = 0, words = 0, wordErrors = 0;
      final sw = Stopwatch();
      for (final page in pages) {
        final truth = plain(File(page.path.replaceAll(RegExp(r'(_photo|_flat)?\.\w+$'), '.txt')).readAsStringSync());
        sw.reset();
        sw.start();
        final out = StringBuffer();
        var stopped = '';
        await for (final c in engine.create(
          [
            LlamaChatMessage.withContent(
              role: LlamaChatRole.user,
              content: [
                LlamaImageContent(path: page.path),
                LlamaTextContent(prompt),
              ],
            ),
          ],
          params: const GenerationParams(maxTokens: 1200, temp: 0),
          enableThinking: false,
        )) {
          out.write(c.choices.firstOrNull?.delta.content ?? '');
          stopped = c.choices.firstOrNull?.finishReason ?? stopped;
        }
        sw.stop();
        final text = '$out'.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '').trim();
        final read = plain(text);
        final ce = distance(truth.split(''), read.split('')), we = distance(truth.split(' '), read.split(' '));
        chars += truth.length;
        charErrors += ce;
        words += truth.split(' ').length;
        wordErrors += we;
        stdout.writeln(
          'OCR  ${page.path.split('/').last.padRight(24)} char ${(100 * ce / truth.length).toStringAsFixed(1).padLeft(5)}%  '
          'word ${(100 * we / truth.split(' ').length).toStringAsFixed(1).padLeft(5)}%  '
          '${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} s ${stopped == 'length' ? 'CUT' : ''}',
        );
        if (env['SHOW'] == '1') stdout.writeln(text.split('\n').map((l) => 'OCR     $l').join('\n'));
      }
      stdout.writeln(
        'OCR == $name: characters wrong ${(100 * charErrors / chars).toStringAsFixed(1)}%, '
        'words wrong ${(100 * wordErrors / words).toStringAsFixed(1)}%',
      );
      await engine.dispose();
    });
  }
}
