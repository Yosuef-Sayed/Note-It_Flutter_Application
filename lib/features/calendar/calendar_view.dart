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
import '../../core/widgets/pickers.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/task_planner.dart';
import '../shared/stores.dart';
import '../shell/home_shell.dart';
import '../tasks/tasks_view.dart' show QuickAddTask;
import '../tasks/widgets/task_tile.dart';

enum CalMode { month, week, day, agenda }

class CalendarController extends GetxController {
  final mode = CalMode.month.obs;
  final selected = LocalDate.today().obs;
  final query = ''.obs;
  final searching = false.obs;

  /// Empty = every priority.
  final priorities = <TaskPriority>{}.obs;
  final showDone = true.obs;
  final showRoutines = true.obs;

  bool get filtered => priorities.isNotEmpty || !showDone.value || !showRoutines.value;

  void shift(int n) {
    final d = selected.value;
    selected.value = switch (mode.value) {
      CalMode.month => d.addMonths(n),
      CalMode.week || CalMode.agenda => d.addDays(7 * n),
      CalMode.day => d.addDays(n),
    };
  }

  void goToday() => selected.value = LocalDate.today();

  static TaskItem taskOf(Object o) => o is RoutineOccurrence ? o.task : o as TaskItem;
  static bool doneOf(Object o) => o is RoutineOccurrence ? o.done : (o as TaskItem).isDone;

  bool passes(Object o) {
    final t = taskOf(o);
    if (!showRoutines.value && (o is RoutineOccurrence || t.isRecurring)) return false;
    if (!showDone.value && doneOf(o)) return false;
    if (priorities.isNotEmpty && !priorities.contains(t.priority)) return false;
    final q = query.value.trim().toLowerCase();
    if (q.isNotEmpty && !t.title.toLowerCase().contains(q) && !t.notes.toLowerCase().contains(q)) return false;
    return true;
  }

  List<Object> itemsOn(List<TaskItem> tasks, Set<String> keys, LocalDate d) {
    final items = TaskPlanner.agendaFor(tasks, keys, d).where(passes).toList();
    // Undone first, then timed (by time), then by priority.
    items.sort((a, b) {
      final da = doneOf(a) ? 1 : 0, db = doneOf(b) ? 1 : 0;
      if (da != db) return da - db;
      final ma = taskOf(a).dueMinute ?? 99999, mb = taskOf(b).dueMinute ?? 99999;
      if (ma != mb) return ma - mb;
      return taskOf(b).priority.index - taskOf(a).priority.index;
    });
    return items;
  }

  /// Moves a dated task to another day (and optionally time). Routines keep
  /// their repeat rule, so they can't be dragged.
  Future<void> reschedule(TaskItem t, LocalDate day, {int? minute, bool setTime = false}) async {
    if (t.isRecurring) {
      Toast.show('calendar_routine_fixed'.tr);
      return;
    }
    final repo = sl<TaskRepository>();
    final before = t;
    await repo.save(
      setTime ? t.copyWith(dueDate: day, dueMinute: minute, clearDueMinute: minute == null) : t.copyWith(dueDate: day),
    );
    Haptics.success();
    Toast.show(
      'calendar_moved'.trWith({'date': Fmt.relativeDate(day)}),
      actionLabel: 'undo'.tr,
      onAction: () => repo.save(before),
    );
  }
}

