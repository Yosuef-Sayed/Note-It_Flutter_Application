import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/grid_layout.dart';
import '../notes/code/code_languages.dart';
import 'attachment_drag.dart';
import 'attachment_preview.dart';
import 'attachment_strip.dart';

/// A note's attachments on a 4-column snapping grid. Long-press a tile to
/// drag it anywhere, on the grid (others move out of the way) or up between
/// two lines of the note. Drag the corner handle to resize, tap to open.
/// Layout is saved atomically after every change.
class AttachmentBoard extends StatefulWidget {
  const AttachmentBoard({
    super.key,
    required this.owner,
    required this.ownerId,
    this.hidden = const {},
    this.onPlaceInText,
    this.onTakeFromText,
    this.onDelete,
  });
  final AttachmentOwner owner;
  final String ownerId;

  /// Attachments shown elsewhere (placed between lines of the note).
  final Set<String> hidden;
  final void Function(Attachment)? onPlaceInText;

  /// One of [hidden] was dropped here.
  final void Function(String id)? onTakeFromText;
  final Future<void> Function(Attachment)? onDelete;

  static const cols = 4;

  @override
  State<AttachmentBoard> createState() => _AttachmentBoardState();
}

class _AttachmentBoardState extends State<AttachmentBoard> {
  final repo = sl<AttachmentRepository>();

  /// Live preview while dragging/resizing (null = use saved layout).
  Map<String, GridRect>? _preview;

  /// The tile in the air, from here or from the text.
  String? _active;
  GridRect? _startRect;

  Map<String, GridRect> _layoutOf(List<Attachment> list) => GridLayout.normalize([
    for (final a in list)
      (
        a.id,
        a.gridX == null || a.gridY == null ? null : GridRect(a.gridX!, a.gridY!, a.gridW, a.gridH),
        a.gridW,
        a.gridH,
      ),
  ], AttachmentBoard.cols);

