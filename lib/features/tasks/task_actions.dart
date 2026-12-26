import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../organization/pickers.dart';
import '../shared/stores.dart';
import 'widgets/task_pickers.dart';

/// Options for a task (press and hold), and its manual reordering.
abstract final class TaskActions {
  static TaskRepository get _repo => sl<TaskRepository>();

  /// Dated lists stay in date order, so a task can only be arranged among
  /// tasks of the same day; dropping it next to another day's says why.
  static Future<void> reorder(TaskItem t, TaskItem? above, TaskItem? below) async {
    final sameDay = above?.dueDate == t.dueDate || below?.dueDate == t.dueDate;
    final today = Get.find<TaskStore>().today.value;
    final past = t.dueDate != null && t.dueDate!.isBefore(today);
    if (t.dueDate != null && !past && !sameDay) {
      Toast.show('tasks_sorted_by_date'.tr);
      return;
    }
    await _repo.moveBetween(t.id, above: above?.id, below: below?.id);
  }

  static Future<void> sheet(TaskItem task) => Dialogs.sheet(
    Builder(
      builder: (context) {
        final t = context.tokens;
        final today = LocalDate.today();
        Future<void> save(TaskItem x) async {
          Get.back();
          await _repo.save(x);
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              title: AutoDirText(task.title, maxLines: 2, style: context.text.titleLarge),
              subtitle: task.dueDate == null ? null : Text(Fmt.due(task)),
            ),
            if (!task.isRecurring)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
                child: Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final (label, d) in [
                      ('today', today),
                      ('tomorrow', today.addDays(1)),
                      ('next_week', today.addDays(7)),
                    ])
                      ChoiceChip(
                        label: Text(label.tr),
                        showCheckmark: false,
                        selected: task.dueDate == d,
                        onSelected: (_) => save(task.copyWith(dueDate: d)),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.event_rounded, size: 16),
                      label: Text('pick_date'.tr),
                      onPressed: () async {
                        Get.back();
                        final d = await TaskPickers.date(Get.context!, initial: task.dueDate);
                        if (d == null) return;
                        await _repo.save(
                          TaskPickers.isClear(d)
                              ? task.copyWith(clearDue: true, clearReminder: true)
                              : task.copyWith(dueDate: d),
                        );
                      },
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
              child: Row(
                children: [
                  for (final p in TaskPriority.values)
                    IconButton(
                      tooltip: 'priority_${p.name}'.tr,
                      isSelected: task.priority == p,
                      style: task.priority == p ? IconButton.styleFrom(backgroundColor: t.accentSoft) : null,
                      icon: Icon(p == TaskPriority.none ? Icons.flag_outlined : Icons.flag_rounded),
                      color: t.priorityColor(p.index),
                      onPressed: () => save(task.copyWith(priority: p)),
                    ),
                ],
              ),
            ),
            SheetAction(
              icon: Icons.open_in_full_rounded,
              label: 'details'.tr,
              onTap: () {
                Get.back();
                Get.toNamed(Routes.task, arguments: task.id);
              },
            ),
            SheetAction(
              icon: Icons.drive_file_move_outline,
              label: 'move_to_folder'.tr,
              onTap: () async {
                Get.back();
                final f = await FolderPicker.show(current: task.folderId, kind: FolderKind.tasks);
                if (f == null) return;
                await _repo.save(f.isEmpty ? task.copyWith(clearFolder: true) : task.copyWith(folderId: f));
              },
            ),
            SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'trash'.tr,
              danger: true,
              onTap: () async {
                Get.back();
                await _repo.trash(task.id);
                Toast.show('moved_to_trash'.tr, actionLabel: 'undo'.tr, onAction: () => _repo.restore(task.id));
              },
            ),
            const SizedBox(height: Gap.md),
          ],
        );
      },
    ),
  );
}
