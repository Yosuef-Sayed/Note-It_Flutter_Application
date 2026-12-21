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
import '../shared/stores.dart';
import '../shell/home_shell.dart';
import '../tasks/tasks_view.dart' show QuickAddTask;
import '../tasks/widgets/task_tile.dart';

class CalendarController extends GetxController {
  final month = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final selected = LocalDate.today().obs;

  void shift(int months) => month.value = DateTime(month.value.year, month.value.month + months);
  void goToday() {
    final now = DateTime.now();
    month.value = DateTime(now.year, now.month);
    selected.value = LocalDate.today();
  }
}

class CalendarView extends StatelessWidget {
  const CalendarView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(CalendarController());
    final store = Get.find<TaskStore>();
    final t = context.tokens;
    return DotGrid(
      child: SafeArea(
        bottom: false,
        child: Obx(() {
          final keys = store.completionKeys;
          final tasks = store.tasks;
          final agenda = TaskPlanner.agendaFor(tasks, keys, c.selected.value);
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(child: HighlightTitle(Fmt.monthYear(c.month.value), style: context.text.headlineLarge)),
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
                      TextButton(onPressed: c.goToday, child: Text('today'.tr)),
                      const HubButton(),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
                sliver: SliverToBoxAdapter(
                  child: _MonthGrid(
                    month: c.month.value,
                    selected: c.selected.value,
                    load: (d) => TaskPlanner.agendaFor(tasks, keys, d).length,
                    onSelect: (d) => c.selected.value = d,
                    onSwipe: c.shift,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.md, 0),
                sliver: SliverToBoxAdapter(
                  child: SectionHeader(
                    Fmt.headerDate(c.selected.value.toDateTime()),
                    count: agenda.length,
                    trailing: IconButton(
                      tooltip: 'new_task'.tr,
                      icon: Icon(Icons.add_circle_outline_rounded, color: t.accent),
                      onPressed: () => QuickAddTask.show(date: c.selected.value),
                    ),
                  ),
                ),
              ),
              if (agenda.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyState(
                    compact: true,
                    illustration: Illustration.calendar,
                    title: 'calendar_empty_day'.tr,
                    body: '',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.md),
                  sliver: SliverList.builder(
                    itemCount: agenda.length,
                    itemBuilder: (_, i) => switch (agenda[i]) {
                      final RoutineOccurrence r => TaskTile(task: r.task, occurrence: r.date, occurrenceDone: r.done),
                      final TaskItem task => TaskTile(task: task),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                ),
              SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context))),
            ],
          );
        }),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.load,
    required this.onSelect,
    required this.onSwipe,
  });
  final DateTime month;
  final LocalDate selected;
  final int Function(LocalDate) load;
  final ValueChanged<LocalDate> onSelect;
  final ValueChanged<int> onSwipe;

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
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 0.9),
              itemBuilder: (_, i) {
                final dayNum = i - lead + 1;
                if (dayNum < 1 || dayNum > days) return const SizedBox.shrink();
                final d = LocalDate(month.year, month.month, dayNum);
                final isSel = d == selected;
                final isToday = d == today;
                final n = load(d);
                return Semantics(
                  selected: isSel,
                  button: true,
                  label: '${Fmt.fullDate(d.toDateTime())}, $n',
                  child: InkResponse(
                    onTap: () => onSelect(d),
                    radius: 22,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: Motion.fast,
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSel ? t.ink : (isToday ? t.accentSoft : Colors.transparent),
                          ),
                          child: Text(
                            Fmt.number(dayNum),
                            style: context.text.labelLarge?.copyWith(
                              color: isSel ? t.paper : (isToday ? t.accent : t.ink),
                              fontWeight: isToday || isSel ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var k = 0; k < n.clamp(0, 3); k++)
                              Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
