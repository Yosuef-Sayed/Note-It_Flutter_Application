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
import '../attachments/attachment_drag.dart';
import '../attachments/attachment_preview.dart';
import '../attachments/attachment_strip.dart';
import 'note_editor_controller.dart';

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
      return Directionality(
        textDirection: _sideOf(embedContext.node),
        child: _InlineAttachment(controller: controller, attachment: a),
      );
    });
  }

  /// A small picture stands on the side the text around it starts from.
  TextDirection _sideOf(q.Embed node) {
    final doc = controller.quill.document;
    final at = node.documentOffset;
    for (final step in [-1, 1]) {
      var i = at + (step < 0 ? -1 : 2);
      for (var n = 0; n < 6 && i >= 0 && i < doc.length; n++) {
        final line = doc.queryChild(i).node;
        if (line is! q.Line) break;
        final text = line.toPlainText().replaceAll('\uFFFC', '').trim();
        if (detectDirection(text) case final side?) return side;
        i = step < 0 ? line.documentOffset - 1 : line.documentOffset + line.length;
      }
    }
    return Get.locale?.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;
  }
}

class _InlineAttachment extends StatelessWidget {
  const _InlineAttachment({required this.controller, required this.attachment});
  final NoteEditorController controller;
  final Attachment attachment;

  Attachment get a => attachment;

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
            controller.removeFromText(a.id);
          },
        ),
      ],
      onDelete: () => controller.deleteAttachment(a.id),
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
    return DraggableAttachment(
      id: a.id,
      face: a.isImage ? _image(t) : _card(context),
      onTap: () => AttachmentPreview.open(a),
      onMenu: _menu,
      child: face,
    );
  }

  Widget _image(NoteItTokens t) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.md),
    child: AttachmentImage(
      a,
      cacheWidth: 1080,
      otherwise: _card,
      waiting: Container(height: 140, color: t.sunken),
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
          Icon(
            a.isVideo && a.isHere ? Icons.play_circle_fill_rounded : iconForAttachment(a),
            color: t.accent,
            size: 28,
          ),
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

/// Wraps the note text and the free space below it. While an attachment is
/// dragged over it, a line shows between which two lines it will land, also
/// between the lines of one long paragraph.
class AttachmentDropArea extends StatefulWidget {
  const AttachmentDropArea({super.key, required this.controller, required this.child});
  final NoteEditorController controller;
  final Widget child;
  @override
  State<AttachmentDropArea> createState() => _AttachmentDropAreaState();
}

class _AttachmentDropAreaState extends State<AttachmentDropArea> {
  ({double y, int? to})? _spot;
  AttachmentDrag? _over;
  Offset _finger = Offset.zero;
  ScrollPosition? _scroll;

  void _track(AttachmentDrag drag, Offset finger) {
    _over = drag;
    _finger = finger;
    if (_scroll == null) {
      _scroll = Scrollable.maybeOf(context)?.position;
      _scroll?.addListener(_scrolled);
    }
    _look();
  }

  /// The page moved under a finger that stayed where it was.
  void _scrolled() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _over != null) _look();
  });

  void _look() {
    final editor = widget.controller.editorKey.currentState?.renderEditor;
    final box = context.findRenderObject();
    if (editor == null || box is! RenderBox) return;
    final local = editor.globalToLocal(_finger);
    final to = local.dy >= editor.size.height ? null : widget.controller.gapAt(editor, _finger);
    final stays = widget.controller.isAt(_over!.id, to);
    final y = to == null ? editor.size.height : widget.controller.gapY(editor, to);
    final spot = stays ? null : (y: box.globalToLocal(editor.localToGlobal(Offset(0, y))).dy, to: to);
    if (spot == _spot) return;
    if (spot != null) Haptics.tick();
    setState(() => _spot = spot);
  }

  void _stop() {
    _scroll?.removeListener(_scrolled);
    _scroll = null;
    _over = null;
    if (mounted && _spot != null) setState(() => _spot = null);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_scrolled);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DragTarget<AttachmentDrag>(
      onMove: (d) => _track(d.data, d.offset),
      onLeave: (_) => _stop(),
      onAcceptWithDetails: (d) {
        final spot = _spot;
        _stop();
        if (spot == null) return;
        Haptics.light();
        widget.controller.moveAttachment(d.data.id, spot.to);
      },
      builder: (context, _, _) => Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (_spot case final s?)
            Positioned(
              left: -Gap.sm,
              right: -Gap.sm,
              top: s.y - 5,
              child: IgnorePointer(child: _LandingLine(color: t.accent)),
            ),
        ],
      ),
    );
  }
}

/// A line with a dot at both ends.
class _LandingLine extends StatelessWidget {
  const _LandingLine({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    return Row(
      key: const Key('landing-line'),
      children: [
        dot,
        Expanded(child: Container(height: 3, color: color)),
        dot,
      ],
    );
  }
}
