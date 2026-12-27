// Sample data for looking at the home-screen widgets without the app:
//
//   OUT=dir flutter test tool/widget_sample.dart
//
// Writes one JSON file per language and design. WidgetPreviewActivity (in
// Android test builds) and the iOS widget previews read them.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:note_it/core/localization/app_translations.dart';
import 'package:note_it/core/theme/app_colors.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/services/task_planner.dart';
import 'package:note_it/features/home_widgets/widget_data.dart';
import 'package:note_it/features/home_widgets/widget_design.dart';

void main() {
  test('write samples', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    Get.testMode = true;
    Get.addTranslations(AppTranslations().keys);
    final out = Directory(Platform.environment['OUT']!)..createSync(recursive: true);
    final today = LocalDate.today();
    final made = DateTime.now().subtract(const Duration(days: 20));
    final start = today.addDays(-20);
    var n = 0;
    TaskItem task(
      String title, {
      int? day,
      int? minute,
      int priority = 0,
      bool event = false,
      bool routine = false,
      int? doneDaysAgo,
    }) => TaskItem(
      id: 'sample-${n++}',
      title: title,
      createdAt: made,
      updatedAt: made,
      dueDate: day == null ? null : today.addDays(day),
      dueMinute: minute,
      priority: TaskPriority.fromIndex(priority),
      kind: event ? TaskKind.event : TaskKind.task,
      recurrence: routine ? RecurrenceRule(frequency: RecurrenceFrequency.daily, start: start) : null,
      isDone: doneDaysAgo != null,
      completedAt: doneDaysAgo == null ? null : DateTime.now().subtract(Duration(days: doneDaysAgo)),
    );

    for (final ar in [false, true]) {
      Get.locale = Locale(ar ? 'ar' : 'en');
      String t(String en, String arabic) => ar ? arabic : en;
      n = 0;
      final tasks = [
        task(t('Finish the Flutter project', 'خلّص مشروع Flutter'), day: 0, minute: 14 * 60, priority: 3),
        task(t('Call the dentist', 'كلّم دكتور السنان'), day: 0, minute: 16 * 60 + 30, priority: 2),
        task(t('Dinner with Mona', 'عشا مع منى'), day: 0, minute: 20 * 60, event: true),
        task(t('Pay the internet bill', 'ادفع فاتورة النت'), day: 0, doneDaysAgo: 0),
        task(t('Drink water', 'اشرب مية'), routine: true),
        task(t('Read 10 pages', 'اقرا 10 صفحات'), routine: true),
        task(t('Buy groceries', 'هات طلبات البيت'), day: 1, minute: 11 * 60),
        task(t('Physics exam', 'امتحان الفيزيا'), day: 3, minute: 9 * 60, event: true, priority: 3),
        task(t('Send the report', 'ابعت التقرير'), day: 5),
        for (final (ago, count) in [(1, 4), (2, 2), (3, 5), (4, 0), (5, 3), (6, 1)])
          for (var i = 0; i < count; i++) task('done', doneDaysAgo: ago),
      ];
      final done = {
        for (final r in tasks.where((t) => t.isRecurring))
          for (var i = r == tasks[4] ? 0 : 1; i < 8; i++) TaskPlanner.key(r.id, today.addDays(-i)),
      };
      for (final design in WidgetDesign.values) {
        for (final pro in [true, if (design == WidgetDesign.paper) false]) {
          final json = WidgetData.build(
            tasks: tasks,
            completionKeys: done,
            today: today,
            light: design.palette(AccentOption.iris, dark: false),
            dark: design.palette(AccentOption.iris, dark: true),
            rtl: ar,
            showTitles: true,
            pro: pro,
            focusMinutes: {today: 75},
          );
          File('${out.path}/${ar ? 'ar' : 'en'}_${design.name}${pro ? '' : '_free'}.json')
              .writeAsStringSync(jsonEncode(json));
        }
      }
    }
  });
}
