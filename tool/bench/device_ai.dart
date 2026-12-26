// On-device organizer benchmark. Never shipped: nothing in lib/ refers to it.
//
//   flutter build apk --profile --target-platform android-arm64 \
//     -t tool/bench/device_ai.dart
//
// Copy *.gguf files to /sdcard/Android/data/com.codejoint.noteit.profile/files
// and read the "AIBENCH" lines in logcat: loading, first and later answers,
// and the peak memory of the process.
// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:llamadart/llamadart.dart';
import 'package:note_it/core/services/file_storage.dart';
import 'package:note_it/domain/services/organizer_contract.dart';
import 'package:note_it/domain/services/transcript_gate.dart';
import 'package:note_it/features/ai_assistant/organizer_prompt.dart';
import 'package:note_it/features/ai_assistant/prompt_memory.dart';
import 'package:path_provider/path_provider.dart';

const _said = [
  'عندي ميعاد دكتور كمان ٣ أيام الساعة ٥ العصر',
  'لازم أخلص المشروع بكرة وأشتري عيش ولبن يوم الخميس الجاي',
  'I need to call Ahmed tomorrow at 5 PM and buy milk and eggs on Friday',
];

int _mb(String field) {
  final line = File('/proc/self/status').readAsLinesSync().firstWhere((l) => l.startsWith(field), orElse: () => '0 0');
  return int.parse(RegExp(r'\d+').firstMatch(line)![0]!) ~/ 1024;
}

Future<void> _run(void Function(String) say) async {
  final dir = await getExternalStorageDirectory();
  final models = dir!.listSync().whereType<File>().where((f) => f.path.endsWith('.gguf')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  say('AIBENCH start models=${models.length} rss=${_mb('VmRSS')}');
  // One model for each start of the app, so memory left over from another
  // doesn't count: keep one file in the folder at a time.
  final memory = PromptMemory(FileStorage(root: await getTemporaryDirectory()));
  for (final f in models.take(1)) {
    final name = f.path.split('/').last.split('.gguf').first;
    for (final round in ['first', 'again']) {
      final sw = Stopwatch()..start();
      final engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(f.path)),
        params: const ModelParams(
          contextSize: 4096,
          numberOfThreads: 4,
          numberOfThreadsBatch: 4,
          gpuLayers: 0,
          preferredBackend: GpuBackend.cpu,
        ),
      );
      say('AIBENCH $name $round load=${sw.elapsedMilliseconds}ms');
      for (final s in _said) {
        sw.reset();
        final check = TranscriptGate.check(s);
        await memory.prepare(
          engine,
          model: name,
          use: arabicExamples(check.language) ? 'ar' : 'en',
          prefix: await organizerPrefix(engine, check.language),
        );
        final ready = sw.elapsedMilliseconds;
        final r = await organizeWith(engine, check, OrganizerContext(recordedAt: DateTime(2026, 12, 19, 14, 30)));
        say(
          'AIBENCH $name $round ready=$ready total=${sw.elapsedMilliseconds} rss=${_mb('VmRSS')} anon=${_mb('RssAnon')} '
          'peak=${_mb('VmHWM')} items=${[for (final i in r.items) '${i.kind.name}:${i.title}'].join(' | ')}',
        );
      }
      await engine.dispose();
    }
  }
  say('AIBENCH done');
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final log = ValueNotifier('');
  runApp(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: ValueListenableBuilder(
            valueListenable: log,
            builder: (_, s, _) => SingleChildScrollView(reverse: true, child: Text(s)),
          ),
        ),
      ),
    ),
  );
  _run((s) {
    print(s);
    log.value += '$s\n\n';
  }).catchError((Object e) => print('AIBENCH failed ${e.runtimeType} $e'));
}
