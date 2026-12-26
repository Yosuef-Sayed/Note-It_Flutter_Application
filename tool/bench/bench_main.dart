// Benchmark entry point. Never shipped: nothing in lib/ refers to it.
//
//   flutter build apk --profile --target-platform android-arm64 \
//     -t tool/bench/bench_main.dart
//
// Installs side by side as com.codejoint.noteit.profile, seeds a large local
// database on first launch, then runs the real app and logs frame stats
// ("BENCH …" lines in logcat).
// ignore_for_file: avoid_print
import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart' hide Value;
import 'package:note_it/app.dart';
import 'package:note_it/bootstrap.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/core/services/settings_service.dart';
import 'package:note_it/data/database/app_database.dart';

const _notes = 2000;
const _tasks = 1000;

Future<void> _seed(AppDatabase db) async {
  if (await db.getKv('bench.seeded') == 'true') return;
  final now = DateTime.now().toUtc();
  final text = List.filled(24, 'Planning notes with some Arabic: مراجعة الخطة اليومية. ').join();
  final body = '[{"insert":"$text\\n"}]';
  await db.batch((b) {
    b.insertAll(db.notes, [
      for (var i = 0; i < _notes; i++)
        NotesCompanion.insert(
          id: '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}',
          createdAt: now.subtract(Duration(minutes: i)),
          updatedAt: now.subtract(Duration(minutes: i)),
          title: Value('Benchmark note $i'),
          body: Value(body),
          plainText: Value(text),
          tint: Value(i % 8),
        ),
    ]);
    b.insertAll(db.tasks, [
      for (var i = 0; i < _tasks; i++)
        TasksCompanion.insert(
          id: '00000000-0000-4000-9000-${i.toString().padLeft(12, '0')}',
          title: 'Benchmark task $i',
          createdAt: now,
          updatedAt: now,
          priority: Value(i % 4),
          dueDate: Value(now.add(Duration(days: i % 60 - 10)).toIso8601String().substring(0, 10)),
        ),
    ]);
    b.insert(db.keyValues, KeyValuesCompanion.insert(key: 'bench.seeded', value: 'true'));
  });
}

Future<void> main() async {
  final sw = Stopwatch()..start();
  await bootstrap();
  print('BENCH bootstrap_ms=${sw.elapsedMilliseconds}');
  await _seed(sl<AppDatabase>());
  final s = Get.find<SettingsService>();
  if (!s.onboardingDone.value) {
    await s.completeOnboarding();
    await s.setTourDone(true);
  }
  runApp(const NoteItApp());
  WidgetsBinding.instance.addPostFrameCallback((_) => print('BENCH first_frame_ms=${sw.elapsedMilliseconds}'));

  final build = <int>[], raster = <int>[];
  WidgetsBinding.instance.addTimingsCallback((t) {
    for (final f in t) {
      build.add(f.buildDuration.inMicroseconds);
      raster.add(f.rasterDuration.inMicroseconds);
    }
  });
  Timer.periodic(const Duration(seconds: 4), (_) {
    if (build.isEmpty) {
      print('BENCH idle: 0 frames in 4s');
      return;
    }
    String stat(List<int> v) {
      final s = [...v]..sort();
      double at(double q) => s[((s.length - 1) * q).round()] / 1000;
      return 'p50=${at(.5).toStringAsFixed(1)} p90=${at(.9).toStringAsFixed(1)} p99=${at(.99).toStringAsFixed(1)} max=${(s.last / 1000).toStringAsFixed(1)}';
    }

    print('BENCH frames=${build.length} build[${stat(build)}] raster[${stat(raster)}] ms');
    build.clear();
    raster.clear();
  });
}
