import 'dart:async';
import '../onboarding/product_tour.dart';
import 'dart:math' as math;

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
import '../../domain/services/task_planner.dart';
import '../../routes/app_routes.dart';
import '../notes/widgets/note_card.dart';
import '../shared/stores.dart';
import '../shell/home_shell.dart';
import '../tasks/widgets/task_tile.dart';

class TodayController extends GetxController {
  final _notes = sl<NoteRepository>();
  final _tasks = sl<TaskRepository>();
  final _captures = sl<CaptureRepository>();

  final recentNotes = <Note>[].obs;
  final recentCaptures = <VoiceCapture>[].obs;
  final quickAsNote = false.obs;
  final quickText = TextEditingController();
  StreamSubscription<List<Note>>? _n;
  StreamSubscription<List<VoiceCapture>>? _c;

  @override
  void onInit() {
    super.onInit();
    _n = _notes.watchNotes(const NoteQuery()).listen((v) => recentNotes.assignAll(v.take(8)));
    _c = _captures.watchRecent(limit: 3).listen(recentCaptures.assignAll);
  }

  Future<void> submitQuick() async {
    final raw = quickText.text.trim();
    if (raw.isEmpty) return;
    quickText.clear();
    if (quickAsNote.value) {
      final lines = raw.split('\n');
      await _notes.create(title: lines.first, plainText: lines.skip(1).join('\n'), body: '');
      Toast.show('saved'.tr, icon: Icons.sticky_note_2_outlined);
      return;
    }
    final store = Get.find<TaskStore>();
    final when = DateResolver.resolve(raw, store.today.value);
    final title = DateResolver.stripFrom(raw, when);
    await _tasks.create(
      title: title.isEmpty ? raw : title,
      dueDate: when.date,
      dueMinute: when.minute,
      plannedFor: when.date == null ? store.today.value : null,
      reminderMinutesBefore: when.minute != null ? Get.find<SettingsService>().defaultReminder.value : null,
    );
    Toast.show(
      when.date != null ? '${'saved'.tr} · ${Fmt.relativeDate(when.date!)}' : 'saved'.tr,
      icon: Icons.check_rounded,
    );
  }

  String greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'good_morning'.tr;
    if (h < 18) return 'good_afternoon'.tr;
    return 'good_evening'.tr;
  }

  @override
  void onClose() {
    _n?.cancel();
    _c?.cancel();
    quickText.dispose();
    super.onClose();
  }
}