  Future<void> _commit(Map<String, GridRect> layout) async {
    await repo.setLayouts({
      for (final e in layout.entries) e.key: (x: e.value.x, y: e.value.y, w: e.value.w, h: e.value.h),
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return StreamBuilder<List<Attachment>>(
      stream: repo.watchFor(widget.owner, widget.ownerId),
      builder: (context, snap) {
        final list = [
          for (final a in snap.data ?? const <Attachment>[])
            if (!widget.hidden.contains(a.id)) a,
        ];
        if (list.isEmpty) return const SizedBox.shrink();
        final byId = {for (final a in list) a.id: a};
        final elsewhere = {
          for (final a in snap.data!)
            if (widget.hidden.contains(a.id)) a.id: a,
        };
        final saved = _layoutOf(list);
        final layout = _preview ?? saved;
        // Persist positions assigned to new/legacy items once.
        if (_preview == null && list.any((a) => a.gridX == null || a.gridY == null)) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _commit(saved));
        }
        return LayoutBuilder(
          builder: (context, box) {
            const gap = Gap.sm;
            final cell = (box.maxWidth - gap * (AttachmentBoard.cols - 1)) / AttachmentBoard.cols;
            final rowH = cell * 0.8;
            final rows = math.max(GridLayout.height(layout), 1);
            final rtl = Directionality.of(context) == TextDirection.rtl;

            Rect rectOf(GridRect r) {
              final w = r.w * cell + (r.w - 1) * gap;
              final h = r.h * rowH + (r.h - 1) * gap;
              final start = r.x * (cell + gap);
              final left = rtl ? box.maxWidth - start - w : start;
              return Rect.fromLTWH(left, r.y * (rowH + gap), w, h);
            }

            GridRect toCell(Offset topLeft, GridRect r) {
              final startPx = rtl ? box.maxWidth - topLeft.dx - (r.w * cell + (r.w - 1) * gap) : topLeft.dx;
              return GridRect((startPx / (cell + gap)).round(), (topLeft.dy / (rowH + gap)).round(), r.w, r.h);
            }

            void hover(DragTargetDetails<AttachmentDrag> d) {
              final id = d.data.id;
              final own = saved[id];
              final from = elsewhere[id];
              if (own == null && from == null) return;
              final size = own ?? GridRect(0, 0, from!.gridW, from.gridH);
              final finger = (context.findRenderObject()! as RenderBox).globalToLocal(d.offset);
              final target = toCell(finger - rectOf(GridRect(0, 0, size.w, size.h)).size.center(Offset.zero), size);
              final next = GridLayout.move(saved, id, target, AttachmentBoard.cols);
              if (id == _active && mapEquals(next, _preview)) return;
              Haptics.tick();
              setState(() {
                _active = id;
                _preview = next;
              });
            }

            Future<void> drop(DragTargetDetails<AttachmentDrag> d) async {
              final next = _preview;
              setState(() => _active = null);
              if (elsewhere.containsKey(d.data.id)) widget.onTakeFromText?.call(d.data.id);
              if (next != null) await _commit(next);
              if (mounted) setState(() => _preview = null);
            }

            return DragTarget<AttachmentDrag>(
              onWillAcceptWithDetails: (d) =>
                  byId.containsKey(d.data.id) || (widget.onTakeFromText != null && elsewhere.containsKey(d.data.id)),
              onMove: hover,
              onLeave: (_) => setState(() {
                _active = null;
                _preview = null;
              }),
              onAcceptWithDetails: drop,
              builder: (context, _, _) => SizedBox(
                height: rows * rowH + (rows - 1) * gap + (_active != null ? rowH + gap : 0),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Where it will land.
                    if (_active != null && layout[_active] != null)
                      Positioned.fromRect(
                        rect: rectOf(layout[_active]!),
                        child: Container(
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            borderRadius: BorderRadius.circular(Radii.md),
                            border: Border.all(color: t.accent, width: 1.5),
                          ),
                        ),
                      ),
                    for (final e in layout.entries)
                      if (byId[e.key] != null)
                        AnimatedPositioned.fromRect(
                          key: ValueKey(e.key),
                          duration: Motion.medium,
                          curve: Motion.stroke,
                          rect: rectOf(e.value),
                          child: _BoardTile(
                            attachment: byId[e.key]!,
                            onMenu: () => AttachmentActions.sheet(
                              byId[e.key]!,
                              extra: [
                                if (widget.onPlaceInText != null)
                                  SheetAction(
                                    icon: Icons.vertical_align_center_rounded,
                                    label: 'place_in_text'.tr,
                                    onTap: () {
                                      Get.back();
                                      widget.onPlaceInText!(byId[e.key]!);
                                    },
                                  ),
                              ],
                              onDelete: widget.onDelete == null ? null : () => widget.onDelete!(byId[e.key]!),
                            ),
                            onResizeStart: () => _startRect = layout[e.key],
                            onResize: (delta) {
                              final r = layout[e.key]!;
                              final s = _startRect ?? r;
                              final dx = rtl ? -delta.dx : delta.dx;
                              final w = (s.w + (dx / (cell + gap)).round()).clamp(1, AttachmentBoard.cols);
                              final h = (s.h + (delta.dy / (rowH + gap)).round()).clamp(1, GridLayout.maxH);
                              if (w != r.w || h != r.h) {
                                Haptics.tick();
                                setState(
                                  () => _preview = GridLayout.move(
                                    saved,
                                    e.key,
                                    GridRect(s.x, s.y, w, h),
                                    AttachmentBoard.cols,
                                  ),
                                );
                              }
                            },
                            onResizeEnd: () async {
                              final final_ = _preview;
                              _startRect = null;
                              if (final_ != null) await _commit(final_);
                              if (mounted) setState(() => _preview = null);
                            },
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _BoardTile extends StatefulWidget {
  const _BoardTile({
    required this.attachment,
    required this.onMenu,
    required this.onResizeStart,
    required this.onResize,
    required this.onResizeEnd,
  });
  final Attachment attachment;
  final VoidCallback onResizeStart;

  /// Pressed and released without moving.
  final VoidCallback onMenu;
  final void Function(Offset totalDelta) onResize;
  final VoidCallback onResizeEnd;

  @override
  State<_BoardTile> createState() => _BoardTileState();
}

class _BoardTileState extends State<_BoardTile> {
  Offset _resize = Offset.zero;
  bool _resizing = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = widget.attachment;
    Widget face({bool lifted = false}) => Container(
      decoration: BoxDecoration(
        color: t.sunken,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: lifted || _resizing ? t.accent : t.line, width: lifted ? 1.5 : 1),
        boxShadow: lifted ? t.softShadow : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: _TileFace(attachment: a),
    );
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        DraggableAttachment(
          id: a.id,
          face: SizedBox(width: 150, height: 100, child: face(lifted: true)),
          onTap: () => AttachmentPreview.open(a),
          onMenu: widget.onMenu,
          child: face(),
        ),
        // Resize handle (bottom-end corner).
        PositionedDirectional(
          end: -6,
          bottom: -6,
          child: Semantics(
            label: 'resize'.tr,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                widget.onResizeStart();
                setState(() {
                  _resizing = true;
                  _resize = Offset.zero;
                });
              },
              onPanUpdate: (d) {
                _resize += d.delta;
                widget.onResize(_resize);
              },
              onPanEnd: (_) {
                setState(() => _resizing = false);
                widget.onResizeEnd();
              },
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _resizing ? t.accent : t.raised,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.accent, width: 1.5),
                  ),
                  child: Icon(Icons.open_in_full_rounded, size: 12, color: _resizing ? Colors.white : t.accent),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What a tile shows: image thumbnail, code excerpt, or a typed file card.
class _TileFace extends StatelessWidget {
  const _TileFace({required this.attachment});
  final Attachment attachment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = attachment;
    final repo = sl<AttachmentRepository>();
    if (a.isImage) {
      return AttachmentImage(a, cacheWidth: 600, otherwise: _card);
    }
    final lang = languageForExtension(p.extension(a.fileName));
    if (a.isHere && lang != null && lang.id != 'plaintext' && a.sizeBytes < 512 * 1024) {
      return FutureBuilder<String>(
        future: repo
            .absolutePath(a)
            .then((path) => File(path).openRead(0, 1200).fold<List<int>>([], (x, y) => x..addAll(y)))
            .then((b) => String.fromCharCodes(b.where((c) => c == 10 || (c >= 32 && c < 127)))),
        builder: (context, s) => Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(Gap.sm),
              child: Text(
                s.data ?? '',
                overflow: TextOverflow.fade,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontFamily: kCodeFont, fontSize: 9, height: 1.35, color: t.inkSoft),
              ),
            ),
            PositionedDirectional(
              start: Gap.xs,
              bottom: Gap.xs,
              child: _badge(context, lang.label, Icons.code_rounded),
            ),
          ],
        ),
      );
    }
    return _card(context);
  }

  Widget _badge(BuildContext context, String label, IconData icon) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.sm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: t.accent),
          const SizedBox(width: 3),
          Text(label, style: context.text.labelSmall?.copyWith(fontSize: 10)),
        ],
      ),
    );
  }

  Widget _card(BuildContext context) {
    final t = context.tokens;
    final a = attachment;
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = box.maxHeight > 90 && box.maxWidth > 90;
        return Padding(
          padding: const EdgeInsets.all(Gap.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                a.isVideo ? Icons.play_circle_fill_rounded : iconForMime(a.mimeType),
                color: t.accent,
                size: roomy ? 30 : 22,
              ),
              const Spacer(),
              Text(
                a.fileName,
                maxLines: roomy ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(color: t.ink),
              ),
              if (roomy) Text(Fmt.bytes(a.sizeBytes), style: context.text.labelSmall?.copyWith(fontSize: 10)),
            ],
          ),
        );
      },
    );
  }
}
