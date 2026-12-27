import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/core/localization/app_translations.dart';
import 'package:note_it/core/services/settings_service.dart';
import 'package:note_it/core/theme/app_colors.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/domain/services/task_planner.dart';
import 'package:note_it/features/home_widgets/home_widget_service.dart';
import 'package:note_it/features/home_widgets/widget_data.dart';
import 'package:note_it/features/home_widgets/widget_design.dart';
import 'package:note_it/features/home_widgets/widgets_view.dart';
import 'package:note_it/features/plans/account_state.dart';
import 'package:note_it/features/plans/plan.dart';
import 'package:note_it/features/plans/plan_service.dart';
import 'package:note_it/features/shared/stores.dart';

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const today = LocalDate(2026, 12, 27);
  final made = DateTime.utc(2026, 12, 1);

  setUpAll(() async {
    await initializeDateFormatting();
    Get.testMode = true;
    Get.addTranslations(AppTranslations().keys);
  });

  setUp(() => Get.locale = const Locale('en'));

  TaskItem task(
    String id, {
    LocalDate? due,
    int? minute,
    bool done = false,
    DateTime? completed,
    String? folder,
    RecurrenceRule? every,
    TaskKind kind = TaskKind.task,
  }) => TaskItem(
    id: id,
    title: 'Title of $id',
    createdAt: made,
    updatedAt: made,
    dueDate: due,
    dueMinute: minute,
    isDone: done,
    completedAt: completed,
    folderId: folder,
    recurrence: every,
    kind: kind,
  );

  Map<String, dynamic> build(
    List<TaskItem> tasks, {
    Set<String> done = const {},
    bool titles = true,
    Set<String> private = const {},
    Map<LocalDate, int> focus = const {},
  }) {
    const d = WidgetDesign.paper;
    // Through JSON, as the widgets get it.
    return jsonDecode(
      jsonEncode(
        WidgetData.build(
          tasks: tasks,
          completionKeys: done,
          today: today,
          light: d.palette(AccentOption.iris, dark: false),
          dark: d.palette(AccentOption.iris, dark: true),
          rtl: false,
          showTitles: titles,
          pro: false,
          privateFolders: private,
          focusMinutes: focus,
        ),
      ),
    ) as Map<String, dynamic>;
  }

  List<String> ids(Map<String, dynamic> data, int day, [String list = 'items']) => [
    for (final i in (data['days'] as List)[day][list] as List) i['id'] as String,
  ];

  test('each day has its own tasks, so the page turns without the app', () {
    final data = build([
      task('today', due: today, minute: 9 * 60),
      task('tomorrow', due: today.addDays(1)),
      task('late', due: today.addDays(-2)),
      task('someday'),
    ]);
    expect(data['days'], hasLength(WidgetData.daysAhead));
    expect(ids(data, 0), ['late', 'today']);
    // What isn't done today is overdue tomorrow.
    expect(ids(data, 1), unorderedEquals(['late', 'today', 'tomorrow']));
    final day = data['days'][0] as Map;
    expect(day['date'], '2026-12-27');
    expect(day['summary'], '2 left');
    expect(day['items'][0]['late'], true);
    expect(day['items'][1]['when'], contains('9:00'));
    expect(ids(data, 0, 'next'), ['tomorrow']);
    expect(day['next'][0]['when'], 'Tomorrow');
    expect(data['days'][1]['next'], isEmpty);
  });

  test('done tasks and routines count towards the ring and the week', () {
    final daily = task(
      'water',
      every: const RecurrenceRule(frequency: RecurrenceFrequency.daily, start: LocalDate(2026, 12, 1)),
    );
    final data = build(
      [
        daily,
        task('done', due: today, done: true, completed: DateTime(2026, 12, 27, 10)),
        task('earlier', done: true, completed: DateTime(2026, 12, 25, 10)),
        task('open', due: today),
      ],
      done: {TaskPlanner.key('water', today), TaskPlanner.key('water', today.addDays(-1))},
      focus: {today: 50},
    );
    final day = data['days'][0] as Map;
    expect((day['open'], day['total'], day['done'], day['focus']), (1, 3, 2, 50));
    expect(ids(data, 0).first, 'open');
    expect([for (final d in data['past'] as List) d['done']], [0, 0, 0, 0, 1, 1]);
    final water = (day['items'] as List).firstWhere((i) => i['id'] == 'water') as Map;
    expect(water['streak'], '2 in a row');
    // Tomorrow it's open again.
    expect((data['days'][1]['items'] as List).firstWhere((i) => i['id'] == 'water')['done'], false);
  });

  test('private folders, the bin and hidden names never reach a widget', () {
    final data = jsonEncode(
      build(
        [
          task('secret', due: today, folder: 'locked'),
          task('next secret', due: today.addDays(1), folder: 'locked'),
          task('gone', due: today).copyWith(trashedAt: made),
        ],
        private: {'locked'},
      ),
    );
    expect(data, isNot(contains('secret')));
    expect(data, isNot(contains('gone')));
    final hidden = build([task('plain', due: today)], titles: false);
    expect(jsonEncode(hidden), isNot(contains('Title of')));
    expect(hidden['days'][0]['items'][0]['title'], 'A task');
  });

  test('every text exists in both languages', () {
    for (final code in ['en', 'ar']) {
      Get.locale = Locale(code);
      final data = build([task('a', due: today), task('b', due: today.addDays(1))]);
      expect(jsonEncode(data), isNot(contains('widget_')), reason: code);
      for (final d in WidgetDesign.values) {
        expect('widget_design_${d.name}'.tr, isNot(startsWith('widget_')));
      }
      for (final k in HomeWidgetKind.values) {
        expect('widget_kind_${k.name}'.tr, isNot(startsWith('widget_')));
        expect('widget_kind_${k.name}_desc'.tr, isNot(startsWith('widget_')));
      }
    }
  });

  test('every design can be read', () {
    double contrast(Color a, Color b, Color under) {
      final x = Color.alphaBlend(a, b).computeLuminance() + 0.05;
      final y = Color.alphaBlend(b, under).computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final design in WidgetDesign.values) {
      for (final accent in AccentOption.values) {
        for (final dark in [false, true]) {
          final p = design.palette(accent, dark: dark);
          final under = dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
          final where = '${design.name} ${accent.name} ${dark ? 'dark' : 'light'}';
          // Large areas of saturated colour with white text follow the app's
          // own buttons (3:1 and up); text on paper reaches 4.5:1.
          final least = design == WidgetDesign.bold ? 3.0 : 4.5;
          expect(contrast(p.ink, p.background, under), greaterThanOrEqualTo(least), reason: '$where ink');
          expect(
            contrast(p.soft, p.background, under),
            greaterThanOrEqualTo(design == WidgetDesign.bold ? 2.6 : 4.5),
            reason: '$where soft',
          );
          expect(contrast(p.accent, p.background, under), greaterThanOrEqualTo(3), reason: '$where accent');
          expect(contrast(p.danger, p.background, under), greaterThanOrEqualTo(3), reason: '$where danger');
        }
      }
    }
  });

  group('in the app', () {
    final sent = <String>[];
    setUp(() async {
      sent.clear();
      await Harness.setUp();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('noteit/widgets'),
        (call) async {
          if (call.method == 'publish') sent.add(call.arguments as String);
          return null;
        },
      );
    });
    tearDown(Harness.tearDown);

    test('changes are written once, and only when something shows differently', () async {
      final service = HomeWidgetService();
      await sl<TaskRepository>().create(title: 'Call Mona', dueDate: LocalDate.today());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(Get.find<TaskStore>().loaded.value, isTrue);
      await service.publish();
      await service.publish();
      expect(sent, hasLength(1));
      expect(sent.single, contains('Call Mona'));
      await Get.find<SettingsService>().setWidgetTitles(false);
      await service.publish();
      expect(sent.last, isNot(contains('Call Mona')));
    });

    test('a design of a paid plan goes back to paper when the plan ends', () async {
      final service = HomeWidgetService();
      await Get.find<SettingsService>().setWidgetDesign('bold');
      expect(service.design, WidgetDesign.paper);
      PlanService.to.state.value = const AccountState(plan: Plan.smart);
      PlanService.to.plan.value = Plan.smart;
      expect(service.design, WidgetDesign.bold);
      expect(service.data()['pro'], false);
      PlanService.to.plan.value = Plan.genius;
      expect(service.data()['pro'], true);
      PlanService.to.plan.value = Plan.basic;
      expect(service.design, WidgetDesign.paper);
    });
  });

  group('choosing widgets', () {
    final pinned = <Object?>[];
    void launcher(WidgetTester t, {required bool canPin}) {
      pinned.clear();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('noteit/widgets'), (c) async {
        if (c.method == 'pin') pinned.add(c.arguments);
        return c.method == 'canPin' ? canPin : null;
      });
    }

    appTest('paid designs and widgets ask for the plan, the rest just work', (t) async {
      launcher(t, canPin: true);
      await t.runAsync(() => sl<TaskRepository>().create(title: 'Call Mona', dueDate: LocalDate.today()));
      await Harness.pump(t, const WidgetsView(), size: const Size(390, 1500));
      expect(find.text('Call Mona'), findsOneWidget);
      await t.tap(find.text('Bold'));
      await Harness.settle(t);
      expect(find.text('See plans'), findsOneWidget);
      expect(Get.find<SettingsService>().widgetDesign.value, isNot('bold'));
      Get.back<void>();
      await Harness.settle(t);

      expect(find.text('Add'), findsNWidgets(4));
      await t.tap(find.text('Add').first);
      await Harness.settle(t);
      expect(pinned, ['today']);

      await t.tap(find.text('Show task names'));
      await Harness.settle(t);
      expect(find.text('Call Mona'), findsNothing);

      PlanService.to.plan.value = Plan.genius;
      await Harness.settle(t);
      expect(find.text('Add'), findsNWidgets(5));
      await t.tap(find.text('Bold'));
      await Harness.settle(t);
      expect(Get.find<SettingsService>().widgetDesign.value, 'bold');
    });

    for (final lang in ['en', 'ar']) {
      appTest('fits a small phone with large text ($lang)', (t) async {
        launcher(t, canPin: lang == 'en');
        await t.runAsync(
          () => sl<TaskRepository>().create(
            title: 'A task with quite a long name that will not fit on one line',
            dueDate: LocalDate.today().addDays(-1),
            dueMinute: 990,
          ),
        );
        await Harness.pump(t, const WidgetsView(), locale: Locale(lang), size: const Size(320, 640), textScale: 1.3);
        for (var i = 0; i < 5; i++) {
          await t.drag(find.byType(ListView), const Offset(0, -350));
          await t.pump(const Duration(milliseconds: 80));
          expect(t.takeException(), isNull);
        }
      });
    }
  });
}