class CalendarView extends StatelessWidget {
  const CalendarView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(CalendarController());
    final store = Get.find<TaskStore>();
    return DotGrid(
      child: SafeArea(
        bottom: false,
        child: Obx(() {
          // Touch reactive state so every change rebuilds the view.
          final keys = store.completionKeys.toSet();
          final tasks = store.tasks.toList();
          c.priorities.length;
          c.showDone.value;
          c.showRoutines.value;
          c.query.value;
          c.selected.value;
          final mode = c.mode.value;
          return Column(
            children: [
              _Header(c: c),
              if (c.searching.value) _SearchBar(c: c),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
                child: InkSegmented<CalMode>(
                  value: mode,
                  height: 40,
                  options: [
                    Option(CalMode.month, 'cal_month'.tr),
                    Option(CalMode.week, 'cal_week'.tr),
                    Option(CalMode.day, 'cal_day'.tr),
                    Option(CalMode.agenda, 'cal_agenda'.tr),
                  ],
                  onChanged: (m) {
                    Haptics.tick();
                    c.mode.value = m;
                  },
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.medium,
                  switchInCurve: Motion.stroke,
                  child: KeyedSubtree(
                    key: ValueKey(mode),
                    child: switch (mode) {
                      CalMode.month => _MonthMode(c: c, tasks: tasks, keys: keys),
                      CalMode.week => _WeekMode(c: c, tasks: tasks, keys: keys),
                      CalMode.day => _DayMode(c: c, tasks: tasks, keys: keys),
                      CalMode.agenda => _AgendaMode(c: c, tasks: tasks, keys: keys),
                    },
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

// ------------------------------------------------------------------- header

class _Header extends StatelessWidget {
  const _Header({required this.c});
  final CalendarController c;

  String _title() {
    final d = c.selected.value;
    return switch (c.mode.value) {
      CalMode.day => Fmt.dayMonth(d.toDateTime()),
      _ => Fmt.monthYear(d.toDateTime()),
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.sm, 0),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'cal_jump'.tr,
              child: InkWell(
                borderRadius: BorderRadius.circular(Radii.md),
                onTap: () async {
                  final d = await JumpToDate.show(c.selected.value);
                  if (d != null) c.selected.value = d;
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xs, vertical: Gap.xs),
                  child: Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: HighlightTitle(_title(), style: context.text.headlineLarge),
                        ),
                      ),
                      Icon(Icons.expand_more_rounded, color: t.inkSoft),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'back'.tr,
            onPressed: () => c.shift(-1),
            icon: Icon(context.isRtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'next'.tr,
            onPressed: () => c.shift(1),
            icon: Icon(context.isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'more'.tr,
            icon: Badge(isLabelVisible: c.filtered, smallSize: 8, child: const Icon(Icons.more_vert_rounded)),
            onSelected: (v) async {
              switch (v) {
                case 'today':
                  c.goToday();
                case 'search':
                  c.searching.toggle();
                  if (!c.searching.value) c.query.value = '';
                case 'filter':
                  await _FilterSheet.show(c);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'today',
                child: ListTile(leading: const Icon(Icons.today_rounded), title: Text('today'.tr)),
              ),
              PopupMenuItem(
                value: 'search',
                child: ListTile(leading: const Icon(Icons.search_rounded), title: Text('cal_search'.tr)),
              ),
              PopupMenuItem(
                value: 'filter',
                child: ListTile(leading: const Icon(Icons.filter_list_rounded), title: Text('filter'.tr)),
              ),
            ],
          ),
          const HubButton(),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.c});
  final CalendarController c;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
    child: TextField(
      autofocus: true,
      onChanged: (v) {
        c.query.value = v;
        if (v.trim().isNotEmpty && c.mode.value != CalMode.agenda) c.mode.value = CalMode.agenda;
      },
      decoration: InputDecoration(
        hintText: 'cal_search_hint'.tr,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: IconButton(
          tooltip: 'close'.tr,
          icon: const Icon(Icons.close_rounded),
          onPressed: () {
            c.query.value = '';
            c.searching.value = false;
          },
        ),
      ),
    ),
  );
}

// -------------------------------------------------------------- draggables

/// A task that can be long-pressed and dropped on another day / hour.
class _DraggableTask extends StatelessWidget {
  const _DraggableTask({required this.item, this.dense = false});
  final Object item;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final task = CalendarController.taskOf(item);
    final tile = switch (item) {
      final RoutineOccurrence r => TaskTile(task: r.task, occurrence: r.date, occurrenceDone: r.done, dense: dense),
      _ => TaskTile(task: task, dense: dense),
    };
    if (task.isRecurring || task.isDone) return tile;
    return LongPressDraggable<TaskItem>(
      data: task,
      hapticFeedbackOnStart: true,
      delay: const Duration(milliseconds: 350),
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 260),
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: t.accent, width: 1.5),
            boxShadow: t.softShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.drag_indicator_rounded, size: 18, color: t.accent),
              const SizedBox(width: Gap.sm),
              Flexible(
                child: AutoDirText(task.title, maxLines: 1, style: context.text.titleSmall),
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: tile),
      child: tile,
    );
  }
}

/// "3 items · 1 done · 2 routines" with proper plurals (routines omitted
/// when there are none).
String daySummary(int total, int done, int routines) => [
  'cal_items'.trCount(total),
  'cal_done_n'.trCount(done),
  if (routines > 0) 'cal_routines_n'.trCount(routines),
].join(' · ');

Color _dotColor(NoteItTokens t, Object o) {
  if (CalendarController.doneOf(o)) return t.success;
  final p = CalendarController.taskOf(o).priority.index;
  return p == 0 ? t.accent : t.priorityColor(p);
}

// --------------------------------------------------------------- month mode

class _MonthMode extends StatelessWidget {
  const _MonthMode({required this.c, required this.tasks, required this.keys});
  final CalendarController c;
  final List<TaskItem> tasks;
  final Set<String> keys;

  @override
  Widget build(BuildContext context) {
    final sel = c.selected.value;
    final agenda = c.itemsOn(tasks, keys, sel);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
          sliver: SliverToBoxAdapter(
            child: _MonthGrid(
              month: DateTime(sel.year, sel.month),
              selected: sel,
              items: (d) => c.itemsOn(tasks, keys, d),
              onSelect: (d) => c.selected.value = d,
              onSwipe: c.shift,
              onDrop: (task, d) => c.reschedule(task, d),
              onOpenDay: (d) {
                c.selected.value = d;
                c.mode.value = CalMode.day;
              },
            ),
          ),
        ),
        _DaySection(day: sel, items: agenda),
        SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context))),
      ],
    );
  }
}

