import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/card_styles.dart';
import '../../core/widgets/color_picker.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../plans/plan.dart';
import '../plans/plan_service.dart';
import 'widgets/note_card.dart';

/// Colour and card edge, tried out on a real card before anything is saved.
/// With a note it dresses that note; without one it sets how all other
/// cards look.
abstract final class AppearanceSheet {
  static Future<void> show([Note? note]) => Dialogs.sheet(_Sheet(note: note));
}

class _Sheet extends StatefulWidget {
  const _Sheet({this.note});
  final Note? note;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  final _settings = Get.find<SettingsService>();
  final _plans = PlanService.to;
  late int _tint = widget.note?.tint ?? 0;
  late int? _color = widget.note?.cardColor;
  late String? _style = widget.note == null ? _settings.cardStyle.value : widget.note!.cardStyle;

  bool get _single => widget.note != null;

  /// The benefit the current choice needs and the plan lacks.
  Perk? get _missing {
    if (_color != null && !_plans.can(Perk.customColor)) return Perk.customColor;
    final s = CardStyle.parse(_style);
    return s == null || s.allowedOn(_plans.plan.value) ? null : s.perk;
  }

  Future<void> _apply() async {
    if (_missing case final p?) {
      await _plans.require(p);
      return;
    }
    Get.back();
    if (!_single) return _settings.setCardStyle(_style);
    final repo = sl<NoteRepository>();
    final fresh = await repo.getNote(widget.note!.id);
    if (fresh == null) return;
    await repo.save(
      fresh.copyWith(
        tint: _tint,
        cardColor: _color,
        clearCardColor: _color == null,
        cardStyle: _style,
        clearCardStyle: _style == null,
      ),
    );
  }

  Future<void> _pickColor() async {
    final t = context.tokens;
    final picked = await ColorPicker.show(
      initial: Color(_color ?? 0xFF7C6CF5),
      preview: (c) => _Preview(
        note: _sample.copyWith(cardColor: c.toARGB32()),
        style: _style,
        tokens: t,
      ),
    );
    if (picked != null && mounted) setState(() => _color = picked.toARGB32());
  }

  Note get _sample {
    final n = widget.note;
    final now = DateTime.now();
    final base = n == null || n.isLocked
        ? Note(
            id: 'sample',
            title: 'edge_sample_title'.tr,
            body: '',
            plainText: 'edge_sample_text'.tr,
            createdAt: now,
            updatedAt: now,
          )
        : n;
    return base.copyWith(tint: _tint, cardColor: _color, clearCardColor: _color == null);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final missing = _missing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text((_single ? 'appearance' : 'note_cards').tr, style: context.text.titleLarge),
          const SizedBox(height: Gap.lg),
          Center(
            child: SizedBox(
              width: 210,
              child: _Preview(note: _sample, style: _style, tokens: t),
            ),
          ),
          if (_single) ...[
            const SizedBox(height: Gap.xl),
            Text('note_color'.tr, style: context.text.labelMedium),
            const SizedBox(height: Gap.sm),
            Wrap(
              spacing: Gap.md,
              runSpacing: Gap.md,
              children: [
                for (var i = 0; i < AppColors.noteTints.length; i++)
                  _Swatch(
                    label: '${'note_color'.tr} ${i + 1}',
                    color: i == 0 ? t.raised : t.noteTint(i),
                    selected: _color == null && _tint == i,
                    icon: i == 0 ? Icons.format_color_reset_outlined : null,
                    onTap: () => setState(() {
                      _tint = i;
                      _color = null;
                    }),
                  ),
                _Swatch(
                  label: 'custom_color'.tr,
                  color: _color == null ? null : AppColors.sheet(Color(_color!), dark: t.isDark),
                  selected: _color != null,
                  icon: Icons.colorize_rounded,
                  onTap: _pickColor,
                ),
              ],
            ),
          ],
          const SizedBox(height: Gap.xl),
          Text('card_edge'.tr, style: context.text.labelMedium),
          const SizedBox(height: Gap.sm),
          _StyleGrid(
            selected: _style,
            allowDefault: _single,
            fill: _single ? t.noteFill(_tint, _color) : t.raised,
            onChanged: (s) => setState(() => _style = s),
          ),
          const SizedBox(height: Gap.xl),
          FilledButton(
            onPressed: _apply,
            child: Text(missing == null ? 'apply'.tr : 'get_plan'.trWith({'plan': 'plan_${missing.from.name}'.tr})),
          ),
          if (missing != null)
            Padding(
              padding: const EdgeInsets.only(top: Gap.sm),
              child: Text(
                'perk_${missing.name}'.tr,
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(color: t.inkSoft),
              ),
            ),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.note, required this.style, required this.tokens});
  final Note note;
  final String? style;
  final NoteItTokens tokens;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      height: 176,
      child: NoteCard(note: note, compact: true, tryStyle: (style,)),
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.label, required this.color, required this.selected, required this.onTap, this.icon});
  final String label;

  /// Null shows the whole rainbow.
  final Color? color;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: () {
          Haptics.light();
          onTap();
        },
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            gradient: color == null
                ? SweepGradient(
                    colors: [for (var h = 0; h <= 360; h += 45) HSLColor.fromAHSL(1, h % 360, 0.8, 0.66).toColor()],
                  )
                : null,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? t.accent : t.line, width: selected ? 3 : 1),
          ),
          child: icon == null ? null : Icon(icon, size: 17, color: color == null ? Colors.white : t.inkSoft),
        ),
      ),
    );
  }
}

class _StyleGrid extends StatelessWidget {
  const _StyleGrid({required this.selected, required this.allowDefault, required this.fill, required this.onChanged});
  final String? selected;
  final bool allowDefault;
  final Color fill;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<SettingsService>();
    final general = settings.cardStyle.value;
    final choices = <(String?, CardStyle?, String)>[
      if (allowDefault) (null, CardStyle.parse(general), 'edge_default'.tr),
      (allowDefault ? CardStyle.plain : null, null, 'edge_none'.tr),
      for (final s in CardStyle.values) (s.name, s, s.labelKey.tr),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / 104).floor().clamp(3, 6);
        final w = (box.maxWidth - Gap.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.md,
          children: [
            for (final (id, style, label) in choices)
              SizedBox(
                width: w,
                child: _StyleTile(
                  label: label,
                  style: style,
                  fill: fill,
                  selected: selected == id || (!allowDefault && id == null && selected == CardStyle.plain),
                  onTap: () => onChanged(id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.label,
    required this.style,
    required this.fill,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final CardStyle? style;
  final Color fill;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final perk = style?.perk;
    return Semantics(
      button: true,
      selected: selected,
      label: perk == null ? label : '$label, ${'plan_${perk.from.name}'.tr}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.light();
          onTap();
        },
        child: Column(
          children: [
            SizedBox(
              height: 88,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NoteSheet(
                    style: style,
                    fill: fill,
                    line: selected ? t.accent : t.line,
                    strokeWidth: selected ? 2.5 : 1,
                  ),
                  if (perk != null)
                    PositionedDirectional(
                      start: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(Radii.pill)),
                        child: Text(
                          'plan_${perk.from.name}'.tr,
                          style: context.text.labelSmall?.copyWith(color: onColor(t.accent), fontSize: 9.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(
                color: selected ? t.accent : t.inkSoft,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
