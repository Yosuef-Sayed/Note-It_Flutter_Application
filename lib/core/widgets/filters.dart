import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'paper.dart';

/// One choice in a row of filters, with how many items it would show.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.icon,
    this.dot,
    this.opens = false,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final IconData? icon;
  final Color? dot;

  /// Opens a menu instead of filtering right away.
  final bool opens;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = selected ? t.paper : t.ink;
    final style = context.text.labelMedium?.copyWith(color: ink, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Gap.sm),
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? t.ink : t.raised,
              borderRadius: BorderRadius.circular(Radii.pill),
              border: Border.all(color: selected ? t.ink : t.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dot != null) ...[FilterDot(dot!), const SizedBox(width: 6)],
                if (icon != null) ...[
                  Icon(icon, size: 16, color: selected ? t.paper : t.inkSoft),
                  const SizedBox(width: 4),
                ],
                Text(label, style: style),
                if (count != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '($count)',
                    style: style?.copyWith(color: ink.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
                  ),
                ],
                if (opens) Icon(Icons.arrow_drop_down_rounded, size: 20, color: selected ? t.paper : t.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FilterDot extends StatelessWidget {
  const FilterDot(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
