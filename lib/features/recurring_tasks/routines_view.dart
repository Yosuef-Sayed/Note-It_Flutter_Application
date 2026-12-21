import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/task_planner.dart';
import '../../routes/app_routes.dart';
import '../shared/stores.dart';
import '../tasks/tasks_view.dart' show QuickAddTask;

/// Routines dashboard: each recurring task with its week strip, streak and
/// completion rate. Checking a day affects only that occurrence.
class RoutinesBodySliver extends StatelessWidget {
  const RoutinesBodySliver({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Get.find<TaskStore>();
    return Obx(() {
      final routines = store.routines;
      final _ = store.completionKeys.length;
      if (routines.isEmpty) {
        return SliverToBoxAdapter(
          child: EmptyState(
            illustration: Illustration.routines,
            title: 'routines_empty_title'.tr,
            body: 'routines_empty_body'.tr,
            action: FilledButton.icon(
              onPressed: () => QuickAddTask.show(routine: true),
              icon: const Icon(Icons.repeat_rounded),
              label: Text('new_routine'.tr),
            ),
          ),
        );
      }
      final today = store.today.value;
      final dueToday = routines.where((r) => r.recurrence!.occursOn(today)).toList();
      final other = routines.where((r) => !r.recurrence!.occursOn(today)).toList();
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
        sliver: SliverList.list(
          children: [
            if (dueToday.isNotEmpty) ...[
              SectionHeader('due_today'.tr, count: dueToday.length),
              for (final r in dueToday)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.md),
                  child: RoutineCard(task: r),
                ),
            ],
            if (other.isNotEmpty) ...[
              SectionHeader('not_today'.tr, count: other.length),
              for (final r in other)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.md),
                  child: RoutineCard(task: r),
                ),
            ],
          ],
        ),
      );
    });
  }
}

class RoutinesView extends StatelessWidget {
  const RoutinesView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('routines_title'.tr)),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => QuickAddTask.show(routine: true),
      icon: const Icon(Icons.add_rounded),
      label: Text('new_routine'.tr),
    ),
    body: const CustomScrollView(
      slivers: [
        RoutinesBodySliver(),
        SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    ),
  );
}

class RoutineCard extends StatelessWidget {
  const RoutineCard({super.key, required this.task});
  final TaskItem task;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final store = Get.find<TaskStore>();
    final today = store.today.value;
    final keys = store.completionKeys;
    final rule = task.recurrence!;
    final weekStart = Get.find<SettingsService>().weekStart.value;
    var start = today;
    while (start.weekday != weekStart) {
      start = start.addDays(-1);
    }
    final week = [for (var i = 0; i < 7; i++) start.addDays(i)];
    final streak = TaskPlanner.streak(task, keys, today);
    final rate = (TaskPlanner.completionRate(task, keys, today) * 100).round();
    final next = rule.nextOnOrAfter(today.addDays(rule.occursOn(today) ? 1 : 0));

    return MarginCard(
      railColor: t.accent,
      onTap: () => Get.toNamed(Routes.task, arguments: task.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: AutoDirText(task.title, maxLines: 2, style: context.text.titleMedium)),
              if (streak > 0) ...[
                Icon(Icons.local_fire_department_rounded, size: 18, color: t.warning),
                Text('$streak', style: context.text.labelLarge?.copyWith(color: t.warning)),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [Fmt.recurrence(rule), if (task.dueMinute != null) Fmt.minuteOfDay(task.dueMinute!)].join(' · '),
            style: context.text.bodySmall,
          ),
          const SizedBox(height: Gap.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in week)
                _DayDot(
                  label: Fmt.weekdayNarrow(d.weekday),
                  scheduled: rule.occursOn(d),
                  done: keys.contains(TaskPlanner.key(task.id, d)),
                  isToday: d == today,
                  future: d.isAfter(today),
                  onTap: rule.occursOn(d) && !d.isAfter(today) ? () => store.toggleOccurrence(task, d) : null,
                ),
            ],
          ),
          const SizedBox(height: Gap.md),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: rate / 100, minHeight: 5),
                ),
              ),
              const SizedBox(width: Gap.md),
              Text('completion_rate'.tr.replaceAll('@percent', '$rate'), style: context.text.labelSmall),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: Gap.xs),
            Text('next_due'.tr.replaceAll('@date', Fmt.relativeDate(next)), style: context.text.labelSmall),
          ],
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.label,
    required this.scheduled,
    required this.done,
    required this.isToday,
    required this.future,
    this.onTap,
  });
  final String label;
  final bool scheduled;
  final bool done;
  final bool isToday;
  final bool future;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      checked: scheduled ? done : null,
      label: label,
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                if (!done) Haptics.success();
                onTap!();
              },
        child: Column(
          children: [
            Text(
              label,
              style: context.text.labelSmall?.copyWith(
                color: isToday ? t.ink : t.inkFaint,
                fontWeight: isToday ? FontWeight.w700 : null,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: Motion.medium,
              curve: Motion.stroke,
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: !scheduled ? Colors.transparent : (done ? t.accent : (future ? t.sunken : t.raised)),
                border: Border.all(
                  color: !scheduled ? t.line.withValues(alpha: 0.5) : (isToday ? t.accent : t.line),
                  width: isToday ? 2 : 1,
                ),
              ),
              child: done ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
            ),
          ],
        ),
      ),
    );
  }
}
