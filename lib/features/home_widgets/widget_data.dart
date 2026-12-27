import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/task_planner.dart';
import 'widget_design.dart';

/// Everything the home-screen widgets show, worked out ahead of time.
///
/// Widgets run without the app, so the next days are all in here: at midnight
/// a widget turns the page by itself. Notes are never part of it, and neither
/// is anything in a private folder.
abstract final class WidgetData {
  /// Read by `WidgetStore.kt` and `WidgetData.swift`.
  static const version = 1;
  static const daysAhead = 14;
  static const _perDay = 12, _next = 6;

  static Map<String, Object?> build({
    required List<TaskItem> tasks,
    required Set<String> completionKeys,
    required LocalDate today,
    required WidgetPalette light,
    required WidgetPalette dark,
    required bool rtl,
    required bool showTitles,
    required bool pro,
    Set<String> privateFolders = const {},
    Map<LocalDate, int> focusMinutes = const {},
  }) {
    final visible = [
      for (final t in tasks)
        if (!t.isTrashed && !t.isSubtask && !privateFolders.contains(t.folderId)) t,
    ];
    String title(TaskItem t) => showTitles ? t.title : 'widget_hidden_title'.tr;
    // Tasks ticked off per day, for the week at a glance.
    final doneOn = <LocalDate, int>{};
    for (final t in visible) {
      final c = t.completedAt;
      if (!t.isRecurring && t.isDone && c != null) {
        final d = LocalDate.fromDateTime(c.toLocal());
        doneOn[d] = (doneOn[d] ?? 0) + 1;
      }
    }
    for (final t in visible.where((t) => t.isRecurring)) {
      for (var i = -6; i <= 0; i++) {
        final d = today.addDays(i);
        if (completionKeys.contains(TaskPlanner.key(t.id, d))) doneOn[d] = (doneOn[d] ?? 0) + 1;
      }
    }

    Map<String, Object?> dayStats(LocalDate d) => {
      'date': d.key,
      'letter': Fmt.weekdayNarrow(d.weekday),
      'done': doneOn[d] ?? 0,
      'focus': focusMinutes[d] ?? 0,
    };

    Map<String, Object?> day(LocalDate d) {
      final b = TaskPlanner.bucket(visible, completionKeys, today: d);
      Map<String, Object?> item(TaskItem t, {bool done = false, bool late = false, int streak = 0}) => {
        'id': t.id,
        'title': title(t),
        'when': late
            ? Fmt.relativeDate(t.dueDate!, today: d)
            : t.dueMinute == null
            ? ''
            : Fmt.minuteOfDay(t.dueMinute!),
        'kind': t.isRecurring
            ? 'routine'
            : t.isEvent
            ? 'event'
            : 'task',
        'priority': t.priority.index,
        'done': done,
        'late': late,
        if (streak > 1) 'streak': 'widget_streak'.trCount(streak),
      };
      final items = [
        for (final t in b.overdue) item(t, late: true),
        for (final t in b.today) item(t),
        for (final r in b.routinesToday)
          if (!r.done) item(r.task, streak: TaskPlanner.streak(r.task, completionKeys, today)),
        for (final t in b.doneToday) item(t, done: true),
        for (final r in b.routinesToday)
          if (r.done) item(r.task, done: true, streak: TaskPlanner.streak(r.task, completionKeys, today)),
      ];
      final open = items.where((i) => i['done'] == false).length;
      final next = _comingUp(visible, completionKeys, d);
      return {
        ...dayStats(d),
        'weekday': Fmt.weekdayLong(d.weekday),
        'short': Fmt.weekdayShort(d.weekday),
        'day': d.day,
        'title': Fmt.headerDate(d.toDateTime()),
        'open': open,
        'total': items.length,
        'summary': open == 0 ? (items.isEmpty ? 'widget_free' : 'widget_all_done').tr : 'widget_left'.trCount(open),
        'items': items.take(_perDay).toList(),
        'next': [
          for (final (t, on) in next.take(_next))
            {
              'id': t.id,
              'title': title(t),
              'when': [
                Fmt.relativeDate(on, today: d),
                if (t.dueMinute != null) Fmt.minuteOfDay(t.dueMinute!),
              ].join(' · '),
              'kind': t.isEvent ? 'event' : 'task',
              'priority': t.priority.index,
              'done': false,
              'late': false,
            },
        ],
      };
    }

    return {
      'version': version,
      'rtl': rtl,
      'pro': pro,
      'light': light.toJson(),
      'dark': dark.toJson(),
      'labels': {for (final k in _labels) k: 'widget_$k'.tr},
      'past': [for (var i = -6; i < 0; i++) dayStats(today.addDays(i))],
      'days': [for (var i = 0; i < daysAhead; i++) day(today.addDays(i))],
    };
  }

  static const _labels = [
    'today',
    'upcoming',
    'habits',
    'my_day',
    'note',
    'voice',
    'task',
    'scan',
    'nothing_next_body',
    'free_body',
    'week',
    'focus',
    'minutes',
    'pro_title',
    'pro_body',
  ];

  /// What is planned after [day], soonest first. Routines come back every
  /// few days by nature, so they stay on their own day.
  static List<(TaskItem, LocalDate)> _comingUp(List<TaskItem> tasks, Set<String> done, LocalDate day) {
    final out = [
      for (final t in tasks)
        if (!t.isDone && !t.isRecurring && t.dueDate != null && t.dueDate!.isAfter(day)) (t, t.dueDate!),
    ];
    out.sort((a, b) {
      final c = a.$2.compareTo(b.$2);
      return c != 0 ? c : (a.$1.dueMinute ?? 1440).compareTo(b.$1.dueMinute ?? 1440);
    });
    return out;
  }
}
