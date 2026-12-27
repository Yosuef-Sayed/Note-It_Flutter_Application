import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/task_planner.dart';
import '../attachments/attachment_strip.dart';
import '../notifications/notification_service.dart';
import '../organization/pickers.dart';
import '../shared/stores.dart';
import 'task_actions.dart';
import 'widgets/task_pickers.dart';
import 'widgets/task_tile.dart';

class TaskDetailController extends GetxController {
  TaskDetailController(this.id);
  final String id;
  final _repo = sl<TaskRepository>();
  final task = Rxn<TaskItem>();
  final subtasks = <TaskItem>[].obs;
  final title = TextEditingController();
  final notes = TextEditingController();
  final subtask = RequiredText(TextEditingController());
  TextEditingController get newSubtask => subtask.controller;
  StreamSubscription<TaskItem?>? _t;
  StreamSubscription<List<TaskItem>>? _s;
  Timer? _debounce;
  bool _loaded = false;

  @override
  void onInit() {
    super.onInit();
    _t = _repo.watchTask(id).listen((v) {
      task.value = v;
      if (v != null && !_loaded) {
        title.text = v.title;
        notes.text = v.notes;
        _loaded = true;
      }
    });
    _s = _repo.watchSubtasks(id).listen(subtasks.assignAll);
    title.addListener(_onText);
    notes.addListener(_onText);
  }

  void _onText() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), flushText);
  }

  Future<void> flushText() async {
    _debounce?.cancel();
    final t = task.value;
    if (t == null) return;
    if (t.title == title.text.trim() && t.notes == notes.text) return;
    await saveTask(t.copyWith(title: title.text.trim().isEmpty ? t.title : title.text.trim(), notes: notes.text));
  }

  Future<void> saveTask(TaskItem t) async {
    await _repo.save(t);
    if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
  }

  Future<void> addSubtask() async {
    if (!subtask.check()) return;
    final v = newSubtask.text.trim();
    newSubtask.clear();
    await _repo.create(title: v, parentId: id);
  }

  @override
  void onClose() {
    flushText();
    _t?.cancel();
    _s?.cancel();
    title.dispose();
    notes.dispose();
    subtask.dispose();
    super.onClose();
  }
}

class TaskDetailView extends StatefulWidget {
  const TaskDetailView({super.key});
  @override
  State<TaskDetailView> createState() => _TaskDetailViewState();
}

