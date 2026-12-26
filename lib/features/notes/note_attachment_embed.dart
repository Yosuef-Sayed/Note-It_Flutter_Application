import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../attachments/attachment_preview.dart';
import '../attachments/attachment_strip.dart';
import 'note_editor_controller.dart';

/// Drag payload for an attachment being moved inside the note text.
class AttachmentDrag {
  const AttachmentDrag(this.id);
  final String id;
}

/// Renders attachments that sit between lines of a note.
class AttachmentEmbedBuilder extends q.EmbedBuilder {
  const AttachmentEmbedBuilder(this.controller);
  final NoteEditorController controller;

  @override
  String get key => NoteEditorController.embedType;

  @override
  Widget build(BuildContext context, q.EmbedContext embedContext) {
    final id = embedContext.node.value.data;
    if (id is! String) return const SizedBox.shrink();
    return Obx(() {
      final a = controller.attachments[id];
      if (a == null) {
        // Still loading, or its file was deleted elsewhere.
        return const SizedBox(height: 8);
      }
      return _InlineAttachment(controller: controller, attachment: a);
    });
  }
}

class _InlineAttachment extends StatefulWidget {
  const _InlineAttachment({required this.controller, required this.attachment});
  final NoteEditorController controller;
  final Attachment attachment;
  @override
  State<_InlineAttachment> createState() => _InlineAttachmentState();
}

class _InlineAttachmentState extends State<_InlineAttachment> {
  double _travel = 0;

  Attachment get a => widget.attachment;

  void _menu() {
    final repo = sl<AttachmentRepository>();
    AttachmentActions.sheet(
      a,
      extra: [
        if (a.isImage)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.xs),
            child: Wrap(
              spacing: Gap.sm,
              children: [
                for (final (w, label) in [(1, 'size_small'), (2, 'size_medium'), (3, 'size_large'), (4, 'size_full')])
                  ChoiceChip(
                    label: Text(label.tr),
                    selected: a.gridW == w,
                    showCheckmark: false,
                    onSelected: (_) {
                      Get.back();
                      repo.setLayout(a.id, x: a.gridX ?? 0, y: a.gridY ?? 0, w: w, h: a.gridH);
                    },
                  ),
              ],
            ),
          ),
        SheetAction(
          icon: Icons.grid_view_rounded,
          label: 'move_below_text'.tr,
          onTap: () {
            Get.back();
            widget.controller.removeFromText(a.id);
          },
        ),
      ],
      onDelete: () => widget.controller.deleteAttachment(a.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final face = Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: a.isImage ? const [0.34, 0.5, 0.75, 1.0][a.gridW.clamp(1, 4) - 1] : 1,
          child: a.isImage ? _image(t) : _card(context),
        ),
      ),
    );
    return LongPressDraggable<AttachmentDrag>(
      data: AttachmentDrag(a.id),
      delay: const Duration(milliseconds: 380),
      feedback: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220, maxHeight: 160),
          child: Opacity(opacity: 0.92, child: a.isImage ? _image(t) : _card(context)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: face),
      onDragStarted: () {
        _travel = 0;
        Haptics.medium();
      },
      onDragUpdate: (d) => _travel += d.delta.distance,
      onDragEnd: (_) {
        if (_travel <= 14) _menu();
      },
      child: GestureDetector(onTap: () => AttachmentPreview.open(a), child: face),
    );
  }

  Widget _image(NoteItTokens t) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.md),
    child: FutureBuilder<String>(
      future: sl<AttachmentRepository>().absolutePath(a),
      builder: (context, s) => s.hasData
          ? Image.file(
              File(s.data!),
              fit: BoxFit.cover,
              // Decode at display size: full camera photos would use ~50 MB each.
              cacheWidth: 1080,
              errorBuilder: (context, _, _) => _card(context),
            )
          : Container(height: 140, color: t.sunken),
    ),
  );

  Widget _card(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: t.sunken,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: t.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(a.isVideo ? Icons.play_circle_fill_rounded : iconForMime(a.mimeType), color: t.accent, size: 28),
          const SizedBox(width: Gap.md),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(a.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                Text(Fmt.bytes(a.sizeBytes), style: context.text.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Wraps the note text: shows where a dragged attachment will land and moves
/// it to the start of that line on drop.
class AttachmentDropArea extends StatefulWidget {
  const AttachmentDropArea({super.key, required this.controller, required this.child});
  final NoteEditorController controller;
  final Widget child;
  @override
  State<AttachmentDropArea> createState() => _AttachmentDropAreaState();
}

class _AttachmentDropAreaState extends State<AttachmentDropArea> {
  double? _y;
  int? _offset;
  EdgeDraggingAutoScroller? _auto;

  void _track(Offset global) {
    final editor = widget.controller.editorKey.currentState?.renderEditor;
    if (editor == null) return;
    final pos = editor.getPositionForOffset(global);
    final caret = editor.getLocalRectForCaret(TextPosition(offset: pos.offset));
    final line = editor.localToGlobal(caret.topLeft);
    final box = context.findRenderObject()! as RenderBox;
    setState(() {
      _offset = pos.offset;
      _y = box.globalToLocal(line).dy;
    });
    _auto ??= EdgeDraggingAutoScroller(Scrollable.of(context), velocityScalar: 24);
    _auto!.startAutoScrollIfNecessary(Rect.fromCenter(center: global, width: 1, height: 140));
  }

  void _stop() {
    _auto?.stopAutoScroll();
    _auto = null;
    if (mounted) setState(() => _y = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DragTarget<AttachmentDrag>(
      onMove: (d) => _track(d.offset + const Offset(24, 24)),
      onLeave: (_) => _stop(),
      onAcceptWithDetails: (d) {
        final at = _offset;
        _stop();
        if (at == null) return;
        Haptics.light();
        widget.controller.moveAttachment(d.data.id, at);
      },
      builder: (context, _, _) => Stack(
        children: [
          widget.child,
          if (_y != null)
            Positioned(
              left: 0,
              right: 0,
              top: _y! - 1.5,
              child: IgnorePointer(
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(2)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
