import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/task_planner.dart';
import '../../routes/app_routes.dart';
import '../shared/stores.dart';

/// Eisenhower priority matrix. Importance comes from priority, urgency from
/// the due date (or an explicit override), so most tasks sort themselves;
/// dragging a task to another quadrant sets the minimum needed to move it.
class MatrixView extends StatelessWidget {
  const MatrixView({super.key});

  static const _meta = {
    Quadrant.doFirst: (Icons.local_fire_department_rounded, Color(0xFFE5484D)),
    Quadrant.schedule: (Icons.event_available_rounded, Color(0xFF3B82F6)),
    Quadrant.delegate: (Icons.forward_to_inbox_rounded, Color(0xFFF2A516)),
    Quadrant.later: (Icons.inventory_2_outlined, Color(0xFF8B8FA3)),
  };

  @override
  Widget build(BuildContext context) {
    final store = Get.find<TaskStore>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: Text('priority_matrix'.tr),
        actions: [
          IconButton(
            tooltip: 'help'.tr,
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => Dialogs.sheet(
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
                child: Builder(
                  builder: (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('priority_matrix'.tr, style: context.text.titleLarge),
                      const SizedBox(height: Gap.md),
                      Text('matrix_help'.tr, style: context.text.bodyMedium),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: DotGrid(
        child: Obx(() {
          final today = store.today.value;
          final open = store.tasks
              .where((x) => !x.isDone && !x.isTrashed && !x.isSubtask && !x.isRecurring && !x.isPastEvent(today))
              .toList();
          final byQ = {for (final q in Quadrant.values) q: <TaskItem>[]};
          for (final x in open) {
            byQ[Eisenhower.of(x, today)]!.add(x);
          }
          for (final l in byQ.values) {
            l.sort((a, b) {
              final da = a.dueDate, db = b.dueDate;
              if (da != null && db != null) return da.compareTo(db);
              if (da != null) return -1;
              if (db != null) return 1;
              return b.priority.index - a.priority.index;
            });
          }
          return LayoutBuilder(
            builder: (context, box) {
              Widget cell(Quadrant q) =>
                  _QuadrantCard(quadrant: q, tasks: byQ[q]!, icon: _meta[q]!.$1, color: _meta[q]!.$2, today: today);
              return Padding(
                padding: EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.md + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: 20),
                        Expanded(child: _axis(context, 'matrix_urgent'.tr, t)),
                        Expanded(child: _axis(context, 'matrix_not_urgent'.tr, t)),
                      ],
                    ),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _sideAxis(context, 'matrix_important'.tr, t),
                          Expanded(child: cell(Quadrant.doFirst)),
                          Expanded(child: cell(Quadrant.schedule)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _sideAxis(context, 'matrix_not_important'.tr, t),
                          Expanded(child: cell(Quadrant.delegate)),
                          Expanded(child: cell(Quadrant.later)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        }),
      ),
    );
  }

  Widget _axis(BuildContext context, String label, NoteItTokens t) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.xs),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: context.text.labelSmall?.copyWith(color: t.inkSoft),
    ),
  );

  Widget _sideAxis(BuildContext context, String label, NoteItTokens t) => SizedBox(
    width: 20,
    child: Center(
      child: RotatedBox(
        quarterTurns: 3,
        child: Text(label, style: context.text.labelSmall?.copyWith(color: t.inkSoft), maxLines: 1),
      ),
    ),
  );
}

class _QuadrantCard extends StatelessWidget {
  const _QuadrantCard({
    required this.quadrant,
    required this.tasks,
    required this.icon,
    required this.color,
    required this.today,
  });
  final Quadrant quadrant;
  final List<TaskItem> tasks;
  final IconData icon;
  final Color color;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DragTarget<TaskItem>(
      onWillAcceptWithDetails: (d) => Eisenhower.of(d.data, today) != quadrant,
      onAcceptWithDetails: (d) async {
        final before = d.data;
        await sl<TaskRepository>().save(Eisenhower.moveTo(before, quadrant));
        Haptics.success();
        Toast.show(
          'matrix_moved'.trParams({'q': 'quadrant_${quadrant.name}'.tr}),
          actionLabel: 'undo'.tr,
          onAction: () => sl<TaskRepository>().save(before),
        );
      },
      builder: (context, cand, _) => AnimatedContainer(
        duration: Motion.fast,
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: cand.isNotEmpty ? color.withValues(alpha: 0.18) : t.raised,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(
            color: cand.isNotEmpty ? color : color.withValues(alpha: 0.35),
            width: cand.isNotEmpty ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(Gap.md, Gap.sm, Gap.sm, Gap.sm),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.lg)),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: Gap.xs),
                  Expanded(
                    child: Text(
                      'quadrant_${quadrant.name}'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge?.copyWith(
                        color: AppColors.legible(color, t.raised),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${tasks.length}',
                    style: context.text.labelMedium?.copyWith(color: AppColors.legible(color, t.raised)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: tasks.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Gap.sm),
                        child: Text(
                          'quadrant_${quadrant.name}_hint'.tr,
                          textAlign: TextAlign.center,
                          style: context.text.bodySmall?.copyWith(color: t.inkFaint),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(Gap.xs),
                      itemCount: tasks.length,
                      itemBuilder: (_, i) => _MatrixTask(task: tasks[i], color: color, today: today),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatrixTask extends StatelessWidget {
  const _MatrixTask({required this.task, required this.color, required this.today});
  final TaskItem task;
  final Color color;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final overdue = !task.isEvent && task.dueDate != null && task.dueDate!.isBefore(today);
    final chip = Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 6),
      decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.sm)),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: Checkbox(
              value: false,
              visualDensity: VisualDensity.compact,
              side: BorderSide(color: color, width: 1.5),
              onChanged: (_) {
                Haptics.success();
                sl<TaskRepository>().setDone(task.id, true);
              },
            ),
          ),
          const SizedBox(width: Gap.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoDirText(task.title, maxLines: 2, style: context.text.bodySmall?.copyWith(color: t.ink)),
                if (task.dueDate != null)
                  Text(
                    Fmt.relativeDate(task.dueDate!),
                    style: context.text.labelSmall?.copyWith(color: overdue ? t.danger : t.inkSoft, fontSize: 10),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return LongPressDraggable<TaskItem>(
      data: task,
      delay: const Duration(milliseconds: 300),
      hapticFeedbackOnStart: true,
      feedback: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Opacity(opacity: 0.9, child: chip),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: chip),
      child: GestureDetector(
        onTap: () => Get.toNamed(Routes.task, arguments: task.id),
        child: chip,
      ),
    );
  }
}
