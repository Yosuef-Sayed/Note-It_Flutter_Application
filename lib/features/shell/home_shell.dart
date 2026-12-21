import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../calendar/calendar_view.dart';
import '../dashboard/today_view.dart';
import '../notes/notes_view.dart';
import '../tasks/tasks_view.dart';

class ShellController extends GetxController {
  final index = 0.obs;
  void go(int i) {
    if (index.value != i) Haptics.light();
    index.value = i;
  }
}

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const dockHeight = 72.0;

  /// Bottom padding a scrollable tab needs so content clears the dock.
  static double bottomInset(BuildContext context) => dockHeight + MediaQuery.paddingOf(context).bottom + Gap.xxl;

  @override
  Widget build(BuildContext context) {
    final c = Get.put(ShellController());
    return Scaffold(
      extendBody: true,
      body: Obx(
        () =>
            IndexedStack(index: c.index.value, children: const [TodayView(), NotesView(), TasksView(), CalendarView()]),
      ),
      bottomNavigationBar: Obx(() => InkDock(index: c.index.value, onTap: c.go)),
    );
  }
}

/// Floating navigation dock with the signature capture button in the middle.
class InkDock extends StatelessWidget {
  const InkDock({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final items = [
      (Icons.wb_twilight_rounded, 'nav_today'),
      (Icons.sticky_note_2_outlined, 'nav_notes'),
      (Icons.check_circle_outline_rounded, 'nav_tasks'),
      (Icons.calendar_month_outlined, 'nav_calendar'),
    ];
    Widget item(int i) => Expanded(
      child: _DockItem(icon: items[i].$1, label: items[i].$2.tr, selected: index == i, onTap: () => onTap(i)),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, math.max(bottom, Gap.md)),
      child: SizedBox(
        height: HomeShell.dockHeight,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: t.raised.withValues(alpha: 0.97),
                borderRadius: BorderRadius.circular(Radii.xl),
                border: Border.all(color: t.line),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: t.isDark ? 0.4 : 0.10),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Row(children: [item(0), item(1), const SizedBox(width: 76), item(2), item(3)]),
            ),
            const CaptureButton(),
          ],
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = selected ? t.accent : t.inkFaint;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: Motion.medium,
              curve: Motion.stroke,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? t.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
              child: Icon(icon, color: color, size: 23),
            ),
            const SizedBox(height: 3),
            ExcludeSemantics(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                style: context.text.labelSmall?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Raised, softly breathing mic button. Tap opens the recorder; long-press
/// starts recording immediately.
class CaptureButton extends StatefulWidget {
  const CaptureButton({super.key});

  @override
  State<CaptureButton> createState() => _CaptureButtonState();
}

class _CaptureButtonState extends State<CaptureButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Positioned(
      top: -22,
      child: Semantics(
        button: true,
        label: 'nav_capture'.tr,
        child: Pressable(
          scale: 0.92,
          onTap: () => Get.toNamed(Routes.capture),
          onLongPress: () => Get.toNamed(Routes.capture, arguments: {'autostart': true}),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final v = (math.sin(_c.value * math.pi * 2) + 1) / 2;
              return Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color.lerp(t.accent, Colors.white, 0.18)!, t.accent],
                  ),
                  border: Border.all(color: t.paper, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: t.accent.withValues(alpha: 0.28 + 0.18 * v),
                      blurRadius: 18 + 10 * v,
                      spreadRadius: 1 + 2 * v,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: child,
              );
            },
            child: const Icon(Icons.mic_rounded, color: Colors.white, size: 30),
          ),
        ),
      ),
    );
  }
}