class _TaskDetailViewState extends State<TaskDetailView> {
  // Read once: while a sheet is open `Get.arguments` belongs to the sheet
  // (null), and any rebuild of this screen would fail.
  final id = Get.arguments as String;
  late final c = Get.put(TaskDetailController(id), tag: id);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        actions: [
          Obx(() {
            final task = c.task.value;
            if (task == null) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'delete'.tr,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                await sl<TaskRepository>().trash(task.id);
                Get.back();
                Toast.show(
                  'moved_to_trash'.tr,
                  actionLabel: 'undo'.tr,
                  onAction: () => sl<TaskRepository>().restore(task.id),
                );
              },
            );
          }),
        ],
      ),
      body: Obx(() {
        final task = c.task.value;
        if (task == null) return const BrandLoader();
        final store = Get.find<TaskStore>();
        final org = Get.find<OrganizationStore>();
        final folder = org.folder(task.folderId);
        return ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(Gap.md, 0, Gap.xl, Gap.huge),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: task.isRecurring
                      ? InkCheck(
                          value: store.isOccurrenceDone(task.id, store.today.value),
                          label: 'mark_done'.tr,
                          onChanged: (_) => store.toggleOccurrence(task, store.today.value),
                        )
                      : InkCheck(value: task.isDone, label: 'mark_done'.tr, onChanged: (_) => store.toggle(task)),
                ),
                Expanded(
                  child: TextField(
                    controller: c.title,
                    maxLines: null,
                    style: context.text.headlineSmall?.copyWith(
                      decoration: task.isDone ? TextDecoration.lineThrough : null,
                      color: task.isDone ? t.inkFaint : t.ink,
                    ),
                    textDirection: detectDirection(c.title.text),
                    decoration: InputDecoration(
                      hintText: 'task_title_hint'.tr,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: Gap.sm),
              child: Column(
                children: [
                  const SizedBox(height: Gap.sm),
                  if (!task.isSubtask)
                    _Field(
                      icon: task.isEvent ? Icons.event_note_rounded : Icons.check_circle_outline_rounded,
                      label: 'item_kind'.tr,
                      value: (task.isEvent ? 'item_event' : 'item_task').tr,
                      onTap: () async {
                        final k = await TaskPickers.kind(task.kind);
                        if (k != null) await c.saveTask(task.copyWith(kind: k));
                      },
                    ),
                  if (!task.isRecurring)
                    _Field(
                      icon: Icons.event_rounded,
                      label: (task.isEvent ? 'event_date' : 'due_date').tr,
                      value: task.dueDate == null ? 'no_date'.tr : Fmt.relativeDate(task.dueDate!),
                      color: task.isOverdue(DateTime.now()) ? t.danger : null,
                      onTap: () async {
                        final d = await TaskPickers.date(context, initial: task.dueDate);
                        if (d == null) return;
                        await c.saveTask(
                          TaskPickers.isClear(d)
                              ? task.copyWith(
                                  clearDue: true,
                                  clearReminder: true,
                                  clearRemindAt: true,
                                  clearWhenPhrase: true,
                                  isDeadline: false,
                                )
                              : task.copyWith(dueDate: d, clearWhenPhrase: true),
                        );
                      },
                    ),
                  _Field(
                    icon: Icons.schedule_rounded,
                    label: 'due_time'.tr,
                    value: task.dueMinute == null ? 'add_time'.tr : Fmt.minuteOfDay(task.dueMinute!),
                    onTap: () async {
                      final m = await TaskPickers.time(context, initial: task.dueMinute);
                      if (m == null) return;
                      await c.saveTask(
                        task.copyWith(
                          dueMinute: m,
                          dueDate: task.dueDate ?? (task.isRecurring ? null : LocalDate.today()),
                        ),
                      );
                    },
                    trailing: task.dueMinute == null
                        ? null
                        : IconButton(
                            tooltip: 'clear'.tr,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => c.saveTask(task.copyWith(clearDueMinute: true)),
                          ),
                  ),
                  if (!task.isRecurring && !task.isEvent && task.dueDate != null)
                    _Field(
                      icon: Icons.hourglass_bottom_rounded,
                      label: 'deadline'.tr,
                      value: (task.isDeadline ? 'deadline_on' : 'deadline_off').tr,
                      onTap: () => c.saveTask(task.copyWith(isDeadline: !task.isDeadline)),
                      trailing: Switch(
                        value: task.isDeadline,
                        onChanged: (v) => c.saveTask(task.copyWith(isDeadline: v)),
                      ),
                    ),
                  if (task.whenPhrase case final said? when task.dueDate != null || task.dueMinute != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: Gap.sm, bottom: Gap.sm),
                        child: MetaPill(icon: Icons.format_quote_rounded, label: 'date_from'.trWith({'phrase': said})),
                      ),
                    ),
                  _Field(
                    icon: Icons.notifications_none_rounded,
                    label: 'reminder'.tr,
                    value: TaskPickers.taskReminderLabel(task),
                    onTap: () async {
                      final r = await TaskPickers.reminder(task.reminderMinutesBefore);
                      if (r == null) return;
                      final ns = Get.find<NotificationService>();
                      if (r.$1 != null && r.$1! >= 0 && ns.permissionGranted.value != true) {
                        final ok = await Dialogs.confirm(
                          title: 'notif_permission_title'.tr,
                          message: 'notif_permission_body'.tr,
                          confirmLabel: 'continue'.tr,
                        );
                        if (!ok || !await ns.requestPermission()) {
                          Toast.show('notif_denied'.tr);
                          return;
                        }
                      }
                      await c.saveTask(
                        r.$1 == null
                            ? task.copyWith(clearReminder: true, clearRemindAt: true)
                            : task.copyWith(
                                clearRemindAt: true,
                                reminderMinutesBefore: r.$1,
                                dueDate: task.dueDate ?? (task.isRecurring || r.$1! < 0 ? null : LocalDate.today()),
                              ),
                      );
                    },
                  ),
                  _Field(
                    icon: Icons.repeat_rounded,
                    label: 'repeat'.tr,
                    value: task.recurrence == null ? 'repeat_none'.tr : Fmt.recurrence(task.recurrence!),
                    onTap: () async {
                      final r = await TaskPickers.recurrence(task.recurrence, start: task.dueDate ?? LocalDate.today());
                      if (r == null) return;
                      await c.saveTask(
                        r.$1 == null
                            ? task.copyWith(
                                clearRecurrence: true,
                                dueDate: task.recurrence?.nextOnOrAfter(LocalDate.today()),
                              )
                            : task.copyWith(
                                recurrence: r.$1,
                                clearDue: true,
                                isDone: false,
                                clearCompletedAt: true,
                                dueMinute: task.dueMinute,
                              ),
                      );
                    },
                  ),
                  _Field(
                    icon: Icons.flag_outlined,
                    label: 'priority'.tr,
                    value: 'priority_${task.priority.name}'.tr,
                    color: task.priority.index >= 2 ? t.priorityColor(task.priority.index) : null,
                    onTap: () async {
                      final p = await Dialogs.sheet<TaskPriority>(
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final p in TaskPriority.values.reversed)
                              ListTile(
                                leading: Icon(Icons.flag_rounded, color: t.priorityColor(p.index)),
                                title: Text('priority_${p.name}'.tr),
                                trailing: p == task.priority ? const Icon(Icons.check_rounded) : null,
                                onTap: () => Get.back(result: p),
                              ),
                            const SizedBox(height: Gap.md),
                          ],
                        ),
                      );
                      if (p != null) await c.saveTask(task.copyWith(priority: p));
                    },
                  ),
                  _Field(
                    icon: Icons.folder_outlined,
                    label: 'list'.tr,
                    value: folder?.name ?? 'no_folder'.tr,
                    color: folder == null ? null : Color(folder.color),
                    onTap: () async {
                      final f = await FolderPicker.show(current: task.folderId, kind: FolderKind.tasks);
                      if (f == null) return;
                      await c.saveTask(f.isEmpty ? task.copyWith(clearFolder: true) : task.copyWith(folderId: f));
                    },
                  ),
                  _Field(
                    icon: Icons.sell_outlined,
                    label: 'tags'.tr,
                    value: task.tagIds.isEmpty
                        ? 'none'.tr
                        : task.tagIds.map((i) => org.tag(i)?.name).whereType<String>().map(tagLabel).join(' '),
                    onTap: () async {
                      final tags = await TagPicker.show(selected: task.tagIds);
                      if (tags != null) await c.saveTask(task.copyWith(tagIds: tags));
                    },
                  ),
                  if (!task.isRecurring && task.dueDate == null)
                    _Field(
                      icon: Icons.wb_sunny_outlined,
                      label: 'my_day'.tr,
                      value: task.plannedFor == LocalDate.today() ? 'remove_my_day'.tr : 'plan_today'.tr,
                      onTap: () => c.saveTask(
                        task.plannedFor == LocalDate.today()
                            ? task.copyWith(clearPlanned: true)
                            : task.copyWith(plannedFor: LocalDate.today()),
                      ),
                    ),
                  if (task.isRecurring) _RoutineStats(task: task),
                  const SizedBox(height: Gap.lg),
                  TextField(
                    controller: c.notes,
                    maxLines: null,
                    minLines: 3,
                    textDirection: detectDirection(c.notes.text),
                    decoration: InputDecoration(hintText: 'task_notes_hint'.tr),
                  ),
                  if (!task.isSubtask) ...[
                    const SizedBox(height: Gap.lg),
                    SectionHeader('subtasks'.tr, count: c.subtasks.length),
                    DragReorderList<TaskItem>(
                      items: c.subtasks.toList(),
                      idOf: (s) => s.id,
                      itemBuilder: (_, s) => TaskTile(task: s, dense: true),
                      onMenu: TaskActions.sheet,
                      onMove: TaskActions.reorder,
                    ),
                    TextField(
                      controller: c.newSubtask,
                      focusNode: c.subtask.focus,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => c.addSubtask(),
                      decoration: InputDecoration(
                        hintText: 'add_subtask'.tr,
                        errorText: c.subtask.error.value,
                        prefixIcon: const Icon(Icons.add_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'add'.tr,
                          icon: const Icon(Icons.arrow_upward_rounded),
                          onPressed: c.addSubtask,
                        ),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                  ],
                  const SizedBox(height: Gap.lg),
                  AttachmentStrip(owner: AttachmentOwner.task, ownerId: task.id),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => AttachmentStrip.pickAndAttach(AttachmentOwner.task, task.id),
                      icon: const Icon(Icons.attach_file_rounded),
                      label: Text('attach_file'.tr),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.color,
    this.trailing,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.md, horizontal: Gap.sm),
        child: Row(
          children: [
            Icon(icon, size: 21, color: color ?? t.inkSoft),
            const SizedBox(width: Gap.lg),
            SizedBox(
              width: 92,
              child: Text(label, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
            ),
            Expanded(
              child: Text(
                value,
                style: context.text.bodyLarge?.copyWith(
                  color: color == null ? t.ink : AppColors.legible(color!, t.paper),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _RoutineStats extends StatelessWidget {
  const _RoutineStats({required this.task});
  final TaskItem task;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final store = Get.find<TaskStore>();
    final today = store.today.value;
    final keys = store.completionKeys;
    final streak = TaskPlanner.streak(task, keys, today);
    final rate = (TaskPlanner.completionRate(task, keys, today) * 100).round();
    final days = [for (var i = 29; i >= 0; i--) today.addDays(-i)];
    return Container(
      margin: const EdgeInsets.only(top: Gap.md),
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.lg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded, color: t.warning),
              const SizedBox(width: Gap.sm),
              Text('streak_days'.tr.replaceAll('@count', '$streak'), style: context.text.titleMedium),
              const Spacer(),
              Text('completion_rate'.tr.replaceAll('@percent', '$rate'), style: context.text.labelMedium),
            ],
          ),
          const SizedBox(height: Gap.md),
          Text('history_30'.tr, style: context.text.labelSmall),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final d in days)
                Tooltip(
                  message: Fmt.relativeDate(d),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: !task.recurrence!.occursOn(d)
                          ? Colors.transparent
                          : (store.isOccurrenceDone(task.id, d) ? t.accent : t.line),
                      border: d == today ? Border.all(color: t.ink, width: 1.5) : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
