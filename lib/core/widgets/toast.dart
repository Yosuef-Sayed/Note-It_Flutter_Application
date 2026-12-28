import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

enum ToastKind { info, success, undo, error }

/// Short messages at the bottom of the screen, the same everywhere.
///
/// They sit right above whatever is at the bottom: the keyboard, a
/// [ToastShelf] (the dock, a toolbar) or the system's own bar. Floating
/// buttons wrapped in [AboveToast] move up while one is shown.
abstract final class Toast {
  static Duration durationFor(ToastKind k) => switch (k) {
    ToastKind.success => const Duration(milliseconds: 1900),
    ToastKind.info => const Duration(milliseconds: 2300),
    ToastKind.undo => const Duration(seconds: 5),
    ToastKind.error => const Duration(milliseconds: 4500),
  };

  static OverlayEntry? _entry;

  /// How far up the toast on screen reaches, 0 when there is none.
  static final _top = ValueNotifier<double>(0);

  static void show(String message, {String? actionLabel, VoidCallback? onAction, IconData? icon, ToastKind? kind}) {
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) return;
    hide();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastBar(
        key: ObjectKey(entry),
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        icon: icon,
        kind: kind ?? (actionLabel != null ? ToastKind.undo : ToastKind.info),
        onGone: () {
          if (_entry == entry) hide();
        },
      ),
    );
    overlay.insert(_entry = entry);
  }

  static void hide() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    if (_top.value != 0) SchedulerBinding.instance.addPostFrameCallback((_) => _settle());
  }

  static void _settle() {
    if (_entry == null) _top.value = 0;
  }

  static void error(String message) => show(message, kind: ToastKind.error);
  static void success(String message, {IconData icon = Icons.check_rounded}) =>
      show(message, kind: ToastKind.success, icon: icon);
}

/// Marks something that stays at the bottom of its screen, so toasts stay
/// clear of it.
class ToastShelf extends StatefulWidget {
  const ToastShelf({super.key, required this.child});
  final Widget child;

  static final _shelves = <_ToastShelfState>[];

  /// How far up the shelf of the screen in front reaches.
  static double _reach(double screenHeight) {
    for (final s in _shelves.reversed) {
      final box = s.context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !(ModalRoute.isCurrentOf(s.context) ?? true)) continue;
      return screenHeight - box.localToGlobal(Offset.zero).dy;
    }
    return 0;
  }

  @override
  State<ToastShelf> createState() => _ToastShelfState();
}

class _ToastShelfState extends State<ToastShelf> {
  @override
  void initState() {
    super.initState();
    ToastShelf._shelves.add(this);
  }

  @override
  void dispose() {
    ToastShelf._shelves.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Lifts a floating button while a toast is on screen.
class AboveToast extends StatelessWidget {
  const AboveToast({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: Toast._top,
    builder: (context, top, child) => AnimatedPadding(
      duration: Motion.medium,
      curve: Motion.stroke,
      padding: EdgeInsets.only(bottom: _lift(context, top)),
      child: child,
    ),
    child: child,
  );

  /// The button's own place is where its bottom edge is; only the room above
  /// that grows.
  static double _lift(BuildContext context, double top) {
    final box = top > 0 ? context.findRenderObject() : null;
    if (box is! RenderBox || !box.hasSize) return 0;
    final below = MediaQuery.sizeOf(context).height - box.localToGlobal(Offset(0, box.size.height)).dy;
    return math.max(0, top + Gap.sm - below);
  }
}

class _ToastBar extends StatefulWidget {
  const _ToastBar({
    super.key,
    required this.message,
    required this.kind,
    required this.onGone,
    this.actionLabel,
    this.onAction,
    this.icon,
  });
  final String message;
  final ToastKind kind;
  final VoidCallback onGone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  State<_ToastBar> createState() => _ToastBarState();
}

class _ToastBarState extends State<_ToastBar> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: Motion.medium, reverseDuration: Motion.fast)..forward();
  late final _curve = CurvedAnimation(parent: _in, curve: Motion.stroke);
  final _bar = GlobalKey();
  Timer? _timer;
  double _bottom = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Someone who has the screen read to them needs longer to reach a button.
    final slow = MediaQuery.accessibleNavigationOf(context) && widget.actionLabel != null;
    _timer ??= Timer(Toast.durationFor(widget.kind) * (slow ? 3 : 1), _leave);
    if (_bottom < 0) {
      _place();
      SchedulerBinding.instance.addPostFrameCallback(_follow);
    }
  }

  Future<void> _leave() async {
    _timer?.cancel();
    if (!mounted) return;
    await _in.reverse();
    if (mounted) widget.onGone();
  }

  void _place() {
    final m = MediaQuery.of(context);
    final shelf = ToastShelf._reach(m.size.height);
    _bottom = math.max(m.viewInsets.bottom, shelf > 0 ? shelf : m.viewPadding.bottom) + Gap.sm;
  }

  /// The keyboard or the screen below may change while the message is up.
  void _follow(Duration _) {
    if (!mounted) return;
    final before = _bottom;
    _place();
    if (before != _bottom) setState(() {});
    final h = _bar.currentContext?.size?.height;
    if (h != null && _timer!.isActive) Toast._top.value = _bottom + h;
    SchedulerBinding.instance.addPostFrameCallback(_follow);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _curve.dispose();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final error = widget.kind == ToastKind.error;
    final icon = widget.icon ?? (error ? Icons.error_outline_rounded : null);
    final style = context.text.bodyMedium?.copyWith(color: t.paper);
    return AnimatedPositioned(
      duration: Motion.fast,
      left: Gap.lg,
      right: Gap.lg,
      bottom: _bottom,
      child: FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(_curve),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Dismissible(
                key: const ValueKey('toast'),
                onDismissed: (_) => widget.onGone(),
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Material(
                    key: _bar,
                    color: t.ink,
                    elevation: 3,
                    borderRadius: BorderRadius.circular(Radii.md),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, 0, Gap.xs, 0),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: [
                            if (icon != null) ...[
                              Icon(icon, color: error ? AppColors.legible(t.danger, t.ink) : t.paper, size: 20),
                              const SizedBox(width: Gap.sm),
                            ],
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(top: Gap.md, bottom: Gap.md, end: Gap.md),
                                child: Text(widget.message, style: style),
                              ),
                            ),
                            if (widget.actionLabel case final label?)
                              TextButton(
                                // The bar is the page's ink colour, the
                                // opposite of what the accent is made to be
                                // read on.
                                style: TextButton.styleFrom(foregroundColor: AppColors.legible(t.accent, t.ink)),
                                onPressed: () {
                                  widget.onAction?.call();
                                  _leave();
                                },
                                child: Text(label),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
