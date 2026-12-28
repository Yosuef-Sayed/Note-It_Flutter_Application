import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/date_resolver.dart';
import '../../routes/app_routes.dart';
import '../recurring_tasks/routines_view.dart';
import '../shared/stores.dart';
import '../shared/tags_filter.dart';
import '../shell/home_shell.dart';
import 'task_actions.dart';
import 'widgets/task_pickers.dart';
import 'widgets/task_tile.dart';

enum TaskFilter { all, today, upcoming, overdue, nodate, done }

class TasksController extends GetxController {
  final filter = TaskFilter.all.obs;
  final folderId = RxnString();
  final tagIds = <String>{}.obs;
  final segment = 0.obs; // 0 tasks, 1 routines
}

class TasksView extends StatelessWidget {
  const TasksView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(TasksController());
    final store = Get.find<TaskStore>();
    final org = Get.find<OrganizationStore>();
    final t = context.tokens;

    return DotGrid(
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Obx(() {
              final b = store.buckets;
              final tags = c.tagIds.toSet();
              bool inFolder(TaskItem x) =>
                  (c.folderId.value == null || x.folderId == c.folderId.value) && tags.every(x.tagIds.contains);
              List<TaskItem> f(List<TaskItem> l) => l.where(inFolder).toList();
              List<TaskItem> pool(TaskFilter f) => switch (f) {
                TaskFilter.all => [...b.overdue, ...b.today, ...b.upcoming, ...b.later, ...b.someday],
                TaskFilter.today => b.today,
                TaskFilter.upcoming => [...b.upcoming, ...b.later],
                TaskFilter.overdue => b.overdue,
                TaskFilter.nodate => b.someday,
                TaskFilter.done => b.done,
              };
              // What each other filter would show together with these.
              final shown = pool(c.filter.value);
              final sections = <(String, List<TaskItem>, Color?)>[
                if (c.filter.value == TaskFilter.all || c.filter.value == TaskFilter.overdue)
                  ('overdue'.tr, f(b.overdue), t.danger),
                if (c.filter.value == TaskFilter.all || c.filter.value == TaskFilter.today)
                  ('today'.tr, f(b.today), null),
                if (c.filter.value == TaskFilter.all || c.filter.value == TaskFilter.upcoming)
                  ('upcoming'.tr, f([...b.upcoming, ...b.later]), null),
                if (c.filter.value == TaskFilter.all || c.filter.value == TaskFilter.nodate)
                  ('filter_nodate'.tr, f(b.someday), null),
                if (c.filter.value == TaskFilter.done) ('completed'.tr, f(b.done), null),
              ];
              final empty = sections.every((s) => s.$2.isEmpty);
              final doneCount = f(b.done).length;
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: TabHeader(
                      title: HighlightTitle('tasks'.tr, style: context.text.displaySmall),
                      actions: const [SearchButton()],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
                    sliver: SliverToBoxAdapter(
                      child: InkSegmented<int>(
                        value: c.segment.value,
                        options: [Option(0, 'tasks'.tr), Option(1, 'routines'.tr)],
                        onChanged: (i) => c.segment.value = i,
                      ),
                    ),
                  ),
                  if (c.segment.value == 1)
                    const RoutinesBodySliver()
                  else ...[
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 56,
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.sm + 2),
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final fl in TaskFilter.values)
                              FilterPill(
                                label: 'filter_${fl.name}'.tr,
                                count: f(pool(fl)).length,
                                selected: c.filter.value == fl,
                                onTap: () => c.filter.value = fl,
                              ),
                            if (org.tags.isNotEmpty)
                              TagsFilter(
                                tags: org.tags,
                                selected: tags,
                                countOf: (id) => f(shown).where((x) => x.tagIds.contains(id)).length,
                                onToggle: (id) => tags.contains(id) ? c.tagIds.remove(id) : c.tagIds.add(id),
                                onClear: c.tagIds.clear,
                              ),
                            for (final folder in org.folders.where((x) => x.kind != FolderKind.notes))
                              FilterPill(
                                label: folder.name,
                                dot: Color(folder.color),
                                count: shown
                                    .where((x) => x.folderId == folder.id && tags.every(x.tagIds.contains))
                                    .length,
                                selected: c.folderId.value == folder.id,
                                onTap: () => c.folderId.value = c.folderId.value == folder.id ? null : folder.id,
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (!store.loaded.value)
                      const SliverToBoxAdapter(child: SizedBox(height: 400, child: SkeletonList()))
                    else if (empty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: HomeShell.bottomInset(context)),
                          child: EmptyState(
                            illustration: Illustration.tasks,
                            title: 'tasks_empty_title'.tr,
                            body: 'tasks_empty_body'.tr,
                          ),
                        ),
                      )
                    else
                      for (final s in sections)
                        if (s.$2.isNotEmpty) ...[
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 0),
                            sliver: SliverToBoxAdapter(child: SectionHeader(s.$1, count: s.$2.length)),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
                            sliver: SliverDragReorder<TaskItem>(
                              key: ValueKey(s.$1),
                              items: s.$2,
                              idOf: (x) => x.id,
                              itemBuilder: (_, x) => TaskTile(task: x),
                              onMenu: TaskActions.sheet,
                              onMove: c.filter.value == TaskFilter.done ? null : TaskActions.reorder,
                            ),
                          ),
                        ],
                    if (c.filter.value == TaskFilter.all && doneCount > 0)
                      SliverToBoxAdapter(
                        child: Center(
                          child: TextButton.icon(
                            onPressed: () => c.filter.value = TaskFilter.done,
                            icon: const Icon(Icons.done_all_rounded),
                            label: Text('completed_count'.trWith({'count': doneCount})),
                          ),
                        ),
                      ),
                  ],
                  SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context) + 64)),
                ],
              );
            }),
            PositionedDirectional(
              end: Gap.xl,
              bottom: HomeShell.fabBottom(context),
              child: Obx(
                () => AboveToast(
                  child: FloatingActionButton.extended(
                    heroTag: 'new-task',
                    backgroundColor: t.ink,
                    foregroundColor: t.paper,
                    onPressed: () => QuickAddTask.show(routine: c.segment.value == 1, folderId: c.folderId.value),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(c.segment.value == 1 ? 'new_routine'.tr : 'new_task'.tr),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom-sheet quick add with live natural-language date detection.
abstract final class QuickAddTask {
  static Future<void> show({bool routine = false, String? folderId, LocalDate? date, int? minute}) {
    final field = RequiredText(TextEditingController());
    final title = field.controller;
    // `date`/`minute` come from context (e.g. the calendar day). A date or
    // time typed in the title overrides them; one picked with a chip wins.
    final due = Rxn<LocalDate>();
    final dueMinute = RxnInt();
    final priority = TaskPriority.none.obs;
    final rule = Rxn<RecurrenceRule>(
      routine ? RecurrenceRule(frequency: RecurrenceFrequency.daily, start: date ?? LocalDate.today()) : null,
    );
    final kind = TaskKind.task.obs;
    final detected = RxnString();
    final typedDate = Rxn<LocalDate>();
    final typedMinute = RxnInt();
    title.addListener(() {
      final w = DateResolver.resolve(title.text, LocalDate.today());
      typedDate.value = w.date;
      typedMinute.value = w.minute;
      detected.value = w.isEmpty
          ? null
          : [
              if (w.date != null) Fmt.relativeDate(w.date!),
              if (w.minute != null) Fmt.minuteOfDay(w.minute!),
            ].join(' · ');
    });

    Future<void> save({bool openDetails = false}) async {
      if (!field.check()) return;
      final raw = title.text.trim();
      final w = DateResolver.resolve(raw, LocalDate.today());
      final clean = due.value == null && !w.isEmpty ? DateResolver.stripFrom(raw, w) : raw;
      final d = due.value ?? w.date ?? date;
      final m = dueMinute.value ?? w.minute ?? minute;
      final reminder = Get.find<SettingsService>().defaultReminder.value;
      final task = await sl<TaskRepository>().create(
        title: clean.isEmpty ? raw : clean,
        kind: kind.value,
        dueDate: rule.value == null ? d : null,
        dueMinute: m,
        priority: priority.value,
        folderId: folderId,
        recurrence: rule.value,
        reminderMinutesBefore: (d != null || rule.value != null) && m != null ? reminder : null,
      );
      Get.back();
      if (openDetails) await Get.toNamed(Routes.task, arguments: task.id);
    }

    return Dialogs.sheet(
      Builder(
        builder: (context) {
          final t = context.tokens;
          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
            child: Obx(
              () => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: title,
                    focusNode: field.focus,
                    autofocus: true,
                    style: context.text.titleLarge,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => save(),
                    decoration: InputDecoration(
                      hintText: routine ? 'new_routine'.tr : 'task_title_hint'.tr,
                      errorText: field.error.value,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                  if (detected.value != null && due.value == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.sm),
                      child: MetaPill(
                        icon: Icons.auto_awesome_rounded,
                        label: detected.value!,
                        color: t.accent,
                        filled: true,
                      ),
                    ),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      if (!routine)
                        ActionChip(
                          avatar: Icon(
                            kind.value == TaskKind.event
                                ? Icons.event_note_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          label: Text((kind.value == TaskKind.event ? 'item_event' : 'item_task').tr),
                          onPressed: () => kind.value = kind.value == TaskKind.event ? TaskKind.task : TaskKind.event,
                        ),
                      if (rule.value == null)
                        ActionChip(
                          avatar: const Icon(Icons.event_rounded, size: 18),
                          label: Text(
                            (due.value ?? typedDate.value ?? date) == null
                                ? 'due_date'.tr
                                : Fmt.relativeDate((due.value ?? typedDate.value ?? date)!),
                          ),
                          onPressed: () async {
                            final d = await TaskPickers.date(context, initial: due.value ?? date);
                            if (d != null) due.value = d;
                          },
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.schedule_rounded, size: 18),
                        label: Text(
                          (dueMinute.value ?? typedMinute.value ?? minute) == null
                              ? 'add_time'.tr
                              : Fmt.minuteOfDay((dueMinute.value ?? typedMinute.value ?? minute)!),
                        ),
                        onPressed: () async {
                          final m = await TaskPickers.time(context, initial: dueMinute.value ?? minute);
                          if (m != null) dueMinute.value = m;
                        },
                      ),
                      ActionChip(
                        avatar: Icon(Icons.flag_rounded, size: 18, color: t.priorityColor(priority.value.index)),
                        label: Text('priority_${priority.value.name}'.tr),
                        onPressed: () => priority.value = TaskPriority.values[(priority.value.index + 1) % 4],
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.repeat_rounded, size: 18),
                        label: Text(rule.value == null ? 'repeat'.tr : Fmt.recurrence(rule.value!)),
                        onPressed: () async {
                          final r = await TaskPickers.recurrence(rule.value, start: due.value ?? LocalDate.today());
                          if (r != null) rule.value = r.$1;
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.lg),
                  Row(
                    children: [
                      TextButton(onPressed: () => save(openDetails: true), child: Text('details'.tr)),
                      const Spacer(),
                      FilledButton(onPressed: save, child: Text('add'.tr)),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
      onDisposed: field.dispose,
    );
  }
}
