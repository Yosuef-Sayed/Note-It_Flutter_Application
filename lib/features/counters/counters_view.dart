import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/ink_icons.dart';
import '../../core/widgets/paper.dart';
import '../../data/repositories/counter_repository.dart';

/// Curated icons (kept const so icon tree-shaking still works).
const counterIcons = <String, IconData>{
  'touch_app': Icons.touch_app_rounded,
  'mosque': Icons.mosque_rounded,
  'auto_awesome': Icons.auto_awesome_rounded,
  'favorite': Icons.favorite_rounded,
  'self_improvement': Icons.self_improvement_rounded,
  'fitness_center': Icons.fitness_center_rounded,
  'directions_run': Icons.directions_run_rounded,
  'water_drop': Icons.water_drop_rounded,
  'menu_book': Icons.menu_book_rounded,
  'school': Icons.school_rounded,
  'spa': Icons.spa_rounded,
  'star': Icons.star_rounded,
  'nights_stay': Icons.nights_stay_rounded,
  'wb_sunny': Icons.wb_sunny_rounded,
  'local_cafe': Icons.local_cafe_rounded,
  'check': Icons.check_circle_rounded,
};

IconData counterIcon(String key) => counterIcons[key] ?? Icons.touch_app_rounded;

class CountersView extends StatelessWidget {
  const CountersView({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = sl<CounterRepository>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('counters'.tr)),
      floatingActionButton: AboveToast(
        child: FloatingActionButton.extended(
          onPressed: () => CounterEditor.show(),
          backgroundColor: t.ink,
          foregroundColor: t.paper,
          icon: const Icon(Icons.add_rounded),
          label: Text('new_counter'.tr),
        ),
      ),
      body: DotGrid(
        child: StreamBuilder<List<Counter>>(
          stream: repo.watchAll(),
          builder: (context, snap) {
            final list = snap.data ?? const <Counter>[];
            if (snap.hasData && list.isEmpty) {
              return EmptyState(
                illustration: Illustration.counter,
                title: 'counters_empty_title'.tr,
                body: 'counters_empty_body'.tr,
                action: Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (name, icon, target) in [
                      ('سبحان الله', 'mosque', 33),
                      ('counter_example_water'.tr, 'water_drop', 8),
                      ('counter_example_pushups'.tr, 'fitness_center', 50),
                    ])
                      ActionChip(
                        avatar: Icon(counterIcon(icon), size: 18),
                        label: Text(name),
                        onPressed: () => repo.create(
                          name: name,
                          icon: icon,
                          target: target,
                          color: AppColors.labelColors[name.length % AppColors.labelColors.length].toARGB32(),
                        ),
                      ),
                  ],
                ),
              );
            }
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 120),
                  sliver: SliverDragReorder<Counter>(
                    items: list,
                    idOf: (c) => c.id,
                    spacing: Gap.md,
                    itemBuilder: (_, c) => _CounterCard(counter: c),
                    onMenu: CounterActions.sheet,
                    onMove: (c, above, below) => repo.moveBetween(c.id, above: above?.id, below: below?.id),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<void> _bump(Counter c, int delta) async {
  final r = await sl<CounterRepository>().add(c.id, delta);
  if (r.reachedTarget) {
    Haptics.celebrate();
    Toast.success('counter_target_reached'.trWith({'name': c.name}));
  } else {
    delta > 0 ? Haptics.tick() : Haptics.light();
  }
}

/// Counter options, shared by its screen's menu and long-press in the list.
abstract final class CounterActions {
  static const items = <(String, IconData, String, bool)>[
    ('edit', Icons.edit_outlined, 'edit', false),
    ('reset', Icons.restart_alt_rounded, 'reset', false),
    ('delete', Icons.delete_outline_rounded, 'delete', true),
  ];

  static Future<void> sheet(Counter c) => Dialogs.sheet(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(counterIcon(c.icon), color: Color(c.color)),
            title: AutoDirText(c.name, maxLines: 1, style: context.text.titleLarge),
          ),
          for (final (id, icon, label, danger) in items)
            SheetAction(
              icon: icon,
              label: label.tr,
              danger: danger,
              onTap: () {
                Get.back();
                run(id, c);
              },
            ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );

  static Future<void> run(String action, Counter c, {bool onDetail = false}) async {
    final repo = sl<CounterRepository>();
    switch (action) {
      case 'edit':
        await CounterEditor.show(counter: c);
      case 'reset':
        // No confirmation: the reset can be undone right away.
        await repo.reset(c.id);
        Haptics.medium();
        Toast.show('counter_reset_done'.tr, actionLabel: 'undo'.tr, onAction: () => repo.undo(c.id));
      case 'delete':
        if (!await Dialogs.confirm(title: 'delete'.tr, message: 'counter_delete_confirm'.tr, destructive: true)) return;
        await repo.delete(c.id);
        if (onDetail) Get.back();
    }
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({required this.counter});
  final Counter counter;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = counter;
    final color = Color(c.color);
    return MarginCard(
      railColor: color,
      onTap: () => Get.to(() => CounterFocusView(id: c.id), transition: Transition.cupertino),
      padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.sm, Gap.md),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (c.hasTarget)
                  CircularProgressIndicator(value: c.progress, strokeWidth: 4, color: color, backgroundColor: t.sunken),
                Icon(c.isComplete ? Icons.check_rounded : counterIcon(c.icon), color: color),
              ],
            ),
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoDirText(c.name, maxLines: 1, style: context.text.titleMedium),
                Text(
                  c.hasTarget
                      ? 'n_of_m'.trWith({'n': Fmt.number(c.count), 'm': Fmt.number(c.target!)})
                      : Fmt.number(c.count),
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'decrement'.tr,
            onPressed: c.count == 0 ? null : () => _bump(c, -c.step),
            icon: const Icon(Icons.remove_rounded),
          ),
          Semantics(
            label: 'increment'.tr,
            child: Pressable(
              onTap: () => _bump(c, c.step),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(Icons.add_rounded, color: onColor(color), size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Distraction-free counting: the whole lower half is one big tap target.
class CounterFocusView extends StatefulWidget {
  const CounterFocusView({super.key, required this.id});
  final String id;
  @override
  State<CounterFocusView> createState() => _CounterFocusViewState();
}

class _CounterFocusViewState extends State<CounterFocusView> with SingleTickerProviderStateMixin {
  final repo = sl<CounterRepository>();
  late final _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 120));

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return StreamBuilder<Counter?>(
      stream: repo.watch(widget.id),
      builder: (context, snap) {
        final c = snap.data;
        if (c == null) return Scaffold(appBar: AppBar());
        final color = Color(c.color);
        return Scaffold(
          appBar: AppBar(
            title: AutoDirText(c.name, maxLines: 1),
            actions: [
              IconButton(
                tooltip: 'undo'.tr,
                onPressed: () async {
                  if (await repo.undo(c.id)) Haptics.light();
                },
                icon: const Icon(InkIcons.undo),
              ),
              PopupMenuButton<String>(
                onSelected: (v) => CounterActions.run(v, c, onDetail: true),
                itemBuilder: (_) => [
                  for (final (id, icon, label, danger) in CounterActions.items)
                    PopupMenuItem(
                      value: id,
                      child: ListTile(
                        leading: Icon(icon, color: danger ? t.danger : null),
                        title: Text(label.tr),
                      ),
                    ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (c.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                    child: AutoDirText(c.description, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
                  ),
                const SizedBox(height: Gap.lg),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: c.progress),
                  duration: Motion.medium,
                  builder: (context, p, _) => SizedBox.square(
                    dimension: 190,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: c.hasTarget ? p : 0,
                            strokeWidth: 10,
                            strokeCap: StrokeCap.round,
                            color: color,
                            backgroundColor: t.sunken,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedSwitcher(
                              duration: Motion.fast,
                              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                              child: Text(
                                Fmt.number(c.count),
                                key: ValueKey(c.count),
                                style: context.text.displayMedium?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (c.hasTarget) Text('/ ${Fmt.number(c.target!)}', style: context.text.titleMedium),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Gap.md),
                FutureBuilder<List<int>>(
                  future: repo.daily(c.id),
                  builder: (context, s) {
                    final d = s.data ?? List.filled(7, 0);
                    final max = math.max(1, d.reduce(math.max));
                    return SizedBox(
                      height: 36,
                      width: 200,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < d.length; i++)
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                height: 4 + 30 * d[i] / max,
                                decoration: BoxDecoration(
                                  color: i == d.length - 1 ? color : color.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                Text('counter_last_7'.tr, style: context.text.labelSmall),
                const SizedBox(height: Gap.lg),
                // One-handed tap zone.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
                    child: Semantics(
                      button: true,
                      label: 'counter_tap'.trWith({'step': c.step}),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => _press.forward(),
                        onTapCancel: () => _press.reverse(),
                        onTapUp: (_) {
                          _press.reverse();
                          _bump(c, c.step);
                        },
                        child: AnimatedBuilder(
                          animation: _press,
                          builder: (context, child) => Transform.scale(scale: 1 - 0.03 * _press.value, child: child),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [color, Color.lerp(color, Colors.black, 0.2)!],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: BorderRadius.circular(Radii.xl),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  c.isComplete ? Icons.check_rounded : counterIcon(c.icon),
                                  size: 64,
                                  color: onColor(color),
                                ),
                                const SizedBox(height: Gap.sm),
                                Text(
                                  c.step == 1 ? 'tap_to_count'.tr : '+${c.step}',
                                  style: context.text.titleLarge?.copyWith(color: onColor(color)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: c.count == 0 ? null : () => _bump(c, -c.step),
                          icon: const Icon(Icons.remove_rounded),
                          label: Text('-${c.step}'),
                        ),
                      ),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: c.count == 0 ? null : () => CounterActions.run('reset', c),
                          icon: const Icon(Icons.restart_alt_rounded),
                          label: Text('reset'.tr),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

abstract final class CounterEditor {
  static Future<void> show({Counter? counter}) async {
    final repo = sl<CounterRepository>();
    final field = RequiredText(TextEditingController(text: counter?.name ?? ''));
    final name = field.controller;
    final desc = TextEditingController(text: counter?.description ?? '');
    final target = TextEditingController(text: counter?.target?.toString() ?? '');
    final step = TextEditingController(text: '${counter?.step ?? 1}');
    final icon = (counter?.icon ?? 'touch_app').obs;
    final color = (counter?.color ?? AppColors.labelColors.first.toARGB32()).obs;

    await Dialogs.sheet(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(counter == null ? 'new_counter'.tr : 'edit_counter'.tr, style: context.text.titleLarge),
              const SizedBox(height: Gap.md),
              Obx(
                () => TextField(
                  controller: name,
                  focusNode: field.focus,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: 'counter_name'.tr, errorText: field.error.value),
                ),
              ),
              TextField(
                controller: desc,
                maxLines: 2,
                decoration: InputDecoration(labelText: 'description'.tr),
              ),
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: target,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: 'counter_target'.tr, hintText: 'optional'.tr),
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: TextField(
                      controller: step,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: 'counter_step'.tr),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.lg),
              Text('icon'.tr, style: context.text.labelMedium),
              const SizedBox(height: Gap.sm),
              Obx(
                () => Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final e in counterIcons.entries)
                      ChoiceChip(
                        label: Icon(e.value, size: 20),
                        selected: icon.value == e.key,
                        showCheckmark: false,
                        onSelected: (_) => icon.value = e.key,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.lg),
              Text('color'.tr, style: context.text.labelMedium),
              const SizedBox(height: Gap.sm),
              Obx(
                () => Wrap(
                  spacing: Gap.md,
                  runSpacing: Gap.md,
                  children: [
                    for (final c in AppColors.labelColors)
                      GestureDetector(
                        onTap: () => color.value = c.toARGB32(),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: c,
                          child: color.value == c.toARGB32()
                              ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.xl),
              FilledButton(
                onPressed: () async {
                  if (!field.check()) return;
                  final tgt = int.tryParse(target.text.trim());
                  final st = (int.tryParse(step.text.trim()) ?? 1).clamp(1, 10000);
                  if (counter == null) {
                    await repo.create(
                      name: name.text,
                      description: desc.text,
                      icon: icon.value,
                      color: color.value,
                      target: tgt,
                      step: st,
                    );
                  } else {
                    await repo.save(
                      counter.copyWith(
                        name: name.text,
                        description: desc.text,
                        icon: icon.value,
                        color: color.value,
                        target: tgt,
                        clearTarget: tgt == null || tgt <= 0,
                        step: st,
                      ),
                    );
                  }
                  Get.back();
                },
                child: Text('save'.tr),
              ),
            ],
          ),
        ),
      ),
      onDisposed: () {
        field.dispose();
        for (final c in [desc, target, step]) {
          c.dispose();
        }
      },
    );
  }
}
