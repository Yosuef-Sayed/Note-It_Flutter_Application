import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Value;
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/notifications/notification_service.dart';

import '../support/harness.dart';

void main() {
  // Seen on a real phone (ColorOS, Android 16): every ordinary exact alarm is
  // given a one-hour window there, so a 2:55 reminder may come at 3:55. Only
  // alarm-clock requests keep their minute.
  group('how a reminder is handed to the system', () {
    test('phones that stretch exact times get an alarm-clock request', () {
      for (final maker in ['OPPO', 'realme', 'OnePlus']) {
        expect(NotificationService.modeFor(exact: true, maker: maker), AndroidScheduleMode.alarmClock, reason: maker);
      }
    });

    test('other phones keep the ordinary exact request, without an alarm icon', () {
      for (final maker in ['Google', 'samsung', '']) {
        expect(
          NotificationService.modeFor(exact: true, maker: maker),
          AndroidScheduleMode.exactAllowWhileIdle,
          reason: maker,
        );
      }
    });

    test('without the permission nothing exact is asked for', () {
      for (final maker in ['OPPO', 'Google']) {
        expect(
          NotificationService.modeFor(exact: false, maker: maker),
          AndroidScheduleMode.inexactAllowWhileIdle,
          reason: maker,
        );
      }
    });
  });

  group('reminders follow the tasks', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final pending = <int, Map<Object?, Object?>>{};
    late NotificationService ns;

    List<String> waiting() => [
      for (final n in pending.values)
        if ((n['id']! as int) > 100) n['title']! as String,
    ]..sort();

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      pending.clear();
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
        final a = c.arguments;
        if (c.method == 'zonedSchedule') pending[(a as Map)['id'] as int] = a;
        if (c.method == 'cancel') pending.remove((a as Map)['id']);
        return null;
      });
      await Harness.setUp();
      NotificationService.ensureTimeZones();
      ns = Get.isRegistered<NotificationService>() ? Get.find() : Get.put(NotificationService(), permanent: true);
      await ns.rescheduleAll();
      ns.follow();
    });
    tearDown(Harness.tearDown);

    Future<void> settle() => Future<void>.delayed(NotificationService.settle + const Duration(milliseconds: 400));

    Future<TaskItem> dentist() => sl<TaskRepository>().create(
      title: 'Call the dentist',
      dueDate: LocalDate.today().addDays(1),
      dueMinute: 12 * 60,
      remindAt: LocalDate.today().addDays(1).atMinute(11 * 60),
    );

    test('a new task gets its reminder, wherever it was added', () async {
      await dentist();
      await settle();
      expect(waiting(), ['Call the dentist']);
    });

    test('a finished task no longer reminds', () async {
      final task = await dentist();
      await settle();
      await sl<TaskRepository>().setDone(task.id, true);
      await settle();
      expect(waiting(), isEmpty);
    });

    test('leaving the app right after a change does not lose it', () async {
      await dentist();
      await Future<void>.delayed(Duration.zero);
      await ns.flush();
      expect(waiting(), ['Call the dentist']);
    });

    group('a reminder already on screen', () {
      late TaskItem task;
      late int shown;

      setUp(() async {
        final today = LocalDate.today();
        task = await sl<TaskRepository>().create(
          title: 'Water the basil',
          dueDate: today,
          dueMinute: 0,
          remindAt: today.atMinute(0),
        );
        final id = await sl<AppDatabase>()
            .into(sl<AppDatabase>().scheduledNotifications)
            .insert(
              ScheduledNotificationsCompanion.insert(
                kind: 'task',
                entityId: Value(task.id),
                fireAt: DateTime.now().subtract(const Duration(minutes: 1)).toUtc(),
                title: task.title,
                body: '',
                payload: Value(jsonEncode({'type': 'task', 'id': task.id, 'date': today.key})),
              ),
            );
        shown = id + 100;
        pending[shown] = {'id': shown, 'title': task.title};
      });

      test('stays when something else changes', () async {
        await dentist();
        await settle();
        expect(waiting(), ['Call the dentist', 'Water the basil']);
        expect((await ns.upcoming()).map((r) => r.title), ['Call the dentist']);
      });

      test('goes once its task is done, even after another change', () async {
        await dentist();
        await settle();
        await sl<TaskRepository>().setDone(task.id, true);
        await settle();
        expect(waiting(), ['Call the dentist']);
      });
    });

    test('two rebuilds at once leave one reminder', () async {
      await dentist();
      await Future.wait([ns.rescheduleAll(), ns.rescheduleAll(), ns.rescheduleAll()]);
      await settle();
      expect(waiting(), ['Call the dentist']);
    });
  });
}
