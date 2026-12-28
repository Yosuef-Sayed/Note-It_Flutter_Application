import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

enum ToastKind { info, success, undo, error }

/// Short messages at the very bottom of the screen, the same everywhere.
///
/// They lie on top of what is there (the navigation bar, a toolbar) and never
/// move it: nothing on the page changes its place because of a message. Only
/// the keyboard and the system's own bar are kept clear.
abstract final class Toast {
  static Duration durationFor(ToastKind k) => switch (k) {
    ToastKind.success => const Duration(milliseconds: 1900),
    ToastKind.info => const Duration(milliseconds: 2300),
    ToastKind.undo => const Duration(seconds: 5),
    ToastKind.error => const Duration(milliseconds: 4500),
  };

  static OverlayEntry? _entry;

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
  }

  static void error(String message) => show(message, kind: ToastKind.error);
  static void success(String message, {IconData icon = Icons.check_rounded}) =>
      show(message, kind: ToastKind.success, icon: icon);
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
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Someone who has the screen read to them needs longer to reach a button.
    final slow = MediaQuery.accessibleNavigationOf(context) && widget.actionLabel != null;
    _timer ??= Timer(Toast.durationFor(widget.kind) * (slow ? 3 : 1), _leave);
  }

  Future<void> _leave() async {
    _timer?.cancel();
    if (!mounted) return;
    await _in.reverse();
    if (mounted) widget.onGone();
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
    final m = MediaQuery.of(context);
    final error = widget.kind == ToastKind.error;
    final icon = widget.icon ?? (error ? Icons.error_outline_rounded : null);
    final style = context.text.bodyMedium?.copyWith(color: t.paper);
    return AnimatedPositioned(
      duration: Motion.fast,
      left: Gap.lg,
      right: Gap.lg,
      bottom: math.max(m.viewInsets.bottom, m.viewPadding.bottom) + Gap.sm,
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
