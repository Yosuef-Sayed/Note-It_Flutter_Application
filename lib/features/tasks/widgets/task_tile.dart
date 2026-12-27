import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/paper.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/repositories/repositories.dart';
import '../../../routes/app_routes.dart';
import '../../shared/stores.dart';

/// One task row. For recurring tasks pass [occurrence] to check off that
/// day's occurrence only.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    this.occurrence,
    this.occurrenceDone = false,
    this.dense = false,
    this.swipe = true,
  });

  final TaskItem task;
  final LocalDate? occurrence;
  final bool occurrenceDone;
  final bool dense;
  final bool swipe;

  bool get _done => occurrence != null ? occurrenceDone : task.isDone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final store = Get.find<TaskStore>();
    final org = Get.find<OrganizationStore>();
    final now = DateTime.now();
    final overdue = occurrence == null && task.isOverdue(now);
    final folder = org.folder(task.folderId);

    final meta = <Widget>[
      if (occurrence == null && task.dueDate != null)
        MetaPill(
          icon: task.isEvent
              ? Icons.event_note_rounded
              : task.isDeadline
              ? Icons.hourglass_bottom_rounded
              : Icons.event_rounded,
          label: Fmt.due(task),
          color: overdue ? t.danger : (task.isEvent ? t.accent : t.inkSoft),
          filled: overdue || task.isEvent,
        ),
      if (occurrence != null && task.dueMinute != null)
        MetaPill(icon: Icons.schedule_rounded, label: Fmt.minuteOfDay(task.dueMinute!)),
      if (task.isRecurring) MetaPill(icon: Icons.repeat_rounded, label: Fmt.recurrence(task.recurrence!)),
      if (task.hasReminder) Icon(Icons.notifications_active_outlined, size: 15, color: t.inkFaint),
      if (folder != null) MetaPill(label: folder.name, color: Color(folder.color), filled: true),
      for (final id in task.tagIds.take(2))
        if (org.tag(id) case final tag?) MetaPill(label: tagLabel(tag.name), color: Color(tag.color)),
    ];

    final tile = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: () => Get.toNamed(Routes.task, arguments: task.id),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: dense ? 0 : 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              InkCheck(
                value: _done,
                label: task.title,
                color: task.priority.index >= 2 ? t.priorityColor(task.priority.index) : null,
                onChanged: (_) {
                  if (occurrence != null) {
                    store.toggleOccurrence(task, occurrence!);
                  } else {
                    store.toggle(task);
                    if (!task.isDone) {
                      Toast.show(
                        'task_done'.tr,
                        actionLabel: 'undo'.tr,
                        onAction: () => store.toggle(task.copyWith(isDone: true)),
                      );
                    }
                  }
                },
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: Motion.medium,
                        style: context.text.bodyLarge!.copyWith(
                          color: _done ? t.inkFaint : t.ink,
                          decoration: _done ? TextDecoration.lineThrough : null,
                          decorationColor: t.inkFaint,
                          fontWeight: FontWeight.w500,
                        ),
                        child: AutoDirText(task.title.isEmpty ? 'untitled'.tr : task.title, maxLines: 2),
                      ),
                      if (meta.isNotEmpty && !_done) ...[
                        const SizedBox(height: 5),
                        Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: meta),
                      ],
                    ],
                  ),
                ),
              ),
              if (task.priority == TaskPriority.high && !_done)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: Gap.sm),
                  child: Icon(Icons.flag_rounded, size: 18, color: t.danger),
                ),
            ],
          ),
        ),
      ),
    );

    if (!swipe || occurrence != null) return tile;
    return Dismissible(
      key: ValueKey('task-${task.id}'),
      background: _SwipeBg(color: t.success, icon: Icons.check_rounded, alignStart: true),
      secondaryBackground: _SwipeBg(color: t.danger, icon: Icons.delete_outline_rounded, alignStart: false),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          await store.toggle(task);
          return false; // stays in list (moves to completed via stream)
        }
        return true;
      },
      onDismissed: (_) async {
        final repo = sl<TaskRepository>();
        await repo.trash(task.id);
        Toast.show('moved_to_trash'.tr, actionLabel: 'undo'.tr, onAction: () => repo.restore(task.id));
      },
      child: tile,
    );
  }
}

class _SwipeBg extends StatelessWidget {
  const _SwipeBg({required this.color, required this.icon, required this.alignStart});
  final Color color;
  final IconData icon;
  final bool alignStart;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(Radii.md)),
    padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
    alignment: alignStart ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
    child: Icon(icon, color: color),
  );
}
