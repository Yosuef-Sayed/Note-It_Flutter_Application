import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ink_orb.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/toast.dart';
import '../../routes/app_routes.dart';
import '../privacy/vault_service.dart';
import '../calendar/calendar_view.dart';
import '../dashboard/today_view.dart';
import '../notes/notes_view.dart';
import '../onboarding/product_tour.dart';
import '../tasks/tasks_view.dart';
import '../voice_recording/recorder_service.dart';
import 'tools_hub.dart';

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

  /// How far the record button stands out above the dock.
  static const captureRise = 36.0;

  /// Bottom padding a scrollable tab needs so content clears the dock.
  ///
  /// The shell's Scaffold uses `extendBody`, so inside a tab the bottom
  /// padding already *is* the dock plus the system bar. (Adding the dock
  /// height again is what used to push the floating buttons to mid-screen.)
  static double bottomInset(BuildContext context) => MediaQuery.paddingOf(context).bottom + Gap.xxl;

  /// Floating buttons sit just above the dock.
  static double fabBottom(BuildContext context) => MediaQuery.paddingOf(context).bottom + Gap.md;

  @override
  Widget build(BuildContext context) {
    final c = Get.put(ShellController());
    return Scaffold(
      extendBody: true,
      // The strip beside the raised button belongs to the page: it is seen
      // and touched through, so it doesn't count as covered.
      body: Builder(
        builder: (context) {
          final m = MediaQuery.of(context);
          return MediaQuery(
            data: m.copyWith(padding: m.padding.copyWith(bottom: math.max(0, m.padding.bottom - captureRise))),
            child: Obx(
              () => FadeThroughStack(
                index: c.index.value,
                children: const [TodayView(), NotesView(), TasksView(), CalendarView()],
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: ToastShelf(
        child: Obx(() => InkDock(index: c.index.value, onTap: c.go)),
      ),
    );
  }
}

/// IndexedStack with a material "fade through" when the index changes. Tabs
/// keep their state; offstage tabs don't animate or receive input.
class FadeThroughStack extends StatefulWidget {
  const FadeThroughStack({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;
  @override
  State<FadeThroughStack> createState() => _FadeThroughStackState();
}

class _FadeThroughStackState extends State<FadeThroughStack> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.medium, value: 1);
  late final _curve = CurvedAnimation(parent: _c, curve: Motion.stroke);
  late final _scale = Tween(begin: 0.985, end: 1.0).animate(_curve);

  /// Tabs are built the first time they're opened, not all at launch.
  late final _visited = {widget.index};

  @override
  void didUpdateWidget(FadeThroughStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _visited.add(widget.index);
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          if (!_visited.contains(i))
            const SizedBox.shrink()
          else
            // The same wrappers stay in place for every tab so switching
            // never rebuilds a tab's element tree (scroll and filters kept).
            Offstage(
              offstage: i != widget.index,
              child: TickerMode(
                enabled: i == widget.index,
                child: FadeTransition(
                  opacity: i == widget.index ? _curve : kAlwaysCompleteAnimation,
                  child: ScaleTransition(
                    scale: i == widget.index ? _scale : kAlwaysCompleteAnimation,
                    child: RepaintBoundary(child: widget.children[i]),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

/// Header button present on every tab: opens the Tools hub (which includes
/// Settings), so every feature is one tap away from anywhere.
class HubButton extends StatelessWidget {
  const HubButton({super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: 'tools'.tr,
      child: Semantics(
        button: true,
        child: Material(
          color: t.ink,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: ToolsHub.open,
            onLongPress: () => Get.toNamed(Routes.settings),
            child: SizedBox(width: 44, height: 44, child: Icon(Icons.apps_rounded, size: 22, color: t.paper)),
          ),
        ),
      ),
    );
  }
}

/// The one header all tabs share, so the Tools button sits on exactly the
/// same pixels everywhere, in both directions.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.overline, this.actions = const [], this.hubKey});
  final Widget title;

  /// Small line above the title (the date on Today).
  final String? overline;
  final List<Widget> actions;
  final Key? hubKey;

  static const height = 64.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(Gap.xl, Gap.sm, Gap.xl, 0),
    child: SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (overline != null) ...[
                  Text(overline!, style: context.text.labelMedium?.copyWith(color: context.tokens.inkSoft)),
                  const SizedBox(height: 3),
                ],
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: title),
                ),
              ],
            ),
          ),
          const SizedBox(width: Gap.sm),
          for (final a in actions) ...[a, const SizedBox(width: Gap.sm)],
          HubButton(key: hubKey),
        ],
      ),
    ),
  );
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
      child: _DockItem(
        icon: items[i].$1,
        label: items[i].$2.tr,
        selected: index == i,
        onTap: () => onTap(i),
        // Notes, held: the owner's way into the private space.
        onLongPress: i != 1
            ? null
            : () {
                if (!VaultService.to.exists.value) return;
                Haptics.medium();
                Get.toNamed<void>(Routes.privateSpace);
              },
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, math.max(bottom, Gap.md)),
      child: SizedBox(
        height: HomeShell.dockHeight + HomeShell.captureRise,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: HomeShell.captureRise),
              child: Container(
                key: TourKeys.dock,
                decoration: BoxDecoration(
                  color: t.raised,
                  borderRadius: BorderRadius.circular(Radii.xl),
                  border: Border.all(color: t.line),
                  // On a dark page a shadow can't be seen, only paid for.
                  boxShadow: t.isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.10),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                          ),
                        ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(children: [item(0), item(1), const SizedBox(width: 72), item(2), item(3)]),
                ),
              ),
            ),
            CaptureButton(key: TourKeys.capture),
          ],
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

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
        onLongPress: onLongPress,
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
              child: AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: Motion.medium,
                curve: Motion.emphasized,
                child: Icon(icon, color: color, size: 23),
              ),
            ),
            const SizedBox(height: 3),
            ExcludeSemantics(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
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

/// Raised capture button showing the same living ink orb as the recorder.
/// While a recording is in progress it follows the live voice level.
/// Tap opens the recorder; long-press starts recording immediately.
class CaptureButton extends StatelessWidget {
  const CaptureButton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rec = Get.isRegistered<RecorderService>() ? Get.find<RecorderService>() : null;
    return Positioned(
      top: 0,
      child: Pressable(
        semanticLabel: 'nav_capture'.tr,
        scale: 0.92,
        onTap: () => Get.toNamed(Routes.capture),
        onLongPress: () => Get.toNamed(Routes.capture, arguments: {'autostart': true}),
        child: Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.transparent,
            boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 6))],
          ),
          child: ClipOval(
            child: Obx(() {
              final recording = rec?.state.value == RecorderState.recording;
              return LiveOrb(
                color: recording ? t.danger : t.accent,
                size: 76,
                recording: recording,
                level: () => (rec != null && rec.levels.isNotEmpty) ? rec.levels.last : 0,
                child: Icon(recording ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 30),
              );
            }),
          ),
        ),
      ),
    );
  }
}
