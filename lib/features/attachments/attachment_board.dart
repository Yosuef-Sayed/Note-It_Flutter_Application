import 'dart:io';
import 'dart:math' as math;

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
import 'attachment_preview.dart';
import 'attachment_strip.dart';

/// A note's attachments on a 4-column snapping grid. Long-press a tile to
/// drag it anywhere (others move out of the way), drag the corner handle to
/// resize, tap to open. Layout is saved atomically after every change.
class AttachmentBoard extends StatefulWidget {
  const AttachmentBoard({
    super.key,
    required this.owner,
    required this.ownerId,
    this.hidden = const {},
    this.onPlaceInText,
    this.onDelete,
  });
  final AttachmentOwner owner;
  final String ownerId;

  /// Attachments shown elsewhere (placed between lines of the note).
  final Set<String> hidden;
  final void Function(Attachment)? onPlaceInText;
  final Future<void> Function(Attachment)? onDelete;

  static const cols = 4;

  @override
  State<AttachmentBoard> createState() => _AttachmentBoardState();
}

class _AttachmentBoardState extends State<AttachmentBoard> {
  final repo = sl<AttachmentRepository>();

  /// Live preview while dragging/resizing (null = use saved layout).
  Map<String, GridRect>? _preview;
  String? _active;
  Offset _dragOrigin = Offset.zero;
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

            return SizedBox(
              height: rows * rowH + (rows - 1) * gap + (_active != null ? rowH + gap : 0),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Snap target ghost while dragging.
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
                        duration: e.key == _active ? Duration.zero : Motion.medium,
                        curve: Motion.stroke,
                        rect: e.key == _active && _dragRect != null ? _dragRect! : rectOf(e.value),
                        child: _BoardTile(
                          attachment: byId[e.key]!,
                          lifted: e.key == _active,
                          onLongPressStart: (d) {
                            Haptics.medium();
                            setState(() {
                              _active = e.key;
                              _startRect = e.value;
                              _dragOrigin = d.globalPosition;
                              _dragRect = rectOf(e.value);
                              _preview = layout;
                            });
                          },
                          onLongPressMove: (d) {
                            final start = rectOf(_startRect!);
                            final moved = start.shift(d.globalPosition - _dragOrigin);
                            final target = toCell(moved.topLeft, _startRect!);
                            setState(() {
                              _dragRect = moved;
                              final next = GridLayout.move(saved, e.key, target, AttachmentBoard.cols);
                              if (next[e.key] != _preview?[e.key]) Haptics.tick();
                              _preview = next;
                            });
                          },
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
                          onLongPressEnd: () async {
                            final final_ = _preview;
                            setState(() {
                              _active = null;
                              _dragRect = null;
                              _startRect = null;
                            });
                            if (final_ != null) await _commit(final_);
                            if (mounted) setState(() => _preview = null);
                          },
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
            );
          },
        );
      },
    );
  }

  Rect? _dragRect;
}

class _BoardTile extends StatefulWidget {
  const _BoardTile({
    required this.attachment,
    required this.lifted,
    required this.onLongPressStart,
    required this.onLongPressMove,
    required this.onLongPressEnd,
    required this.onMenu,
    required this.onResizeStart,
    required this.onResize,
    required this.onResizeEnd,
  });
  final Attachment attachment;
  final VoidCallback onResizeStart;
  final bool lifted;
  final void Function(LongPressStartDetails) onLongPressStart;
  final void Function(LongPressMoveUpdateDetails) onLongPressMove;
  final VoidCallback onLongPressEnd;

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
  double _travel = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = widget.attachment;
    return AnimatedScale(
      scale: widget.lifted ? 1.04 : 1,
      duration: Motion.fast,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: () => AttachmentPreview.open(a),
            onLongPressStart: (d) {
              _travel = 0;
              widget.onLongPressStart(d);
            },
            onLongPressMoveUpdate: (d) {
              _travel = math.max(_travel, d.localOffsetFromOrigin.distance);
              // Small finger tremble isn't a drag.
              if (_travel > 12) widget.onLongPressMove(d);
            },
            onLongPressEnd: (_) {
              widget.onLongPressEnd();
              if (_travel <= 12) widget.onMenu();
            },
            onLongPressCancel: widget.onLongPressEnd,
            child: Container(
              decoration: BoxDecoration(
                color: t.sunken,
                borderRadius: BorderRadius.circular(Radii.md),
                border: Border.all(
                  color: widget.lifted || _resizing ? t.accent : t.line,
                  width: widget.lifted ? 1.5 : 1,
                ),
                boxShadow: widget.lifted ? t.softShadow : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: _TileFace(attachment: a),
            ),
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
      ),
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
      return FutureBuilder<String>(
        future: repo.absolutePath(a),
        builder: (_, s) => s.hasData
            ? Image.file(File(s.data!), fit: BoxFit.cover, cacheWidth: 600, errorBuilder: (_, _, _) => _card(context))
            : const SizedBox.shrink(),
      );
    }
    final lang = languageForExtension(p.extension(a.fileName));
    if (lang != null && lang.id != 'plaintext' && a.sizeBytes < 512 * 1024) {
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
                style: TextStyle(fontFamily: 'monospace', fontSize: 9, height: 1.35, color: t.inkSoft),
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
