import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/paper.dart';

/// An attachment being moved: within a note's text, between the text and the
/// board below it, or on the board. The position a target is told is where
/// the finger is.
class AttachmentDrag {
  const AttachmentDrag(this.id);
  final String id;
}

/// Pressing and holding picks the attachment up. Moving the finger drags it,
/// letting go without moving opens [onMenu]. A tap opens it, and scrolling
/// past it does neither.
class DraggableAttachment extends StatefulWidget {
  const DraggableAttachment({
    super.key,
    required this.id,
    required this.child,
    required this.face,
    required this.onTap,
    required this.onMenu,
    this.onDragging,
  });
  final String id;
  final Widget child;

  /// What hangs at the finger.
  final Widget face;
  final VoidCallback onTap;
  final VoidCallback onMenu;
  final ValueChanged<bool>? onDragging;

  /// Less than this is a trembling finger, not a drag.
  static const slack = 14.0;

  @override
  State<DraggableAttachment> createState() => _DraggableAttachmentState();
}

class _DraggableAttachmentState extends State<DraggableAttachment> {
  Offset _moved = Offset.zero;
  double _furthest = 0;
  EdgeDraggingAutoScroller? _auto;

  void _end() {
    _auto?.stopAutoScroll();
    _auto = null;
    widget.onDragging?.call(false);
    if (_furthest <= DraggableAttachment.slack) widget.onMenu();
  }

  @override
  Widget build(BuildContext context) => LongPressDraggable<AttachmentDrag>(
    data: AttachmentDrag(widget.id),
    delay: const Duration(milliseconds: 380),
    dragAnchorStrategy: pointerDragAnchorStrategy,
    // Just below the finger, so the line that shows where it will land isn't
    // covered.
    feedback: FractionalTranslation(
      translation: const Offset(-0.5, 0),
      child: Padding(
        padding: const EdgeInsets.only(top: Gap.lg),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180, maxHeight: 110),
            child: Opacity(opacity: 0.9, child: widget.face),
          ),
        ),
      ),
    ),
    childWhenDragging: Opacity(opacity: 0.3, child: widget.child),
    onDragStarted: () {
      _moved = Offset.zero;
      _furthest = 0;
      Haptics.medium();
      widget.onDragging?.call(true);
    },
    onDragUpdate: (d) {
      _moved += d.delta;
      if (_moved.distance > _furthest) _furthest = _moved.distance;
      if (_furthest <= DraggableAttachment.slack) return;
      // Near the top or bottom edge the page scrolls along.
      final page = Scrollable.maybeOf(context);
      if (page == null) return;
      _auto ??= EdgeDraggingAutoScroller(page, velocityScalar: 24);
      _auto!.startAutoScrollIfNecessary(Rect.fromCenter(center: d.globalPosition, width: 1, height: 140));
    },
    onDragEnd: (_) => _end(),
    child: GestureDetector(onTap: widget.onTap, child: widget.child),
  );

  @override
  void dispose() {
    _auto?.stopAutoScroll();
    super.dispose();
  }
}
