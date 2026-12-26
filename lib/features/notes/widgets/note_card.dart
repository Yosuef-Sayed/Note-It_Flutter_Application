import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/card_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/card_edge.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/paper.dart';
import '../../../core/services/settings_service.dart';
import '../../../domain/entities/entities.dart';
import '../../plans/plan_service.dart';
import '../../shared/stores.dart';
import '../code/code_languages.dart';
import '../note_actions.dart';

/// A note rendered as a sheet of paper with a folded corner.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    this.compact = false,
    this.onLongPress,
    this.list = false,
    this.tryStyle,
  });
  final Note note;
  final bool compact;
  final bool list;
  final VoidCallback? onLongPress;

  /// Shows a style on trial, whatever the plan or the saved choice.
  final (String?,)? tryStyle;

  @override
  Widget build(BuildContext context) => Obx(() {
    final plans = PlanService.to, general = Get.find<SettingsService>().cardStyle.value;
    final style = switch (tryStyle) {
      (final id,) => CardStyle.parse(id ?? general),
      null => CardStyle.resolve(note.cardStyle, general, plans.plan.value),
    };
    return _build(context, style, tryStyle == null ? plans.cardColor(note.cardColor) : note.cardColor);
  });

  Widget _build(BuildContext context, CardStyle? style, int? color) {
    final t = context.tokens;
    final org = Get.find<OrganizationStore>();
    final folder = org.folder(note.folderId);
    final code = note.isCode && !note.isSealed;
    final bg = code ? (t.isDark ? const Color(0xFF16181F) : const Color(0xFFF3F4FA)) : t.noteFill(note.tint, color);
    final edged = style != null;
    final locked = note.isSealed;
    final title = locked ? 'locked_note'.tr : note.title.trim();
    final preview = note.plainText.trim();
    final Widget previewText = code
        ? _CodePreview(note.plainText, lines: list ? 3 : (edged ? 3 : (compact ? 4 : 7)))
        : AutoDirText(
            preview,
            // The texture gets the lower part; text stays above it.
            maxLines: list ? 2 : (edged ? 3 : (compact ? 4 : 6)),
            style: context.text.bodySmall?.copyWith(color: t.inkSoft, height: 1.5),
          );

    return Pressable(
      onTap: () => NoteActions.open(note),
      onLongPress: onLongPress,
      child: NoteSheet(
        style: style,
        fill: bg,
        line: (note.tint == 0 && color == null) || code ? t.line : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (note.isLocked) ...[
                    Icon(Icons.lock_rounded, size: 14, color: t.inkSoft),
                    const SizedBox(width: 4),
                  ],
                  if (note.isPinned) ...[
                    Icon(Icons.push_pin_rounded, size: 14, color: t.accent),
                    const SizedBox(width: 4),
                  ],
                  if (note.source == NoteSource.voice || note.source == NoteSource.ai) ...[
                    Icon(Icons.graphic_eq_rounded, size: 14, color: t.inkSoft),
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
                  if (note.isFavorite) Icon(Icons.star_rounded, size: 16, color: t.warning),
                ],
              ),
              if (code) ...[const SizedBox(height: 6), _LanguageBadge(note.codeLanguage)],
              if (preview.isNotEmpty) ...[
                const SizedBox(height: Gap.sm),
                // Lists give cards unbounded height, where flex children
                // are illegal; only fixed-height grid cells may flex.
                if (list) previewText else Expanded(child: previewText),
              ] else if (!list)
                const Spacer(),
              const SizedBox(height: Gap.sm),
              Row(
                children: [
                  if (folder != null) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: Color(folder.color), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall?.copyWith(color: edged ? t.ink : null),
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                  ],
                  Text(Fmt.ago(note.updatedAt), style: context.text.labelSmall?.copyWith(color: edged ? t.ink : null)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The paper of a note card, with its textured edge.
class NoteSheet extends StatelessWidget {
  const NoteSheet({super.key, required this.fill, this.style, this.line, this.strokeWidth = 1, this.child});
  final Color fill;
  final CardStyle? style;
  final Color? line;
  final double strokeWidth;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, rtl = context.isRtl;
    return CardEdgeTicker(
      style: style,
      builder: (context, repaint, seconds) {
        // The folded sheet is painted, not clipped: a path clip per card made
        // scrolling noticeably slower and nothing here draws outside the shape.
        final paint = CustomPaint(
          painter: _SheetPainter(
            fill: fill,
            line: line,
            strokeWidth: strokeWidth,
            fold: Color.lerp(fill, t.ink, t.isDark ? 0.25 : 0.08)!,
            rtl: rtl,
            style: style,
            ink: t.ink.withValues(alpha: t.isDark ? 0.42 : 0.30),
            seconds: seconds,
            repaint: repaint,
          ),
          size: Size.infinite,
          child: style?.motion == null || style!.motion == EdgeMotion.still ? child : null,
        );
        if (style == null || style!.motion == EdgeMotion.still || child == null) return paint;
        // Moving paper is its own layer, so the text on it isn't redrawn.
        return Stack(
          children: [
            Positioned.fill(child: RepaintBoundary(child: paint)),
            child!,
          ],
        );
      },
    );
  }
}

/// A sheet of paper with a folded corner on the trailing side.
class _SheetPainter extends CustomPainter {
  _SheetPainter({
    required this.fill,
    required this.line,
    required this.fold,
    required this.rtl,
    required this.style,
    required this.ink,
    required this.seconds,
    this.strokeWidth = 1,
    super.repaint,
  });
  final CardStyle? style;
  final Color ink;
  final double Function() seconds;
  final double strokeWidth;
  final Color fill;
  final Color? line;
  final Color fold;
  final bool rtl;

  static const _f = 18.0;
  static const _r = Radii.lg;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final w = size.width, h = size.height;
    final sheet = Path()
      ..moveTo(_r, 0)
      ..lineTo(w - _f, 0)
      ..lineTo(w, _f)
      ..lineTo(w, h - _r)
      ..quadraticBezierTo(w, h, w - _r, h)
      ..lineTo(_r, h)
      ..quadraticBezierTo(0, h, 0, h - _r)
      ..lineTo(0, _r)
      ..quadraticBezierTo(0, 0, _r, 0)
      ..close();
    canvas.drawPath(sheet, Paint()..color = fill);
    if (style case final s?) paintCardEdge(canvas, sheet, size, s, ink, seconds: seconds());
    canvas.drawPath(
      Path()
        ..moveTo(w - _f, 0)
        ..lineTo(w, _f)
        ..lineTo(w - _f + 4, _f)
        ..quadraticBezierTo(w - _f, _f, w - _f, _f - 4)
        ..close(),
      Paint()..color = fold,
    );
    if (line != null) {
      canvas.drawPath(
        sheet,
        Paint()
          ..color = line!
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_SheetPainter o) =>
      o.fill != fill ||
      o.line != line ||
      o.fold != fold ||
      o.rtl != rtl ||
      o.style != style ||
      o.ink != ink ||
      o.strokeWidth != strokeWidth;
}

/// Language chip with the coloured dot developers know from code hosts.
class _LanguageBadge extends StatelessWidget {
  const _LanguageBadge(this.id);
  final String? id;

  static const _dots = {
    'python': 0xFF3572A5,
    'dart': 0xFF00B4AB,
    'c': 0xFF8E8E8E,
    'cpp': 0xFFF34B7D,
    'java': 0xFFB07219,
    'csharp': 0xFF178600,
    'javascript': 0xFFF1E05A,
    'typescript': 0xFF3178C6,
    'html': 0xFFE34C26,
    'css': 0xFF8A63D2,
    'json': 0xFFB9A46B,
    'sql': 0xFFE38C00,
    'kotlin': 0xFFA97BFF,
    'swift': 0xFFF05138,
    'go': 0xFF00ADD8,
    'rust': 0xFFDEA584,
    'php': 0xFF6A7BC0,
    'bash': 0xFF89E051,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: Color(_dots[id] ?? 0xFF8B8FA3), shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            id == null ? 'code'.tr : languageById(id).label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelSmall?.copyWith(color: t.inkSoft, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// First lines of a file with a line-number gutter. Always left-to-right.
class _CodePreview extends StatelessWidget {
  const _CodePreview(this.code, {required this.lines});
  final String code;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rows = code.split('\n').take(lines).toList();
    final style = TextStyle(fontFamily: 'monospace', fontSize: 10.5, height: 1.5, color: t.inkSoft);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [for (var i = 1; i <= rows.length; i++) '$i'].join('\n'),
            textAlign: TextAlign.right,
            maxLines: lines,
            style: style.copyWith(color: t.inkFaint.withValues(alpha: 0.7)),
          ),
          Container(
            width: 1,
            height: rows.length * 15.0,
            margin: const EdgeInsets.symmetric(horizontal: 7),
            color: t.line,
          ),
          Expanded(
            child: Text(
              [for (final r in rows) r.length > 60 ? r.substring(0, 60) : r].join('\n'),
              softWrap: false,
              maxLines: lines,
              overflow: TextOverflow.clip,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
