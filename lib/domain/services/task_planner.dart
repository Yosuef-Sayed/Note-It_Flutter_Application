import '../entities/entities.dart';

/// A recurring task's occurrence on a specific day.
class RoutineOccurrence {
  const RoutineOccurrence(this.task, this.date, this.done);
  final TaskItem task;
  final LocalDate date;
  final bool done;
}

class TaskBuckets {
  const TaskBuckets({
    required this.overdue,
    required this.today,
    required this.upcoming,
    required this.later,
    required this.someday,
    required this.doneToday,
    required this.done,
    required this.routinesToday,
  });

  final List<TaskItem> overdue;
  final List<TaskItem> today;
  final List<TaskItem> upcoming;
  final List<TaskItem> later;
  final List<TaskItem> someday;
  final List<TaskItem> doneToday;
  final List<TaskItem> done;
  final List<RoutineOccurrence> routinesToday;

  int get todayTotal => today.length + doneToday.length + routinesToday.length;
  int get todayDone => doneToday.length + routinesToday.where((r) => r.done).length;
  double get todayProgress => todayTotal == 0 ? 0 : todayDone / todayTotal;
}

/// Pure planning logic: groups tasks into the views the app shows.
abstract final class TaskPlanner {
  static TaskBuckets bucket(
    List<TaskItem> tasks,
    Set<String> completionKeys, {
    required LocalDate today,
    int upcomingDays = 7,
  }) {
    final overdue = <TaskItem>[];
    final todayList = <TaskItem>[];
    final upcoming = <TaskItem>[];
    final later = <TaskItem>[];
    final someday = <TaskItem>[];
    final doneToday = <TaskItem>[];
    final done = <TaskItem>[];
    final routines = <RoutineOccurrence>[];
    final horizon = today.addDays(upcomingDays);

    for (final t in tasks) {
      if (t.isTrashed || t.isSubtask) continue;
      if (t.isRecurring) {
        if (t.recurrence!.occursOn(today)) {
          routines.add(RoutineOccurrence(t, today, completionKeys.contains(key(t.id, today))));
        }
        continue;
      }
      if (t.isDone) {
        done.add(t);
        final c = t.completedAt;
        if (c != null && LocalDate.fromDateTime(c.toLocal()) == today) doneToday.add(t);
        continue;
      }
      if (t.isPastEvent(today)) {
        done.add(t);
        continue;
      }
      final due = t.dueDate;
      final planned = t.plannedFor == today;
      if (due == null) {
        (planned ? todayList : someday).add(t);
      } else if (due.isBefore(today)) {
        overdue.add(t);
      } else if (due == today || planned) {
        todayList.add(t);
      } else if (!due.isAfter(horizon)) {
        upcoming.add(t);
      } else {
        later.add(t);
      }
    }

    int byTimeThenPriority(TaskItem a, TaskItem b) {
      final da = a.dueDate, db = b.dueDate;
      if (da != null && db != null && da != db) return da.compareTo(db);
      final ta = a.dueMinute ?? 24 * 60, tb = b.dueMinute ?? 24 * 60;
      if (ta != tb) return ta.compareTo(tb);
      return b.priority.index.compareTo(a.priority.index);
    }

    // A manual order (drag and drop) wins; tasks never dragged share the
    // default order value and fall back to time, then priority.
    int manualFirst(TaskItem a, TaskItem b) =>
        a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : byTimeThenPriority(a, b);
    // Lists that span several days always stay in date order.
    int dateThenManual(TaskItem a, TaskItem b) => a.dueDate != b.dueDate ? byTimeThenPriority(a, b) : manualFirst(a, b);

    overdue.sort(manualFirst);
    todayList.sort(manualFirst);
    upcoming.sort(dateThenManual);
    later.sort(dateThenManual);
    someday.sort(manualFirst);
    DateTime ended(TaskItem t) => t.completedAt ?? (t.isEvent ? t.dueDateTime : null) ?? t.updatedAt;
    done.sort((a, b) => ended(b).compareTo(ended(a)));
    routines.sort((a, b) {
      if (a.done != b.done) return a.done ? 1 : -1;
      return (a.task.dueMinute ?? 9999).compareTo(b.task.dueMinute ?? 9999);
    });

    return TaskBuckets(
      overdue: overdue,
      today: todayList,
      upcoming: upcoming,
      later: later,
      someday: someday,
      doneToday: doneToday,
      done: done,
      routinesToday: routines,
    );
  }

