import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paper.dart';
import '../plans/plan_service.dart';
import '../shared/stores.dart';
import 'home_widget_service.dart';
import 'widget_design.dart';

/// Choosing how the home-screen widgets look, and adding them.
class WidgetsView extends StatefulWidget {
  const WidgetsView({super.key});

  @override
  State<WidgetsView> createState() => _WidgetsViewState();
}

class _WidgetsViewState extends State<WidgetsView> {
  final _service = HomeWidgetService.to;
  final _settings = Get.find<SettingsService>();
  bool _canPin = false;

  @override
  void initState() {
    super.initState();
    _service.canPin().then((v) {
      if (mounted) setState(() => _canPin = v);
    });
  }

  Future<void> _choose(WidgetDesign d) async {
    if (d.perk != null && !await PlanService.to.require(d.perk!)) return;
    await _settings.setWidgetDesign(d.name);
  }

  Future<void> _add(HomeWidgetKind kind) async {
    if (kind.perk != null && !await PlanService.to.require(kind.perk!)) return;
    await _service.pin(kind);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget card(Widget child) => Material(
      color: t.raised,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.card,
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    return Scaffold(
      appBar: AppBar(title: Text('widgets'.tr)),
      body: Obx(() {
        final plans = PlanService.to;
        final accent = plans.accent(_settings.accent.value);
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.huge),
          children: [
            _Preview(
              palette: _service.design.palette(accent, dark: t.isDark),
              titles: _settings.widgetTitles.value,
            ),
            SectionHeader('widget_design'.tr),
            Wrap(
              spacing: Gap.md,
              runSpacing: Gap.md,
              children: [
                for (final d in WidgetDesign.values)
                  _DesignChip(
                    design: d,
                    palette: d.palette(accent, dark: t.isDark),
                    selected: _service.design == d,
                    locked: d.perk != null && !plans.can(d.perk!),
                    onTap: () => _choose(d),
                  ),
              ],
            ),
            const SizedBox(height: Gap.xl),
            card(
              SwitchListTile(
                title: Text('widget_titles'.tr),
                subtitle: Text('widget_titles_desc'.tr),
                value: _settings.widgetTitles.value,
                onChanged: _settings.setWidgetTitles,
              ),
            ),
            SectionHeader('widgets'.tr),
            card(
              Column(
                children: [
                  for (final k in HomeWidgetKind.values)
                    ListTile(
                      leading: Icon(_icon(k)),
                      title: Text('widget_kind_${k.name}'.tr),
                      subtitle: Text('widget_kind_${k.name}_desc'.tr),
                      trailing: switch (k.perk) {
                        final p? when !plans.can(p) => IconButton(
                          icon: const Icon(Icons.lock_outline_rounded),
                          tooltip: 'see_plans'.tr,
                          onPressed: () => plans.require(p),
                        ),
                        _ when _canPin => TextButton(onPressed: () => _add(k), child: Text('widget_add'.tr)),
                        _ => null,
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: Gap.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.touch_app_outlined, size: 20, color: t.inkSoft),
                const SizedBox(width: Gap.md),
                Expanded(child: Text('widget_add_hint'.tr, style: context.text.bodySmall)),
              ],
            ),
          ],
        );
      }),
    );
  }

  static IconData _icon(HomeWidgetKind k) => switch (k) {
    HomeWidgetKind.today => Icons.today_rounded,
    HomeWidgetKind.upcoming => Icons.upcoming_outlined,
    HomeWidgetKind.capture => Icons.mic_none_rounded,
    HomeWidgetKind.progress => Icons.donut_large_rounded,
    HomeWidgetKind.day => Icons.dashboard_outlined,
  };
}

/// The Today widget as it would look now, with the person's own tasks.
class _Preview extends StatelessWidget {
  const _Preview({required this.palette, required this.titles});
  final WidgetPalette palette;
  final bool titles;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final store = Get.find<TaskStore>();
    // Follows the list without the widget file's own delay.
    store.tasks.length;
    store.completionKeys.length;
    final day = (HomeWidgetService.to.data()['days']! as List).first as Map<String, Object?>;
    final items = (day['items']! as List).cast<Map<String, Object?>>().take(3).toList();
    final total = day['total']! as int, open = day['open']! as int;
    final date = store.today.value;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Gap.xl, horizontal: Gap.lg),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        borderRadius: Radii.card,
        // A wallpaper to judge the see-through design on.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8FA3C4), Color(0xFFC9A7B8), Color(0xFFE6C9A1)],
        ),
      ),
      child: AnimatedContainer(
        duration: Motion.fast,
        width: 270,
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(color: p.background, borderRadius: BorderRadius.circular(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  Fmt.number(date.day),
                  style: context.text.headlineMedium?.copyWith(color: p.accent, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(day['weekday']! as String, style: context.text.titleSmall?.copyWith(color: p.ink)),
                      Text(day['summary']! as String, style: context.text.bodySmall?.copyWith(color: p.soft)),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: 32,
                  child: CircularProgressIndicator(
                    value: total == 0 ? 0 : (total - open) / total,
                    strokeWidth: 5,
                    strokeCap: StrokeCap.round,
                    color: p.accent,
                    backgroundColor: p.line,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.md),
                child: Text(
                  'widget_free_body'.tr,
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(color: p.soft),
                ),
              ),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(
                      i['done']! as bool
                          ? Icons.check_circle_rounded
                          : switch (i['kind']) {
                              'event' => Icons.event_rounded,
                              'routine' => Icons.repeat_rounded,
                              _ => Icons.radio_button_unchecked_rounded,
                            },
                      size: 17,
                      color: i['done']! as bool
                          ? p.soft
                          : switch (i['priority']) {
                              3 => p.danger,
                              2 => p.warning,
                              _ => p.accent,
                            },
                    ),
                    const SizedBox(width: Gap.sm),
                    Expanded(
                      child: Text(
                        i['title']! as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: i['done']! as bool ? p.soft : p.ink),
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                    Text(
                      i['when']! as String,
                      style: context.text.labelSmall?.copyWith(color: i['late']! as bool ? p.danger : p.soft),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DesignChip extends StatelessWidget {
  const _DesignChip({
    required this.design,
    required this.palette,
    required this.selected,
    required this.locked,
    required this.onTap,
  });
  final WidgetDesign design;
  final WidgetPalette palette;
  final bool selected, locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? t.accent : t.line, width: selected ? 2.5 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_rounded : (locked ? Icons.lock_outline_rounded : Icons.circle_outlined),
                size: 16,
                color: palette.accent,
              ),
              const SizedBox(width: Gap.sm),
              Text('widget_design_${design.name}'.tr, style: context.text.labelLarge?.copyWith(color: palette.ink)),
            ],
          ),
        ),
      ),
    );
  }
}
