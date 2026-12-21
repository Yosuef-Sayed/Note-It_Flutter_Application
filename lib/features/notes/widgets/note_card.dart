import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/paper.dart';
import '../../../domain/entities/entities.dart';
import '../../../routes/app_routes.dart';
import '../../shared/stores.dart';

/// A note rendered as a sheet of paper with a folded corner.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    this.compact = false,
    this.onLongPress,
    this.list = false,
  });
  final Note note;
  final bool compact;
  final bool list;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final org = Get.find<OrganizationStore>();
    final folder = org.folder(note.folderId);
    final bg = t.noteTint(note.tint);
    final title = note.title.trim();
    final preview = note.plainText.trim();

    return Pressable(
      onTap: () => Get.toNamed(Routes.note, arguments: note.id),
      onLongPress: onLongPress,
      child: ClipPath(
        clipper: _FoldClipper(rtl: context.isRtl),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: Radii.card,
            border: Border.all(
              color: note.tint == 0 ? t.line : Colors.transparent,
            ),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.lg,
                  Gap.lg,
                  Gap.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (note.isPinned) ...[
                          Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: t.accent,
                          ),
                          const SizedBox(width: 4),
                        ],
                        if (note.source == NoteSource.voice ||
                            note.source == NoteSource.ai) ...[
                          Icon(
                            Icons.graphic_eq_rounded,
                            size: 14,
                            color: t.inkSoft,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: AutoDirText(
                            title.isEmpty ? 'untitled'.tr : title,
                            maxLines: 2,
                            style: context.text.titleMedium?.copyWith(
                              color: title.isEmpty ? t.inkFaint : t.ink,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (note.isFavorite)
                          Icon(Icons.star_rounded, size: 16, color: t.warning),
                      ],
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: Gap.sm),
                      Flexible(
                        child: AutoDirText(
                          preview,
                          maxLines: list ? 2 : (compact ? 4 : 6),
                          style: context.text.bodySmall?.copyWith(
                            color: t.inkSoft,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ] else if (!list)
                      const Spacer(),
                    if (!list) const Spacer(),
                    const SizedBox(height: Gap.sm),
                    Row(
                      children: [
                        if (folder != null) ...[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Color(folder.color),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              folder.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelSmall,
                            ),
                          ),
                          const SizedBox(width: Gap.sm),
                        ],
                        Text(
                          Fmt.ago(note.updatedAt),
                          style: context.text.labelSmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PositionedDirectional(
                top: 0,
                end: 0,
                child: CustomPaint(
                  size: const Size(18, 18),
                  painter: _FoldPainter(
                    color: Color.lerp(bg, t.ink, t.isDark ? 0.25 : 0.08)!,
                    rtl: context.isRtl,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FoldClipper extends CustomClipper<Path> {
  const _FoldClipper({required this.rtl});
  final bool rtl;

  @override
  Path getClip(Size size) {
    final path = _ltr(size);
    if (!rtl) return path;
    // Mirror so the fold sits on the trailing (top-left) corner in RTL.
    final m = Matrix4.identity()
      ..translateByDouble(size.width, 0, 0, 1)
      ..scaleByDouble(-1, 1, 1, 1);
    return path.transform(m.storage);
  }

  Path _ltr(Size size) {
    const f = 18.0;
    const r = Radii.lg;
    return Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - f, 0)
      ..lineTo(size.width, f)
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(size.width, size.height, size.width - r, size.height)
      ..lineTo(r, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldReclip(_FoldClipper oldClipper) => oldClipper.rtl != rtl;
}

class _FoldPainter extends CustomPainter {
  _FoldPainter({required this.color, required this.rtl});
  final Color color;
  final bool rtl;
  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(4, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - 4)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FoldPainter o) => o.color != color || o.rtl != rtl;
}