class TodayView extends StatelessWidget {
  const TodayView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(TodayController());
    final store = Get.find<TaskStore>();
    final t = context.tokens;
    return DotGrid(
      child: SafeArea(
        bottom: false,
        child: Obx(() {
          final b = store.buckets;
          final empty = b.overdue.isEmpty && b.today.isEmpty && b.routinesToday.isEmpty && b.doneToday.isEmpty;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, 0),
                sliver: SliverToBoxAdapter(child: _Header(controller: c)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, 0),
                sliver: SliverToBoxAdapter(child: _ProgressPanel(buckets: b)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
                sliver: SliverToBoxAdapter(child: _QuickCapture(controller: c)),
              ),
              if (!store.loaded.value)
                const SliverToBoxAdapter(child: SizedBox(height: 300, child: SkeletonList(count: 3)))
              else ...[
                if (b.overdue.isNotEmpty)
                  ..._section(context, 'overdue'.tr, b.overdue.length, [
                    for (final x in b.overdue) TaskTile(task: x),
                  ], color: t.danger),
                if (b.today.isNotEmpty || b.doneToday.isNotEmpty)
                  ..._section(context, 'today_focus'.tr, b.today.length, [
                    for (final x in b.today) TaskTile(task: x),
                    for (final x in b.doneToday) TaskTile(task: x, swipe: false),
                  ]),
                if (b.routinesToday.isNotEmpty) ...[
                  _sectionHeader(
                    context,
                    'routines_today'.tr,
                    b.routinesToday.length,
                    trailing: TextButton(onPressed: () => Get.toNamed(Routes.routines), child: Text('see_all'.tr)),
                  ),
                  SliverToBoxAdapter(child: _RoutineStrip(items: b.routinesToday)),
                ],
                if (empty)
                  SliverToBoxAdapter(
                    child: EmptyState(
                      compact: true,
                      illustration: Illustration.tasks,
                      title: 'today_all_clear'.tr,
                      body: 'today_all_clear_body'.tr,
                    ),
                  ),
                if (b.upcoming.isNotEmpty)
                  ..._section(
                    context,
                    'upcoming'.tr,
                    b.upcoming.length,
                    [for (final x in b.upcoming.take(4)) TaskTile(task: x)],
                    trailing: TextButton(onPressed: () => Get.find<ShellController>().go(2), child: Text('see_all'.tr)),
                  ),
                if (c.recentNotes.isNotEmpty) ...[
                  _sectionHeader(
                    context,
                    'recent_notes'.tr,
                    null,
                    trailing: TextButton(onPressed: () => Get.find<ShellController>().go(1), child: Text('see_all'.tr)),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 168,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                        scrollDirection: Axis.horizontal,
                        itemCount: c.recentNotes.length,
                        separatorBuilder: (_, _) => const SizedBox(width: Gap.md),
                        itemBuilder: (_, i) =>
                            SizedBox(width: 172, child: NoteCard(note: c.recentNotes[i], compact: true)),
                      ),
                    ),
                  ),
                ],
                if (c.recentCaptures.isNotEmpty) ...[
                  _sectionHeader(
                    context,
                    'recent_captures'.tr,
                    null,
                    trailing: TextButton(onPressed: () => Get.toNamed(Routes.captures), child: Text('see_all'.tr)),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                    sliver: SliverList.separated(
                      itemCount: c.recentCaptures.length,
                      separatorBuilder: (_, _) => const SizedBox(height: Gap.sm),
                      itemBuilder: (_, i) => CaptureRow(capture: c.recentCaptures[i]),
                    ),
                  ),
                ],
              ],
              SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context))),
            ],
          );
        }),
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title, int? count, {Widget? trailing, Color? color}) =>
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
        sliver: SliverToBoxAdapter(
          child: SectionHeader(title, count: count, trailing: trailing),
        ),
      );

  List<Widget> _section(
    BuildContext context,
    String title,
    int count,
    List<Widget> children, {
    Widget? trailing,
    Color? color,
  }) => [
    _sectionHeader(context, title, count, trailing: trailing, color: color),
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md),
      sliver: SliverToBoxAdapter(
        child: Container(
          decoration: BoxDecoration(
            color: context.tokens.raised,
            borderRadius: Radii.card,
            border: Border.all(color: context.tokens.line),
          ),
          padding: const EdgeInsets.symmetric(vertical: Gap.xs, horizontal: Gap.xs),
          child: Column(children: children),
        ),
      ),
    ),
  ];
}

class _Header extends StatelessWidget {
  const _Header({required this.controller});
  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Fmt.headerDate(DateTime.now()), style: context.text.labelMedium?.copyWith(color: t.inkSoft)),
              const SizedBox(height: Gap.xs),
              HighlightTitle(controller.greeting(), style: context.text.displaySmall),
            ],
          ),
        ),
        IconCircleButton(icon: Icons.search_rounded, tooltip: 'search'.tr, onTap: () => Get.toNamed(Routes.search)),
        const SizedBox(width: Gap.sm),
        HubButton(key: TourKeys.hub),
      ],
    );
  }
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({required this.buckets});
  final TaskBuckets buckets;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final b = buckets;
    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(color: t.ink, borderRadius: BorderRadius.circular(Radii.xl)),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: b.todayProgress),
              duration: Motion.slow,
              curve: Motion.stroke,
              builder: (_, v, _) => CustomPaint(
                painter: _RingPainter(progress: v, color: t.accent, track: t.paper.withValues(alpha: 0.14)),
                child: Center(
                  child: Text('${(v * 100).round()}%', style: context.text.titleMedium?.copyWith(color: t.paper)),
                ),
              ),
            ),
          ),
          const SizedBox(width: Gap.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'progress_today'.trWith({'done': b.todayDone, 'total': b.todayTotal}),
                  style: context.text.titleLarge?.copyWith(color: t.paper),
                ),
                const SizedBox(height: Gap.sm),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.xs,
                  children: [
                    if (b.overdue.isNotEmpty)
                      _chip(context, Icons.warning_amber_rounded, '${b.overdue.length} ${'overdue'.tr}', t.danger),
                    _chip(context, Icons.repeat_rounded, '${b.routinesToday.length} ${'routines'.tr}', t.accent),
                    _chip(
                      context,
                      Icons.upcoming_outlined,
                      '${b.upcoming.length} ${'upcoming'.tr}',
                      t.paper.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, IconData icon, String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Text(label, style: context.text.labelMedium?.copyWith(color: context.tokens.paper.withValues(alpha: 0.82))),
    ],
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.track});
  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.11;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.progress != progress || o.color != color;
}

