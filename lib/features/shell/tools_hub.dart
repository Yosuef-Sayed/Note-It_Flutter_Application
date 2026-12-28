import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../privacy/vault_service.dart';

class _Tool {
  const _Tool(this.icon, this.label, this.route, {this.args, this.color});
  final IconData icon;
  final String label;
  final String route;
  final Object? args;
  final Color? color;
}

/// The central feature hub: every tool grouped by purpose, reachable from
/// the header of every tab. Settings sits at the top so it's always one tap
/// away.
abstract final class ToolsHub {
  static Future<void> open() => Dialogs.sheet(const _HubBody());
}

class _HubBody extends StatelessWidget {
  const _HubBody();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final groups = <(String, List<_Tool>)>[
      (
        'hub_focus'.tr,
        [
          _Tool(Icons.style_rounded, 'flashcards'.tr, Routes.flashcards, color: const Color(0xFF6E5BF5)),
          _Tool(Icons.timer_outlined, 'pomodoro'.tr, Routes.pomodoro, color: const Color(0xFFFF6B4A)),
          _Tool(Icons.touch_app_rounded, 'counters'.tr, Routes.counters, color: const Color(0xFF14A896)),
          _Tool(Icons.document_scanner_outlined, 'scanner'.tr, Routes.scan, color: const Color(0xFF3B82F6)),
        ],
      ),
      (
        'hub_time'.tr,
        [
          _Tool(Icons.schedule_rounded, 'clock'.tr, Routes.clock, args: 0, color: const Color(0xFF3B82F6)),
          _Tool(Icons.alarm_rounded, 'alarms'.tr, Routes.clock, args: 1, color: const Color(0xFFF2A516)),
          _Tool(Icons.hourglass_bottom_rounded, 'timer'.tr, Routes.clock, args: 2, color: const Color(0xFFEF4F8B)),
          _Tool(Icons.av_timer_rounded, 'stopwatch'.tr, Routes.clock, args: 3, color: const Color(0xFF64748B)),
        ],
      ),
      (
        'hub_plan'.tr,
        [
          _Tool(Icons.grid_view_rounded, 'priority_matrix'.tr, Routes.matrix, color: const Color(0xFFE5484D)),
          _Tool(Icons.repeat_rounded, 'routines'.tr, Routes.routines, color: const Color(0xFF14A896)),
          _Tool(Icons.notifications_active_outlined, 'reminders'.tr, Routes.reminders, color: const Color(0xFFF2A516)),
        ],
      ),
      (
        'hub_library'.tr,
        [
          if (VaultService.to.showsUp) _Tool(Icons.lock_outline_rounded, 'private_space'.tr, Routes.privateSpace),
          _Tool(Icons.archive_outlined, 'archive'.tr, Routes.archive),
          _Tool(Icons.delete_outline_rounded, 'trash'.tr, Routes.trash),
          _Tool(Icons.folder_outlined, 'organize'.tr, Routes.organize),
          _Tool(Icons.attach_file_rounded, 'files'.tr, Routes.files),
          _Tool(Icons.graphic_eq_rounded, 'captures'.tr, Routes.captures),
        ],
      ),
      (
        'hub_system'.tr,
        [
          _Tool(Icons.memory_rounded, 'models_title'.tr, Routes.models),
          _Tool(Icons.save_alt_rounded, 'backup_restore'.tr, Routes.backup),
          _Tool(Icons.cloud_outlined, 'account_sync'.tr, Routes.account),
        ],
      ),
    ];
    var n = 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: HighlightTitle('tools'.tr, style: context.text.headlineMedium)),
              FilledButton.tonalIcon(
                // On top of this sheet, not instead of it: Back leads here.
                onPressed: () => Get.toNamed<void>(Routes.settings),
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: Text('settings'.tr),
              ),
            ],
          ),
          for (final (title, tools) in groups) ...[
            const SizedBox(height: Gap.lg),
            Text(
              title,
              style: context.text.labelMedium?.copyWith(color: t.inkSoft, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: Gap.sm),
            LayoutBuilder(
              builder: (context, box) {
                final cols = box.maxWidth > 560 ? 5 : 4;
                final w = (box.maxWidth - (cols - 1) * Gap.sm) / cols;
                return Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [for (final tool in tools) _Tile(tool: tool, width: w, delay: n++)],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.tool, required this.width, required this.delay});
  final _Tool tool;
  final double width;
  final int delay;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = tool.color ?? t.accent;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + delay * 28),
      curve: Motion.stroke,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: SizedBox(
        width: width,
        child: Pressable(
          semanticLabel: tool.label,
          onTap: () {
            Get.back();
            Get.toNamed(tool.route, arguments: tool.args);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: Gap.md, horizontal: Gap.xs),
            decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.lg)),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
                  child: Icon(tool.icon, color: color, size: 22),
                ),
                const SizedBox(height: Gap.sm),
                _TileLabel(tool.label, style: context.text.labelMedium!.copyWith(color: t.ink, height: 1.15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two-line label that never breaks inside a word: if the longest word is
/// wider than the tile, the text is scaled down to fit (never below 75 %).
/// The box always reserves two lines so tiles in a row line up.
class _TileLabel extends StatelessWidget {
  const _TileLabel(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final dir = Directionality.of(context);
        var longest = 0.0;
        for (final word in text.split(RegExp(r'\s+'))) {
          final tp = TextPainter(
            text: TextSpan(text: word, style: style),
            textDirection: dir,
            textScaler: scaler,
          )..layout();
          if (tp.width > longest) longest = tp.width;
        }
        final lineH = scaler.scale(style.fontSize ?? 12) * (style.height ?? 1.2);
        final singleWord = !text.trim().contains(' ');
        if (singleWord) {
          // One word: one line, shrunk to fit if needed (never broken).
          return SizedBox(
            height: lineH * 2 + 2,
            child: Align(
              alignment: Alignment.topCenter,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, maxLines: 1, softWrap: false, style: style),
              ),
            ),
          );
        }
        final k = longest > box.maxWidth ? (box.maxWidth / longest).clamp(0.55, 1.0) : 1.0;
        final st = style.copyWith(fontSize: (style.fontSize ?? 12) * k);
        return SizedBox(
          height: lineH * 2 + 2,
          child: Text(text, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.fade, style: st),
        );
      },
    );
  }
}