  static String key(String taskId, LocalDate date) => '$taskId|${date.key}';

  /// Everything scheduled on [day] (one-off due/planned + routine occurrences).
  static List<Object> agendaFor(List<TaskItem> tasks, Set<String> completionKeys, LocalDate day) {
    final out = <Object>[];
    for (final t in tasks) {
      if (t.isTrashed || t.isSubtask) continue;
      if (t.isRecurring) {
        if (t.recurrence!.occursOn(day)) {
          out.add(RoutineOccurrence(t, day, completionKeys.contains(key(t.id, day))));
        }
      } else if (t.dueDate == day) {
        out.add(t);
      }
    }
    return out;
  }

  /// Consecutive completed occurrences ending today (or yesterday if today's
  /// occurrence is not done yet — an open day doesn't break a streak).
  static int streak(TaskItem task, Set<String> completionKeys, LocalDate today) {
    final rule = task.recurrence;
    if (rule == null) return 0;
    var count = 0;
    var cursor = today;
    final occ = rule.occurrences(today.addDays(-400), today).reversed.toList();
    for (final d in occ) {
      if (d.isAfter(cursor)) continue;
      final isDone = completionKeys.contains(key(task.id, d));
      if (d == today && !isDone) continue;
      if (!isDone) break;
      count++;
      cursor = d;
    }
    return count;
  }

  /// Share of scheduled occurrences completed within the last [days].
  static double completionRate(TaskItem task, Set<String> keys, LocalDate today, {int days = 30}) {
    final rule = task.recurrence;
    if (rule == null) return 0;
    final occ = rule.occurrences(today.addDays(-(days - 1)), today);
    if (occ.isEmpty) return 0;
    final done = occ.where((d) => keys.contains(key(task.id, d))).length;
    return done / occ.length;
  }
}

/// Eisenhower matrix quadrants.
enum Quadrant { doFirst, schedule, delegate, later }

abstract final class Eisenhower {
  /// Days ahead (inclusive) at which a dated task counts as urgent when its
  /// urgency is automatic. Overdue tasks are always urgent.
  static const urgentWithinDays = 2;

  static bool isImportant(TaskItem t) => t.priority.index >= TaskPriority.medium.index;

  static bool isUrgent(TaskItem t, LocalDate today) => switch (t.urgency) {
    Urgency.urgent => true,
    Urgency.notUrgent => false,
    Urgency.auto => t.dueDate != null && today.daysUntil(t.dueDate!) <= urgentWithinDays,
  };

  static Quadrant of(TaskItem t, LocalDate today) {
    final i = isImportant(t), u = isUrgent(t, today);
    return i ? (u ? Quadrant.doFirst : Quadrant.schedule) : (u ? Quadrant.delegate : Quadrant.later);
  }

  /// The edit that moves [t] into [q] with the smallest change: importance
  /// via priority (kept if already on the right side), urgency via the
  /// explicit override.
  static TaskItem moveTo(TaskItem t, Quadrant q) {
    final wantImportant = q == Quadrant.doFirst || q == Quadrant.schedule;
    final wantUrgent = q == Quadrant.doFirst || q == Quadrant.delegate;
    var p = t.priority;
    if (wantImportant && !isImportant(t)) p = TaskPriority.high;
    if (!wantImportant && isImportant(t)) p = TaskPriority.low;
    return t.copyWith(priority: p, urgency: wantUrgent ? Urgency.urgent : Urgency.notUrgent);
  }
}
