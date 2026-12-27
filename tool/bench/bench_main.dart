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

import 'package:note_it/features/shell/home_shell.dart';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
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
  String stat(List<int> v) {
    if (v.isEmpty) return 'none';
    final s = [...v]..sort();
    double at(double q) => s[((s.length - 1) * q).round()] / 1000;
    return 'p50=${at(.5).toStringAsFixed(1)} p90=${at(.9).toStringAsFixed(1)} p99=${at(.99).toStringAsFixed(1)}';
  }

  ScrollPosition? longest() {
    ScrollPosition? best;
    void visit(Element e) {
      if (e is StatefulElement && e.state is ScrollableState && TickerMode.valuesOf(e).enabled) {
        final p = (e.state as ScrollableState).position;
        final box = e.renderObject;
        if (p.axis == Axis.vertical &&
            box is RenderBox &&
            box.hasSize &&
            p.maxScrollExtent > (best?.maxScrollExtent ?? 800))
          best = p;
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(visit);
    return best;
  }

  await Future<void>.delayed(const Duration(seconds: 3));
  Get.find<ShellController>().go(1);
  await Future<void>.delayed(const Duration(seconds: 2));
  final settings = Get.find<SettingsService>();
  for (final dark in [true, false]) {
    settings.themeMode.value = dark ? ThemeMode.dark : ThemeMode.light;
    for (final (tab, name) in const [(1, 'notes'), (2, 'tasks'), (0, 'today')]) {
      Get.find<ShellController>().go(tab);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      final list = longest();
      build.clear();
      raster.clear();
      if (list == null) {
        await Future<void>.delayed(const Duration(seconds: 3));
      } else {
        final to = list.maxScrollExtent.clamp(0, 3600).toDouble();
        final time = Duration(milliseconds: (to / 2.4).round());
        await list.animateTo(to, duration: time, curve: Curves.linear);
        await list.animateTo(0, duration: time, curve: Curves.linear);
      }
      print(
        'BENCH ${dark ? 'dark' : 'light'} $name ${list == null ? 'still' : 'scrolling'} '
        'frames=${build.length} build[${stat(build)}] raster[${stat(raster)}] ms',
      );
    }
  }
  print('BENCH done');
}
