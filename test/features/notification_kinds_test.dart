import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/localization/app_translations.dart';
import 'package:nauta/core/services/notify_kind.dart';
import 'package:nauta/core/services/settings_service.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/clock/alarm_service.dart';
import 'package:nauta/features/notes/note_reminder.dart';
import 'package:nauta/features/notifications/notification_service.dart';
import 'package:nauta/features/notifications/notification_settings_view.dart';
import 'package:nauta/features/notifications/sound_sheet.dart';
import 'package:nauta/features/privacy/vault_service.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  final pending = <int, Map<Object?, Object?>>{};
  final channels = <String, Map<Object?, Object?>>{};

  /// Stands in for Android: keeps channels the way it does.
  void phone() {
    pending.clear();
    channels.clear();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(plugin, (c) async {
      final a = c.arguments;
      switch (c.method) {
        case 'zonedSchedule' || 'show':
          pending[(a as Map)['id'] as int] = a;
        case 'cancel':
          pending.remove((a as Map)['id']);
        case 'createNotificationChannel':
          channels.putIfAbsent((a as Map)['id'] as String, () => {...a});
        case 'deleteNotificationChannel':
          channels.remove(a);
        case 'getNotificationChannels':
          return [
            for (final c in channels.values) {'audioAttributesUsage': 5, 'ledColor': 0, ...c},
          ];
      }
      return null;
    });
  }

  Map<Object?, Object?> android(int id) => pending[id]!['platformSpecifics']! as Map<Object?, Object?>;
  NotificationService ns() => Get.find();
  SettingsService settings() => Get.find();
  Iterable<Map<Object?, Object?>> reminders() => pending.entries.where((e) => e.key > 100).map((e) => e.value);
  List<String> titles() => [for (final n in reminders()) n['title']! as String]..sort();
  final tomorrow = LocalDate.today().addDays(1);

  group('sounds', () {
    setUp(() async {
      phone();
      await Harness.setUp();
      NotificationService.ensureTimeZones();
      Get
        ..addTranslations(AppTranslations().keys)
        ..locale = const Locale('en');
    });
    tearDown(Harness.tearDown);

    test('every sound offered exists, for the app and for Android', () {
      for (final s in NotifySound.own) {
        expect(File(NotifySound.asset(s)).existsSync(), isTrue, reason: s);
        expect(File('android/app/src/main/res/raw/notify_$s.wav').existsSync(), isTrue, reason: s);
      }
      for (final s in alarmSounds) {
        expect(File('assets/sounds/$s.wav').existsSync(), isTrue, reason: s);
      }
      for (final k in NotifyKind.values) {
        expect(NotifySound.own, contains(k.defaultSound));
      }
      // Or a release build leaves them out and reminders fail to show.
      expect(File('android/app/src/main/res/raw/keep.xml').readAsStringSync(), contains('@raw/notify_*'));
    });

    test('a new sound gets a new channel, and the old one goes', () async {
      channels['reminders'] = {
        'id': 'reminders', 'name': 'Task reminders', 'importance': 4, 'playSound': true, 'enableVibration': true, //
        'showBadge': true, 'enableLights': false, 'bypassDnd': false,
      };
      await ns().applySettings();
      expect(channels.keys, containsAll([for (final k in NotifyKind.values) '${k.channel}.${k.defaultSound}']));
      expect(channels.keys, isNot(contains('reminders')));
      await sl<TaskRepository>().create(title: 'Dentist', dueDate: tomorrow, dueMinute: 600);

      await settings().setSound(NotifyKind.tasks, 'oud');
      await ns().applySettings();
      expect(channels['reminders.oud']!['sound'], 'notify_oud');
      expect(channels.keys, isNot(contains('reminders.drop')));
      final sent = android(reminders().single['id']! as int);
      expect((sent['channelId'], sent['sound']), ('reminders.oud', 'notify_oud'));

      await settings().setSound(NotifyKind.tasks, NotifySound.silent);
      await ns().applySettings();
      expect(channels['reminders.silent']!['playSound'], isFalse);
    });

    test('a kind turned off in the phone stays off when its sound changes', () async {
      await ns().applySettings();
      channels['cards.pebble']!['importance'] = 0;
      await ns().refreshPermissionState();
      await settings().setSound(NotifyKind.cards, 'reed');
      await ns().applySettings();
      expect(channels['cards.reed']!['importance'], 0);
      expect(channels['reminders.drop']!['importance'], isNot(0));
    });

    test('choices are kept, and nonsense in storage is ignored', () async {
      await settings().setSound(NotifyKind.summary, 'page');
      await settings().setNotifies(NotifyKind.notes, false);
      await settings().setTimerSound('oasis');
      final kv = await sl<AppDatabase>().allKv();
      final again = SettingsService(sl<AppDatabase>())..apply(kv);
      expect((again.soundOf(NotifyKind.summary), again.soundOf(NotifyKind.tasks)), ('page', 'drop'));
      expect((again.notifies(NotifyKind.notes), again.notifies(NotifyKind.tasks)), (false, true));
      expect(again.timerSound.value, 'oasis');
      again.apply({...kv, 'pref.notifySounds': 'tasks:../../x,summary'});
      expect(again.soundOf(NotifyKind.tasks), 'drop');
    });
  });

  group('buttons on iPhone', () {
    late Map<Object?, Object?> start;
    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      phone();
      IOSFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(plugin, (c) async {
        if (c.method == 'initialize') start = c.arguments as Map;
        if (c.method == 'zonedSchedule') pending[(c.arguments as Map)['id'] as int] = c.arguments as Map;
        return null;
      });
      await Harness.setUp();
      NotificationService.ensureTimeZones();
      Get.addTranslations(AppTranslations().keys);
    });
    tearDown(() async {
      await Harness.tearDown();
      debugDefaultTargetPlatformOverride = null;
    });

    Map<String, List<Object?>> sets() => {
      for (final c in (start['notificationCategories']! as List).cast<Map<Object?, Object?>>())
        c['identifier']! as String: [for (final a in c['actions']! as List) (a as Map)['title']],
    };

    test('every set is named up front, in the language of the app', () async {
      Get.locale = const Locale('en');
      await ns().init(background: true);
      expect(sets(), {
        'task': ['Mark done', 'Snooze 10 min'],
        'note': ['Snooze 10 min'],
        'alarm': ['Cancel this alarm'],
      });
      Get.locale = const Locale('ar');
      await ns().init(background: true);
      expect(sets().values.expand((e) => e), everyElement(matches(RegExp('[\u0600-\u06FF]'))));
    });

    test('a reminder says which set it has', () async {
      Get.locale = const Locale('en');
      await sl<TaskRepository>().create(title: 'Dentist', dueDate: tomorrow, dueMinute: 600);
      final n = await sl<NoteRepository>().create(title: 'Gate', plainText: 'x');
      await sl<NoteRepository>().setReminder(n.id, tomorrow.atMinute(700));
      final at = tomorrow.atMinute(480);
      await ns().schedulePreAlarm(nativeId: 10, at: at, ringsAt: at.add(AlarmService.preAlarm), label: '');
      await ns().rescheduleAll();
      final carried = {
        for (final e in pending.values) e['title']: (e['platformSpecifics']! as Map)['categoryIdentifier'],
      };
      expect(carried, containsPair('Dentist', 'task'));
      expect(carried, containsPair('Gate', 'note'));
      expect(carried.values, contains('alarm'));
    });
  });

  group('what is scheduled', () {
    setUp(() async {
      phone();
      await Harness.setUp();
      NotificationService.ensureTimeZones();
      Get
        ..addTranslations(AppTranslations().keys)
        ..locale = const Locale('en');
    });
    tearDown(Harness.tearDown);

    test('a note reminds at its time, until it is thrown away', () async {
      final notes = sl<NoteRepository>();
      final n = await notes.create(title: 'Visa papers');
      final at = tomorrow.atMinute(9 * 60 + 30);
      await notes.setReminder(n.id, at);
      expect((await notes.getNote(n.id))!.remindAt, at);
      // Typing on doesn't lose it.
      await notes.save((await notes.getNote(n.id))!.copyWith(plainText: 'passport, photos'));
      await ns().rescheduleAll();
      final sent = reminders().single;
      expect(sent['title'], 'Visa papers');
      expect(DateTime.parse('${sent['scheduledDateTime']}Z').toLocal(), at);
      expect(android(sent['id']! as int)['channelId'], 'notes.page');
      expect(jsonDecode(sent['payload']! as String), {'type': 'note', 'id': n.id});

      await notes.trash(n.id);
      await ns().rescheduleAll();
      expect(titles(), isEmpty);
    });

    test('a private note reminds without saying what it is', () async {
      await VaultService.to.create(VaultMethod.pin, '482913');
      final notes = sl<NoteRepository>();
      final n = await notes.create(title: 'Bank safe', plainText: 'the code is 7731');
      await notes.setReminder(n.id, tomorrow.atMinute(600));
      await notes.setLock(n.id, LockLevel.locked);
      await ns().rescheduleAll();
      expect('$pending', isNot(contains('Bank')));
      expect('$pending', isNot(contains('7731')));
      expect(reminders(), hasLength(1));
      final rows = await sl<AppDatabase>().select(sl<AppDatabase>().scheduledNotifications).get();
      expect('$rows', isNot(contains('Bank')));
    });

    test('switched off means off, and on brings them back', () async {
      await sl<TaskRepository>().create(title: 'Dentist', dueDate: tomorrow, dueMinute: 600);
      await ns().rescheduleAll();
      expect(titles(), ['Dentist']);
      await settings().setNotifies(NotifyKind.tasks, false);
      await ns().rescheduleAll();
      expect(titles(), isEmpty);
      await settings().setNotifies(NotifyKind.tasks, true);
      await ns().rescheduleAll();
      expect(titles(), ['Dentist']);
    });

    test('the summary comes every morning, also when the app is not opened', () async {
      await sl<TaskRepository>().create(title: 'Dentist', dueDate: tomorrow);
      await ns().rescheduleAll();
      final days = [
        for (var i = 50; i < 57; i++)
          if (pending[i] case final n?)
            (LocalDate.fromDateTime(DateTime.parse('${n['scheduledDateTime']}Z').toLocal()).key, n['body']! as String),
      ];
      expect(days.length, greaterThanOrEqualTo(6));
      final first = days.firstWhere((d) => d.$1.startsWith(tomorrow.key));
      expect(first.$2, contains('1'));
      expect(days.map((d) => d.$1).toSet(), hasLength(days.length), reason: 'one a day');
    });

    test('snoozed, it comes again in ten minutes, unless done by then', () async {
      final task = await sl<TaskRepository>().create(title: 'Dentist', dueDate: LocalDate.today());
      final payload = jsonEncode({'type': 'task', 'id': task.id, 'date': LocalDate.today().key});
      final before = DateTime.now();
      await ns().handlePayload(payload, actionId: 'snooze');
      final at = DateTime.parse('${reminders().single['scheduledDateTime']}Z');
      expect(at.difference(before).inSeconds, inInclusiveRange(598, 605));
      // Any change rebuilds the schedule; the snoozed one must outlive that.
      await ns().rescheduleAll();
      expect(titles(), ['Dentist']);
      await ns().handlePayload(payload, actionId: 'done');
      await ns().rescheduleAll();
      expect(titles(), isEmpty);
    });
  });

  test('moments offered for a note lie ahead and in order', () {
    for (final now in [DateTime(2026, 12, 28, 0, 5), DateTime(2026, 12, 28, 17, 59), DateTime(2026, 12, 31, 23, 50)]) {
      final times = [for (final s in NoteReminder.suggestions(now, weekStart: 6)) s.$3];
      expect(times.every((t) => t.isAfter(now)), isTrue);
      expect(times, [...times]..sort());
    }
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    appTest('the settings explain each kind and fit a small phone with large text (${locale.languageCode})', (
      tester,
    ) async {
      phone();
      await Harness.pump(
        tester,
        const NotificationSettingsView(),
        locale: locale,
        size: const Size(320, 640),
        textScale: 1.3,
      );
      for (final k in NotifyKind.values) {
        await tester.scrollUntilVisible(find.text('notify_${k.name}_desc'.tr), 200);
        await Harness.settle(tester, 2);
        expect(find.text('notify_${k.name}'.tr), findsWidgets);
      }
      await tester.scrollUntilVisible(find.text('notify_try'.tr), 200);
      expect(tester.takeException(), isNull);
    });
  }

  appTest('choosing a sound: each one can be played, and the choice is used', (tester) async {
    phone();
    // Nothing to play on here.
    for (final name in ['com.ryanheise.just_audio.methods', 'com.ryanheise.audio_session']) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => <Object?, Object?>{},
      );
    }
    await Harness.pump(tester, const NotificationSettingsView());
    await tester.scrollUntilVisible(find.text('Drop'), 100);
    await tester.tap(find.text('Drop').first);
    await Harness.settle(tester);
    expect(find.byType(SoundSheet), findsOneWidget);
    expect(find.byTooltip('Play'), findsNWidgets(NotifySound.own.length), reason: 'silence has nothing to play');
    await tester.tap(find.text('Oud'));
    await Harness.settle(tester);
    expect(settings().soundOf(NotifyKind.tasks), 'drop', reason: 'only listening so far');
    await tester.scrollUntilVisible(
      find.text('Use this sound'),
      100,
      scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first,
    );
    await tester.tap(find.text('Use this sound'));
    await Harness.settle(tester);
    expect(settings().soundOf(NotifyKind.tasks), 'oud');
    expect(channels.keys, contains('reminders.oud'));
    expect(find.text('Oud'), findsWidgets);
  });

  appTest('a kind switched off hides what no longer matters', (tester) async {
    phone();
    await Harness.pump(tester, const NotificationSettingsView());
    expect(find.text('Automatic reminders'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await Harness.settle(tester);
    expect(settings().notifies(NotifyKind.tasks), isFalse);
    expect(find.text('Automatic reminders'), findsNothing);
  });
}