class _QuickCapture extends StatelessWidget {
  const _QuickCapture({required this.controller});
  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: TourKeys.quickAdd,
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: t.line),
        boxShadow: t.softShadow,
      ),
      padding: const EdgeInsetsDirectional.only(start: Gap.xs, end: Gap.xs),
      child: Row(
        children: [
          Obx(
            () => IconButton(
              tooltip: controller.quickAsNote.value ? 'item_note'.tr : 'item_task'.tr,
              onPressed: () => controller.quickAsNote.toggle(),
              icon: AnimatedSwitcher(
                duration: Motion.fast,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  controller.quickAsNote.value ? Icons.sticky_note_2_outlined : Icons.add_task_rounded,
                  key: ValueKey(controller.quickAsNote.value),
                  color: t.accent,
                ),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller.quickText,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => controller.submitQuick(),
              decoration: InputDecoration(
                hintText: 'quick_capture_hint'.tr,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: Gap.md),
              ),
            ),
          ),
          IconButton(
            tooltip: 'add'.tr,
            onPressed: controller.submitQuick,
            icon: Icon(Icons.arrow_upward_rounded, color: t.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _RoutineStrip extends StatelessWidget {
  const _RoutineStrip({required this.items});
  final List<RoutineOccurrence> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final store = Get.find<TaskStore>();
    return SizedBox(
      height: 92,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
        itemBuilder: (_, i) {
          final r = items[i];
          return Pressable(
            onTap: () => store.toggleOccurrence(r.task, r.date),
            onLongPress: () => Get.toNamed(Routes.task, arguments: r.task.id),
            child: AnimatedContainer(
              duration: Motion.medium,
              width: 132,
              padding: const EdgeInsets.all(Gap.md),
              decoration: BoxDecoration(
                color: r.done ? t.accent : t.raised,
                borderRadius: BorderRadius.circular(Radii.lg),
                border: Border.all(color: r.done ? t.accent : t.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        r.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: r.done ? Colors.white : t.inkFaint,
                      ),
                      const Spacer(),
                      if (r.task.dueMinute != null)
                        Text(
                          Fmt.minuteOfDay(r.task.dueMinute!),
                          style: context.text.labelSmall?.copyWith(color: r.done ? Colors.white70 : t.inkFaint),
                        ),
                    ],
                  ),
                  const Spacer(),
                  AutoDirText(
                    r.task.title,
                    maxLines: 2,
                    style: context.text.labelLarge?.copyWith(color: r.done ? Colors.white : t.ink),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Compact row for a voice capture with live pipeline status.
class CaptureRow extends StatelessWidget {
  const CaptureRow({super.key, required this.capture});
  final VoiceCapture capture;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = capture.status;
    final color = switch (s) {
      CaptureStatus.completed => t.success,
      CaptureStatus.failed => t.danger,
      CaptureStatus.needsModel => t.warning,
      _ => t.accent,
    };
    return MarginCard(
      railColor: color,
      padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.md, Gap.md),
      onTap: () => Get.toNamed(Routes.captureResult, arguments: capture.id),
      child: Row(
        children: [
          Icon(Icons.graphic_eq_rounded, color: color),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoDirText(
                  (capture.transcript?.trim().isNotEmpty ?? false) ? capture.transcript! : 'voice_note'.tr,
                  maxLines: 1,
                  style: context.text.bodyMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.ago(capture.createdAt)} · ${Fmt.duration(Duration(milliseconds: capture.durationMs))}',
                  style: context.text.labelSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: Gap.md),
          if (s.isWorking || s == CaptureStatus.recorded)
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          else
            MetaPill(label: 'capture_status_${s.name}'.tr, color: color, filled: true),
        ],
      ),
    );
  }
}
