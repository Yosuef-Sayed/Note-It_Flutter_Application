// Runs the organizer cases against model files, with the app's own prompt,
// engine and validator:
//
//   MODELS=/dir/a.gguf,/dir/b.gguf flutter test tool/bench/organizer_bench.dart
//
// HELDOUT=1 uses the sentences nothing was tuned on.
// SHOW=1 prints every entry. CPU=1 measures CPU speed instead of the GPU.
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart';
import 'package:note_it/core/services/file_storage.dart';
import 'package:note_it/domain/services/organizer_contract.dart';
import 'package:note_it/domain/services/transcript_gate.dart';
import 'package:note_it/features/ai_assistant/organizer_prompt.dart';
import 'package:note_it/features/ai_assistant/prompt_memory.dart';

import 'heldout_cases.dart';
import 'organizer_cases.dart';

/// `flutter test` doesn't bundle the engine, so it is loaded by hand from the
/// copy the package's build hook unpacked. Its symbols are then visible to
/// the whole process.
void loadEngine() {
  final home = Platform.environment['PUB_CACHE'] ?? '${Platform.environment['HOME']}/.pub-cache';
  final found =
      Directory('$home/hosted/pub.dev')
          .listSync()
          .whereType<Directory>()
          .where((d) => RegExp(r'/llamadart-\d').hasMatch(d.path))
          .expand((d) => d.listSync(recursive: true))
          .whereType<File>()
          .where((f) => f.path.contains('macos-arm64') && f.path.endsWith('libllamadart.dylib'))
          .map((f) => f.path)
          .toList()
        ..sort();
  DynamicLibrary.open(found.last);
}

void main() {
  loadEngine();
  final models = (Platform.environment['MODELS'] ?? '').split(',').where((m) => m.isNotEmpty);
  final show = Platform.environment['SHOW'] == '1', cpu = Platform.environment['CPU'] == '1';
  final cases = Platform.environment['HELDOUT'] == '1' ? heldoutCases : organizerCases;
  final only = Platform.environment['LANG_ONLY']?.split(',');
  final at = DateTime(2026, 12, 19, 14, 30);

  for (final path in models) {
    test(path.split('/').last, timeout: const Timeout(Duration(minutes: 30)), () async {
      final engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(path)),
        params: ModelParams(
          contextSize: 4096,
          gpuLayers: cpu ? 0 : 99,
          preferredBackend: cpu ? GpuBackend.cpu : GpuBackend.auto,
        ),
      );
      // As in the app: the instructions are read once and then restored.
      final memory = PromptMemory(FileStorage(root: Directory.systemTemp.createTempSync('orgbench')));
      final score = <String, List<int>>{}; // found, wanted, extra, typed, dated, datedWanted, rejected
      final clock = Stopwatch()..start();
      var failed = 0, n = 0;
      for (final c in cases) {
        if (only != null && !only.contains(c.lang)) continue;
        n++;
        final check = TranscriptGate.check(c.said);
        OrganizerResult r;
        try {
          await memory.prepare(
            engine,
            model: 'bench',
            use: arabicExamples(check.language) ? 'ar' : 'en',
            prefix: await organizerPrefix(engine, check.language),
          );
          r = await organizeWith(engine, check, OrganizerContext(recordedAt: at));
        } catch (e) {
          r = OrganizerResult(check: check);
          if (failed++ == 0) stdout.writeln('  ! ${e.toString().split('\n').first}');
        }
        final s = score.putIfAbsent(c.lang, () => List.filled(7, 0));
        final used = <OrganizedItem>{};
        final miss = <String>[];
        for (final w in c.want) {
          s[1]++;
          final hit = r.items.where((i) => !used.contains(i) && w.words.split(' ').every(i.quote.contains)).firstOrNull;
          if (hit == null) {
            miss.add(w.words);
            if (w.date != null) s[5]++;
            continue;
          }
          used.add(hit);
          s[0]++;
          if (w.types.split(' ').contains(hit.kind.name)) {
            s[3]++;
          } else {
            miss.add('${w.words}:${hit.kind.name}≠${w.types}');
          }
          if (w.date != null) {
            s[5]++;
            if (hit.date?.key == w.date && (w.minute == null || hit.minute == w.minute)) {
              s[4]++;
            } else {
              miss.add('${w.words}@${hit.date?.key}/${hit.minute}');
            }
          }
          if (w.list != null && hit.steps.length != w.list) miss.add('${w.words}:list${hit.steps}');
        }
        final extra = r.items.where((i) => !used.contains(i)).toList();
        s[2] += extra.length;
        s[6] += r.rejected;
        if (show && (miss.isNotEmpty || extra.isNotEmpty)) {
          stdout.writeln('  [${c.lang}] ${c.said.length > 70 ? '${c.said.substring(0, 70)}…' : c.said}');
          if (miss.isNotEmpty) stdout.writeln('      missed/wrong: ${miss.join(' | ')}');
          for (final i in extra) {
            stdout.writeln('      extra: ${i.kind.name} "${i.title}" ← "${i.quote}"');
          }
        }
      }
      final all = List.filled(7, 0);
      String line(List<int> s) =>
          'found ${s[0]}/${s[1]}  type ${s[3]}/${s[0]}  date ${s[4]}/${s[5]}  extra ${s[2]}  rejected ${s[6]}';
      stdout.writeln(
        '== ${path.split('/').last}: ${(clock.elapsedMilliseconds / n / 1000).toStringAsFixed(1)} s/case, $failed failed',
      );
      for (final e in score.entries) {
        stdout.writeln('   ${e.key.padRight(4)} ${line(e.value)}');
        for (var i = 0; i < 7; i++) {
          all[i] += e.value[i];
        }
      }
      stdout.writeln('   all  ${line(all)}');
      await engine.dispose();
    });
  }
}