/// Selected-day header + its items, as slivers.
class _DaySection extends StatelessWidget {
  const _DaySection({required this.day, required this.items});
  final LocalDate day;
  final List<Object> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final done = items.where(CalendarController.doneOf).length;
    final routines = items.whereType<RoutineOccurrence>().length;
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.md, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Fmt.headerDate(day.toDateTime()), style: context.text.titleMedium),
                      Text(
                        items.isEmpty
                            ? 'calendar_empty_day'.tr
                            : daySummary(items.length, done, routines),
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'new_task'.tr,
                  icon: Icon(Icons.add_circle_outline_rounded, color: t.accent),
                  onPressed: () => QuickAddTask.show(date: day),
                ),
              ],
            ),
          ),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, 0),
              child: Text('cal_drag_hint'.tr, style: context.text.bodySmall?.copyWith(color: t.inkFaint)),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (_, i) => _DraggableTask(item: items[i]),
            ),
          ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.items,
    required this.onSelect,
    required this.onSwipe,
    required this.onDrop,
    required this.onOpenDay,
  });
  final DateTime month;
  final LocalDate selected;
  final List<Object> Function(LocalDate) items;
  final ValueChanged<LocalDate> onSelect;
  final ValueChanged<int> onSwipe;
  final void Function(TaskItem, LocalDate) onDrop;
  final ValueChanged<LocalDate> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weekStart = Get.find<SettingsService>().weekStart.value;
    final first = LocalDate(month.year, month.month, 1);
    final lead = (first.weekday - weekStart) % 7;
    final days = LocalDate.daysInMonth(month.year, month.month);
    final cells = ((lead + days) / 7).ceil() * 7;
    final today = LocalDate.today();
    final order = [for (var i = 0; i < 7; i++) (weekStart - 1 + i) % 7 + 1];

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() < 200) return;
        final forward = context.isRtl ? v > 0 : v < 0;
        onSwipe(forward ? 1 : -1);
      },
      child: Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          color: t.raised,
          borderRadius: BorderRadius.circular(Radii.xl),
          border: Border.all(color: t.line),
        ),
        child: Column(
          children: [
            Row(
              children: [
                for (final wd in order)
                  Expanded(
                    child: Center(child: Text(Fmt.weekdayShort(wd), style: context.text.labelSmall)),
                  ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            GridView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 0.86),
              itemBuilder: (_, i) {
                final dayNum = i - lead + 1;
                if (dayNum < 1 || dayNum > days) return const SizedBox.shrink();
                final d = LocalDate(month.year, month.month, dayNum);
                return _DayCell(
                  day: d,
                  items: items(d),
                  selected: d == selected,
                  today: d == today,
                  onTap: () => onSelect(d),
                  onLongPress: () => onOpenDay(d),
                  onDrop: (task) => onDrop(task, d),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.items,
    required this.selected,
    required this.today,
    required this.onTap,
    required this.onLongPress,
    required this.onDrop,
  });
  final LocalDate day;
  final List<Object> items;
  final bool selected;
  final bool today;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<TaskItem> onDrop;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = items.length;
    final done = items.where(CalendarController.doneOf).length;
    final allDone = n > 0 && done == n;
    return DragTarget<TaskItem>(
      onWillAcceptWithDetails: (d) => d.data.dueDate != day,
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, cand, _) {
        final hovering = cand.isNotEmpty;
        return Semantics(
          selected: selected,
          button: true,
          label: '${Fmt.fullDate(day.toDateTime())}, ${'cal_items'.trCount(n)}',
          child: InkResponse(
            onTap: onTap,
            onLongPress: onLongPress,
            radius: 24,
            child: AnimatedContainer(
              duration: Motion.fast,
              margin: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: hovering ? t.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.md),
                border: hovering ? Border.all(color: t.accent, width: 1.5) : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: Motion.fast,
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? t.ink : (today ? t.accentSoft : Colors.transparent),
                      border: allDone && !selected ? Border.all(color: t.success, width: 2) : null,
                    ),
                    child: Text(
                      Fmt.number(day.day),
                      style: context.text.labelLarge?.copyWith(
                        color: selected ? t.paper : (today ? t.accent : t.ink),
                        fontWeight: today || selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    height: 6,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final o in items.take(3))
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(color: _dotColor(t, o), shape: BoxShape.circle),
                          ),
                        if (n > 3)
                          Text(
                            '+',
                            style: context.text.labelSmall?.copyWith(fontSize: 8, height: 0.8, color: t.inkSoft),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- week mode

class _WeekMode extends StatelessWidget {
  const _WeekMode({required this.c, required this.tasks, required this.keys});
  final CalendarController c;
  final List<TaskItem> tasks;
  final Set<String> keys;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weekStart = Get.find<SettingsService>().weekStart.value;
    final sel = c.selected.value;
    final start = sel.addDays(-((sel.weekday - weekStart) % 7));
    final days = [for (var i = 0; i < 7; i++) start.addDays(i)];
    final today = LocalDate.today();
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
          sliver: SliverToBoxAdapter(
            child: GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() < 200) return;
                c.shift((context.isRtl ? v > 0 : v < 0) ? 1 : -1);
              },
              child: Row(
                children: [
                  for (final d in days)
                    Expanded(
                      child: DragTarget<TaskItem>(
                        onWillAcceptWithDetails: (x) => x.data.dueDate != d,
                        onAcceptWithDetails: (x) => c.reschedule(x.data, d),
                        builder: (context, cand, _) {
                          final its = c.itemsOn(tasks, keys, d);
                          final isSel = d == sel;
                          return GestureDetector(
                            onTap: () => c.selected.value = d,
                            child: AnimatedContainer(
                              duration: Motion.fast,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                              decoration: BoxDecoration(
                                color: cand.isNotEmpty ? t.accentSoft : (isSel ? t.ink : t.raised),
                                borderRadius: BorderRadius.circular(Radii.md),
                                border: Border.all(color: d == today ? t.accent : t.line),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    Fmt.weekdayNarrow(d.weekday),
                                    style: context.text.labelSmall?.copyWith(color: isSel ? t.paper : t.inkSoft),
                                  ),
                                  Text(
                                    Fmt.number(d.day),
                                    style: context.text.titleMedium?.copyWith(
                                      color: isSel ? t.paper : t.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Container(
                                    width: 18,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: its.isEmpty
                                          ? Colors.transparent
                                          : (its.every(CalendarController.doneOf) ? t.success : t.accent),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        for (final d in days) ...[
          SliverToBoxAdapter(
            child: DragTarget<TaskItem>(
              onWillAcceptWithDetails: (x) => x.data.dueDate != d,
              onAcceptWithDetails: (x) => c.reschedule(x.data, d),
              builder: (context, cand, _) => Container(
                margin: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xs),
                padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
                decoration: BoxDecoration(
                  color: cand.isNotEmpty ? t.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        Fmt.headerDate(d.toDateTime()),
                        style: context.text.labelLarge?.copyWith(
                          color: d == today ? t.accent : t.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'new_task'.tr,
                      icon: Icon(Icons.add_rounded, size: 20, color: t.inkSoft),
                      onPressed: () => QuickAddTask.show(date: d),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _WeekDayItems(items: c.itemsOn(tasks, keys, d)),
        ],
        SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context))),
      ],
    );
  }
}

class _WeekDayItems extends StatelessWidget {
  const _WeekDayItems({required this.items});
  final List<Object> items;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (items.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(Gap.xl + Gap.md, 0, Gap.xl, Gap.xs),
          child: Text('cal_nothing'.tr, style: context.text.bodySmall?.copyWith(color: t.inkFaint)),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => _DraggableTask(item: items[i], dense: true),
      ),
    );
  }
}

// ----------------------------------------------------------------- day mode

class _DayMode extends StatefulWidget {
  const _DayMode({required this.c, required this.tasks, required this.keys});
  final CalendarController c;
  final List<TaskItem> tasks;
  final Set<String> keys;
  @override
  State<_DayMode> createState() => _DayModeState();
}

class _DayModeState extends State<_DayMode> {
  static const _hourH = 64.0;
  late final _scroll = ScrollController(
    initialScrollOffset:
        (widget.c.selected.value == LocalDate.today() ? (DateTime.now().hour - 1).clamp(0, 23) : 7) * _hourH,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = widget.c;
    final day = c.selected.value;
    final items = c.itemsOn(widget.tasks, widget.keys, day);
    final allDay = items.where((o) => CalendarController.taskOf(o).dueMinute == null).toList();
    final timed = <int, List<Object>>{};
    for (final o in items) {
      final m = CalendarController.taskOf(o).dueMinute;
      if (m != null) timed.putIfAbsent(m ~/ 60, () => []).add(o);
    }
    final isToday = day == LocalDate.today();
    final now = DateTime.now();
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() < 300) return;
        c.shift((context.isRtl ? v > 0 : v < 0) ? 1 : -1);
      },
      child: Column(
        children: [
          // All-day lane (dropping here removes the time).
          DragTarget<TaskItem>(
            onAcceptWithDetails: (x) => c.reschedule(x.data, day, setTime: true),
            builder: (context, cand, _) => AnimatedContainer(
              duration: Motion.fast,
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
              padding: const EdgeInsets.all(Gap.sm),
              decoration: BoxDecoration(
                color: cand.isNotEmpty ? t.accentSoft : t.raised,
                borderRadius: BorderRadius.circular(Radii.md),
                border: Border.all(color: t.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('cal_all_day'.tr, style: context.text.labelMedium),
                      const Spacer(),
                      Text(
                        daySummary(
                          items.length,
                          items.where(CalendarController.doneOf).length,
                          items.whereType<RoutineOccurrence>().length,
                        ),
                        style: context.text.labelSmall,
                      ),
                    ],
                  ),
                  if (allDay.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.xs),
                      child: Text('cal_nothing'.tr, style: context.text.bodySmall?.copyWith(color: t.inkFaint)),
                    ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [for (final o in allDay) _DraggableTask(item: o, dense: true)],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.only(bottom: HomeShell.bottomInset(context)),
              itemCount: 24,
              itemBuilder: (_, h) {
                final its = timed[h] ?? const [];
                final current = isToday && now.hour == h;
                return DragTarget<TaskItem>(
                  onAcceptWithDetails: (x) => c.reschedule(x.data, day, minute: h * 60, setTime: true),
                  builder: (context, cand, _) => InkWell(
                    onTap: () => QuickAddTask.show(date: day, minute: h * 60),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: _hourH),
                      decoration: BoxDecoration(
                        color: cand.isNotEmpty ? t.accentSoft : null,
                        border: Border(top: BorderSide(color: t.line.withValues(alpha: 0.6))),
                      ),
                      child: Stack(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 72,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(start: Gap.lg, top: 4),
                                  child: Text(
                                    Fmt.minuteOfDay(h * 60),
                                    style: context.text.labelSmall?.copyWith(
                                      color: current ? t.danger : t.inkFaint,
                                      fontWeight: current ? FontWeight.w700 : null,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(end: Gap.md),
                                  child: Column(
                                    children: [for (final o in its) _DraggableTask(item: o, dense: true)],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (current)
                            PositionedDirectional(
                              start: 68,
                              end: 0,
                              top: _hourH * now.minute / 60,
                              child: IgnorePointer(
                                child: Row(
                                  children: [
                                    CircleAvatar(radius: 4, backgroundColor: t.danger),
                                    Expanded(child: Container(height: 1.5, color: t.danger)),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- agenda mode

class _AgendaMode extends StatelessWidget {
  const _AgendaMode({required this.c, required this.tasks, required this.keys});
  final CalendarController c;
  final List<TaskItem> tasks;
  final Set<String> keys;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final today = LocalDate.today();
    final searching = c.query.value.trim().isNotEmpty;
    final from = c.selected.value.isBefore(today) ? c.selected.value : today;

    // Overdue (dated, undone, before today) — always first.
    final overdue = searching
        ? <TaskItem>[]
        : (tasks
              .where(
                (x) =>
                    !x.isTrashed &&
                    !x.isSubtask &&
                    !x.isRecurring &&
                    !x.isDone &&
                    x.dueDate != null &&
                    x.dueDate!.isBefore(today) &&
                    c.passes(x),
              )
              .toList()
            ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!)));

    final sections = <(LocalDate, List<Object>)>[];
    if (searching) {
      // Search dated tasks on any date; routines are listed once below
      // instead of on every day they repeat.
      final dated =
          tasks.where((x) => !x.isTrashed && !x.isSubtask && !x.isRecurring && x.dueDate != null && c.passes(x)).toList()
            ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
      final byDay = <LocalDate, List<Object>>{};
      for (final x in dated) {
        byDay.putIfAbsent(x.dueDate!, () => []).add(x);
      }
      sections.addAll(byDay.entries.map((e) => (e.key, e.value)));
    } else {
      for (var i = 0; i < 45; i++) {
        final d = from.addDays(i);
        final its = c.itemsOn(tasks, keys, d);
        if (its.isNotEmpty) sections.add((d, its));
      }
    }
    final routines = searching
        ? tasks.where((x) => !x.isTrashed && x.isRecurring && c.passes(x)).toList()
        : <TaskItem>[];

    if (overdue.isEmpty && sections.isEmpty && routines.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: Gap.xxl),
          EmptyState(
            compact: true,
            illustration: Illustration.calendar,
            title: searching ? 'search_empty'.tr : 'cal_agenda_empty'.tr,
            body: '',
          ),
        ],
      );
    }
    return CustomScrollView(
      slivers: [
        if (overdue.isNotEmpty) ...[
          _agendaHeader(context, 'overdue'.tr, color: t.danger, count: overdue.length),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
            sliver: SliverList.builder(
              itemCount: overdue.length,
              itemBuilder: (_, i) => _DraggableTask(item: overdue[i], dense: true),
            ),
          ),
        ],
        for (final (d, its) in sections) ...[
          _agendaHeader(
            context,
            '${Fmt.relativeDate(d)} · ${Fmt.dayMonth(d.toDateTime())}',
            color: d == today ? t.accent : null,
            count: its.length,
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
            sliver: SliverList.builder(
              itemCount: its.length,
              itemBuilder: (_, i) => _DraggableTask(item: its[i], dense: true),
            ),
          ),
        ],
        if (routines.isNotEmpty) ...[
          _agendaHeader(context, 'routines'.tr, count: routines.length),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
            sliver: SliverList.builder(
              itemCount: routines.length,
              itemBuilder: (_, i) => TaskTile(task: routines[i], dense: true),
            ),
          ),
        ],
        SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context))),
      ],
    );
  }

  Widget _agendaHeader(BuildContext context, String title, {Color? color, required int count}) {
    final t = context.tokens;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.xs),
      sliver: SliverToBoxAdapter(
        child: Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(color: color ?? t.inkFaint, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: Text(
                title,
                style: context.text.labelLarge?.copyWith(color: color ?? t.ink, fontWeight: FontWeight.w700),
              ),
            ),
            Text('$count', style: context.text.labelMedium),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- filters

abstract final class _FilterSheet {
  static Future<void> show(CalendarController c) => Dialogs.sheet(
    Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
        child: Obx(
          () => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('filter'.tr, style: context.text.titleLarge),
              const SizedBox(height: Gap.md),
              Text('priority'.tr, style: context.text.labelMedium),
              const SizedBox(height: Gap.sm),
              Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  for (final p in TaskPriority.values.reversed)
                    FilterChip(
                      label: Text('priority_${p.name}'.tr),
                      selected: c.priorities.contains(p),
                      onSelected: (v) => v ? c.priorities.add(p) : c.priorities.remove(p),
                    ),
                ],
              ),
              const SizedBox(height: Gap.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('cal_show_done'.tr),
                value: c.showDone.value,
                onChanged: (v) => c.showDone.value = v,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('cal_show_routines'.tr),
                value: c.showRoutines.value,
                onChanged: (v) => c.showRoutines.value = v,
              ),
              if (c.filtered)
                TextButton(
                  onPressed: () {
                    c.priorities.clear();
                    c.showDone.value = true;
                    c.showRoutines.value = true;
                  },
                  child: Text('clear_filters'.tr),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------ jump to date

/// Day → month → year picker so any date is two taps away.
class JumpToDate extends StatefulWidget {
  const JumpToDate({super.key, required this.initial});
  final LocalDate initial;

  static Future<LocalDate?> show(LocalDate initial) => Dialogs.sheet<LocalDate>(JumpToDate(initial: initial));

  @override
  State<JumpToDate> createState() => _JumpToDateState();
}

enum _JumpLevel { day, month, year }

class _JumpToDateState extends State<JumpToDate> {
  late int _year = widget.initial.year;
  late int _month = widget.initial.month;
  _JumpLevel _level = _JumpLevel.day;

  void _pick(LocalDate d) {
    Haptics.tick();
    Get.back(result: d);
  }

  void _step(int n) {
    switch (_level) {
      case _JumpLevel.day:
        final d = DateTime(_year, _month + n);
        _year = d.year;
        _month = d.month;
      case _JumpLevel.month:
        _year += n;
      case _JumpLevel.year:
        _year += 16 * n;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final today = LocalDate.today();
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('cal_jump'.tr, style: context.text.titleLarge),
          const SizedBox(height: Gap.md),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final (label, d) in [
                ('today'.tr, today),
                ('tomorrow'.tr, today.addDays(1)),
                ('next_week'.tr, today.addDays(7)),
                ('next_month'.tr, today.addMonths(1)),
              ])
                ActionChip(label: Text(label), onPressed: () => _pick(d)),
            ],
          ),
          const SizedBox(height: Gap.lg),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => setState(
                  () => _level = switch (_level) {
                    _JumpLevel.day => _JumpLevel.month,
                    _JumpLevel.month => _JumpLevel.year,
                    _JumpLevel.year => _JumpLevel.day,
                  },
                ),
                icon: const Icon(Icons.unfold_more_rounded),
                label: Text(switch (_level) {
                  _JumpLevel.day => Fmt.monthYear(DateTime(_year, _month)),
                  _JumpLevel.month => '$_year',
                  _JumpLevel.year => '${_year - 7} – ${_year + 8}',
                }, style: context.text.titleMedium),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'back'.tr,
                icon: Icon(context.isRtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded),
                onPressed: () => setState(() => _step(-1)),
              ),
              IconButton(
                tooltip: 'next'.tr,
                icon: Icon(context.isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded),
                onPressed: () => setState(() => _step(1)),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          AnimatedSwitcher(
            duration: Motion.fast,
            child: SizedBox(
              key: ValueKey('$_level$_year$_month'),
              height: 300,
              child: switch (_level) {
                _JumpLevel.day => _days(context, t, today),
                _JumpLevel.month => _grid(
                  context,
                  t,
                  count: 12,
                  cols: 3,
                  label: (i) => Fmt.monthShort(DateTime(_year, i + 1)),
                  selected: (i) => i + 1 == _month,
                  current: (i) => _year == today.year && i + 1 == today.month,
                  onTap: (i) => setState(() {
                    _month = i + 1;
                    _level = _JumpLevel.day;
                  }),
                ),
                _JumpLevel.year => _grid(
                  context,
                  t,
                  count: 16,
                  cols: 4,
                  label: (i) => '${_year - 7 + i}',
                  selected: (i) => i == 7,
                  current: (i) => _year - 7 + i == today.year,
                  onTap: (i) => setState(() {
                    _year = _year - 7 + i;
                    _level = _JumpLevel.month;
                  }),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(
    BuildContext context,
    NoteItTokens t, {
    required int count,
    required int cols,
    required String Function(int) label,
    required bool Function(int) selected,
    required bool Function(int) current,
    required ValueChanged<int> onTap,
  }) => GridView.count(
    padding: EdgeInsets.zero,
    crossAxisCount: cols,
    childAspectRatio: 1.9,
    mainAxisSpacing: Gap.sm,
    crossAxisSpacing: Gap.sm,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (var i = 0; i < count; i++)
        Material(
          color: selected(i) ? t.ink : t.sunken,
          borderRadius: BorderRadius.circular(Radii.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.md),
            onTap: () => onTap(i),
            child: Center(
              child: Text(
                label(i),
                style: context.text.titleSmall?.copyWith(
                  color: selected(i) ? t.paper : (current(i) ? t.accent : t.ink),
                  fontWeight: current(i) ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _days(BuildContext context, NoteItTokens t, LocalDate today) {
    final weekStart = Get.find<SettingsService>().weekStart.value;
    final first = LocalDate(_year, _month, 1);
    final lead = (first.weekday - weekStart) % 7;
    final days = LocalDate.daysInMonth(_year, _month);
    final order = [for (var i = 0; i < 7; i++) (weekStart - 1 + i) % 7 + 1];
    return Column(
      children: [
        Row(
          children: [
            for (final wd in order)
              Expanded(
                child: Center(child: Text(Fmt.weekdayNarrow(wd), style: context.text.labelSmall)),
              ),
          ],
        ),
        const SizedBox(height: Gap.xs),
        Expanded(
          child: GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 7,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.15,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var n = 1; n <= days; n++)
                Builder(
                  builder: (context) {
                    final d = LocalDate(_year, _month, n);
                    final sel = d == widget.initial;
                    final isToday = d == today;
                    return InkResponse(
                      onTap: () => _pick(d),
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: sel ? t.ink : (isToday ? t.accentSoft : null),
                          ),
                          child: Text(
                            Fmt.number(n),
                            style: context.text.labelLarge?.copyWith(
                              color: sel ? t.paper : (isToday ? t.accent : t.ink),
                              fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
