import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/date_resolver.dart';
import '../../routes/app_routes.dart';
import '../recurring_tasks/routines_view.dart';
import '../shared/stores.dart';
import '../shell/home_shell.dart';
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
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Expanded(child: HighlightTitle('tasks'.tr, style: context.text.displaySmall)),
                          IconCircleButton(
                            icon: Icons.search_rounded,
                            tooltip: 'search'.tr,
                            onTap: () => Get.toNamed(Routes.search),
                          ),
                          const SizedBox(width: Gap.sm),
                          const HubButton(),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
                    sliver: SliverToBoxAdapter(
                      child: _Segmented(
                        index: c.segment.value,
                        labels: ['tasks'.tr, 'routines'.tr],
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
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: Gap.sm),
                                child: ChoiceChip(
                                  label: Text('filter_${fl.name}'.tr),
                                  selected: c.filter.value == fl,
                                  showCheckmark: false,
                                  onSelected: (_) => c.filter.value = fl,
                                ),
                              ),
                            for (final folder in org.folders.where((x) => x.kind != FolderKind.notes))
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: Gap.sm),
                                child: ChoiceChip(
                                  avatar: CircleAvatar(backgroundColor: Color(folder.color), radius: 5),
                                  label: Text(folder.name),
                                  selected: c.folderId.value == folder.id,
                                  showCheckmark: false,
                                  onSelected: (v) => c.folderId.value = v ? folder.id : null,
                                ),
                              ),
                            for (final tag in org.tags)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: Gap.sm),
                                child: FilterChip(
                                  avatar: CircleAvatar(backgroundColor: Color(tag.color), radius: 5),
                                  label: Text('#${tag.name}'),
                                  selected: c.tagIds.contains(tag.id),
                                  showCheckmark: false,
                                  onSelected: (v) => v ? c.tagIds.add(tag.id) : c.tagIds.remove(tag.id),
                                ),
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
                            sliver: SliverList.builder(
                              itemCount: s.$2.length,
                              itemBuilder: (_, i) => TaskTile(task: s.$2[i]),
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
                () => FloatingActionButton.extended(
                  heroTag: 'new-task',
                  backgroundColor: t.ink,
                  foregroundColor: t.paper,
                  onPressed: () => QuickAddTask.show(routine: c.segment.value == 1, folderId: c.folderId.value),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(c.segment.value == 1 ? 'new_routine'.tr : 'new_task'.tr),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.index, required this.labels, required this.onChanged});
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.pill)),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: Motion.medium,
                curve: Motion.stroke,
                start: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.raised,
                    borderRadius: BorderRadius.circular(Radii.pill),
                    boxShadow: t.softShadow,
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Radii.pill),
                          onTap: () => onChanged(i),
                          child: Center(
                            child: Text(
                              labels[i],
                              style: context.text.labelLarge?.copyWith(color: i == index ? t.ink : t.inkSoft),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Bottom-sheet quick add with live natural-language date detection.
abstract final class QuickAddTask {
  static Future<void> show({bool routine = false, String? folderId, LocalDate? date, int? minute}) {
    final title = TextEditingController();
    // `date`/`minute` come from context (e.g. the calendar day). A date or
    // time typed in the title overrides them; one picked with a chip wins.
    final due = Rxn<LocalDate>();
    final dueMinute = RxnInt();
    final priority = TaskPriority.none.obs;
    final rule = Rxn<RecurrenceRule>(
      routine ? RecurrenceRule(frequency: RecurrenceFrequency.daily, start: date ?? LocalDate.today()) : null,
    );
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
      final raw = title.text.trim();
      if (raw.isEmpty) return;
      final w = DateResolver.resolve(raw, LocalDate.today());
      final clean = due.value == null && !w.isEmpty ? DateResolver.stripFrom(raw, w) : raw;
      final d = due.value ?? w.date ?? date;
      final m = dueMinute.value ?? w.minute ?? minute;
      final reminder = Get.find<SettingsService>().defaultReminder.value;
      final task = await sl<TaskRepository>().create(
        title: clean.isEmpty ? raw : clean,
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
                    autofocus: true,
                    style: context.text.titleLarge,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => save(),
                    decoration: InputDecoration(
                      hintText: routine ? 'new_routine'.tr : 'task_title_hint'.tr,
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
      onDisposed: title.dispose,
    );
  }
}
