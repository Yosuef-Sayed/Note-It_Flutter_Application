import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/paper.dart';

/// One button for everything that can be started here. It opens a short list
/// above itself; tapping beside it, or Back, closes it again.
class CreateButton extends StatelessWidget {
  const CreateButton({super.key, required this.onNote, required this.onCode});
  final VoidCallback onNote;
  final VoidCallback onCode;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    Haptics.light();
    final run = await Navigator.of(context, rootNavigator: true).push(
      _CreateRoute(
        button: box.localToGlobal(Offset.zero) & box.size,
        barrier: context.tokens.paper.withValues(alpha: 0.72),
        actions: [(Icons.edit_rounded, 'new_note'.tr, onNote), (Icons.code_rounded, 'new_code_note'.tr, onCode)],
      ),
    );
    run?.call();
  }

  @override
  Widget build(BuildContext context) => _MainButton(open: 0, onTap: () => _open(context));
}

class _MainButton extends StatelessWidget {
  const _MainButton({required this.open, required this.onTap});

  /// 0 closed, 1 open.
  final double open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FloatingActionButton.extended(
      heroTag: null,
      // The button already says Create; only the cross needs a name.
      tooltip: open > 0.5 ? 'close'.tr : null,
      backgroundColor: t.ink,
      foregroundColor: t.paper,
      onPressed: onTap,
      icon: Transform.rotate(angle: open * 0.785398, child: const Icon(Icons.add_rounded)),
      label: Text('create'.tr),
    );
  }
}

class _CreateRoute extends PopupRoute<VoidCallback> {
  _CreateRoute({required this.button, required this.barrier, required this.actions});

  /// Where the main button is on screen.
  final Rect button;
  final Color barrier;
  final List<(IconData, String, VoidCallback)> actions;

  @override
  Color get barrierColor => barrier;
  @override
  bool get barrierDismissible => true;
  @override
  String get barrierLabel => 'close'.tr;
  @override
  Duration get transitionDuration => Motion.medium;
  @override
  Duration get reverseTransitionDuration => Motion.fast;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> _) {
    final rtl = context.isRtl;
    final screen = MediaQuery.sizeOf(context);
    final side = rtl ? button.left : screen.width - button.right;
    return Stack(
      children: [
        Positioned(
          left: rtl ? side : null,
          right: rtl ? null : side,
          bottom: screen.height - button.bottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, a) in actions.indexed)
                _SmallAction(
                  // The one nearest the button leads.
                  animation: CurvedAnimation(
                    parent: animation,
                    curve: Interval((actions.length - 1 - i) * 0.18, 1, curve: Motion.stroke),
                  ),
                  distance: (actions.length - i) * 44.0,
                  icon: a.$1,
                  label: a.$2,
                  onTap: () => Navigator.pop(context, a.$3),
                ),
              AnimatedBuilder(
                animation: animation,
                builder: (_, _) => _MainButton(open: animation.value, onTap: () => Navigator.pop(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SmallAction extends AnimatedWidget {
  const _SmallAction({
    required Animation<double> animation,
    required this.distance,
    required this.icon,
    required this.label,
    required this.onTap,
  }) : super(listenable: animation);

  /// How far below its place it starts, so that it comes out of the button.
  final double distance;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = (listenable as Animation<double>).value;
    final t = context.tokens;
    return Opacity(
      opacity: v.clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, lerpDouble(distance, 0, v)!),
        child: Transform.scale(
          scale: lerpDouble(0.7, 1, v),
          alignment: AlignmentDirectional.bottomEnd.resolve(Directionality.of(context)),
          child: Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: SizedBox(
              height: kMinTouch,
              child: FloatingActionButton.extended(
                heroTag: null,
                elevation: 2,
                backgroundColor: t.raised,
                foregroundColor: t.ink,
                onPressed: onTap,
                icon: Icon(icon, size: 20, color: t.accent),
                label: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
