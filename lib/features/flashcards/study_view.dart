import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/formatted_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../data/repositories/flashcard_repository.dart';
import '../../domain/entities/flashcards.dart';
import '../attachments/attachment_strip.dart';
import '../notifications/notification_service.dart';
import 'deck_view.dart';
import '../../domain/entities/entities.dart' show AttachmentOwner;

class StudyArgs {
  const StudyArgs.review({this.deckId}) : practice = false, order = StudyOrder.scheduled, reverse = false;
  const StudyArgs.practice({required String this.deckId, this.order = StudyOrder.sequential, this.reverse = false})
    : practice = true;
  final String? deckId;
  final bool practice;
  final StudyOrder order;

  /// Show the back first (reverse-card study).
  final bool reverse;
}

class StudyView extends StatefulWidget {
  const StudyView({super.key});
  @override
  State<StudyView> createState() => _StudyViewState();
}

class _StudyViewState extends State<StudyView> with SingleTickerProviderStateMixin {
  final repo = sl<FlashcardRepository>();
  late final StudyArgs args = Get.arguments is StudyArgs ? Get.arguments as StudyArgs : const StudyArgs.review();
  late final _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  List<Flashcard>? _queue;
  int _i = 0;
  bool _hasCards = true;
  bool _shown = false;
  int _right = 0;
  int _wrong = 0;
  final _watch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final q = args.practice
        ? await repo.practiceQueue(args.deckId!, args.order)
        : await repo.reviewQueue(deckId: args.deckId);
    _hasCards = q.isNotEmpty || await repo.countCards(deckId: args.deckId) > 0;
    if (!mounted) return;
    setState(() => _queue = q);
    _watch.start();
  }

  @override
  void dispose() {
    // Reviewed cards moved to later days, so their reminders move too.
    if (_i > 0 && Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
    _flip.dispose();
    super.dispose();
  }

  void _reveal() {
    if (_shown) return;
    Haptics.light();
    setState(() => _shown = true);
    _flip.forward(from: 0);
  }

  Future<void> _grade(fsrs.Rating r) async {
    final c = _queue![_i];
    final good = r != fsrs.Rating.again;
    good ? Haptics.success() : Haptics.medium();
    if (args.practice) {
      await repo.recordPractice(c, good);
    } else {
      final updated = await repo.review(c, r, durationMs: _watch.elapsedMilliseconds);
      // Short learning steps come back in this session.
      if (updated.due.difference(DateTime.now().toUtc()) < const Duration(minutes: 20)) _queue!.add(updated);
    }
    good ? _right++ : _wrong++;
    _watch
      ..reset()
      ..start();
    setState(() {
      _i++;
      _shown = false;
    });
    _flip.value = 0;
    if (_i >= _queue!.length) Haptics.celebrate();
  }

  String _interval(DateTime due) {
    final d = due.difference(DateTime.now().toUtc());
    if (d.inMinutes < 60) return '${math.max(1, d.inMinutes)} ${'unit_min'.tr}';
    if (d.inHours < 24) return '${d.inHours} ${'unit_hour'.tr}';
    if (d.inDays < 31) return '${d.inDays} ${'unit_day'.tr}';
    if (d.inDays < 365) return '${(d.inDays / 30).round()} ${'unit_month'.tr}';
    return '${(d.inDays / 365).toStringAsFixed(1)} ${'unit_year'.tr}';
  }

  @override
  Widget build(BuildContext context) {
    final q = _queue;
    return Scaffold(
      appBar: AppBar(
        title: Text(args.practice ? 'practice'.tr : 'review'.tr),
        bottom: q == null || q.isEmpty
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(6),
                child: LinearProgressIndicator(value: (_i / q.length).clamp(0, 1), minHeight: 4),
              ),
      ),
      body: q == null ? const BrandLoader() : (_i >= q.length ? _summary(context) : _card(context, q[_i])),
    );
  }

  Widget _summary(BuildContext context) {
    final t = context.tokens;
    final total = _right + _wrong;
    if (!_hasCards) {
      return Center(
        child: EmptyState(
          illustration: Illustration.cards,
          title: 'deck_empty_title'.tr,
          body: 'deck_empty_body'.tr,
          action: args.deckId == null
              ? FilledButton(onPressed: Get.back, child: Text('close'.tr))
              : FilledButton.icon(
                  onPressed: () {
                    Get.back();
                    CardEditor.show(deckId: args.deckId!);
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text('new_card'.tr),
                ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gap.xxl),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Motion.slow,
          curve: Motion.emphasized,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.celebration_rounded, size: 72, color: t.accent),
              const SizedBox(height: Gap.lg),
              Text(
                total == 0 ? 'review_all_done'.tr : 'session_done'.tr,
                style: context.text.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Gap.sm),
              if (total > 0)
                Text(
                  'session_stats'.trWith({'right': _right, 'wrong': _wrong, 'pct': (_right * 100 / total).round()}),
                  style: context.text.bodyLarge?.copyWith(color: t.inkSoft),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: Gap.xl),
              FilledButton(onPressed: Get.back, child: Text('done'.tr)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Flashcard c) {
    final t = context.tokens;
    final front = args.reverse ? c.back : c.front;
    final back = args.reverse ? c.front : c.back;
    final previews = args.practice ? null : repo.preview(c);
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Row(
              children: [
                Text('n_of_m'.trWith({'n': _i + 1, 'm': _queue!.length}), style: context.text.labelMedium),
                const Spacer(),
                if (c.isNew) Chip(label: Text('new_cards'.tr), visualDensity: VisualDensity.compact),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: _reveal,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                child: AnimatedBuilder(
                  animation: _flip,
                  builder: (context, _) {
                    final a = _flip.value * math.pi;
                    final showBack = _shown && _flip.value >= 0.5;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(_shown ? a : 0),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(showBack ? math.pi : 0),
                        child: _face(context, c, showBack ? back : front, showBack),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: AnimatedSwitcher(
              duration: Motion.medium,
              child: !_shown
                  ? SizedBox(
                      key: const ValueKey('show'),
                      width: double.infinity,
                      child: FilledButton(onPressed: _reveal, child: Text('show_answer'.tr)),
                    )
                  : args.practice
                  ? Row(
                      key: const ValueKey('practice'),
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _grade(fsrs.Rating.again),
                            icon: Icon(Icons.close_rounded, color: t.danger),
                            label: Text('i_missed'.tr),
                          ),
                        ),
                        const SizedBox(width: Gap.md),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _grade(fsrs.Rating.good),
                            icon: const Icon(Icons.check_rounded),
                            label: Text('i_knew'.tr),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      key: const ValueKey('rate'),
                      children: [
                        for (final (r, label, color) in [
                          (fsrs.Rating.again, 'rate_again'.tr, t.danger),
                          (fsrs.Rating.hard, 'rate_hard'.tr, t.warning),
                          (fsrs.Rating.good, 'rate_good'.tr, t.success),
                          (fsrs.Rating.easy, 'rate_easy'.tr, t.accent),
                        ])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: Pressable(
                                onTap: () => _grade(r),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: Gap.md),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(Radii.md),
                                    border: Border.all(color: color.withValues(alpha: 0.5)),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(label, style: context.text.labelLarge?.copyWith(color: color)),
                                      const SizedBox(height: 2),
                                      FittedBox(child: Text(_interval(previews![r]!), style: context.text.labelSmall)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _face(BuildContext context, Flashcard c, String text, bool isBack) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isBack ? t.raised : t.paper,
        borderRadius: BorderRadius.circular(Radii.xl),
        border: Border.all(color: isBack ? t.accent.withValues(alpha: 0.5) : t.line, width: 1.5),
        boxShadow: t.softShadow,
      ),
      padding: const EdgeInsets.all(Gap.xxl),
      child: SingleChildScrollView(
        child: Column(
          children: [
            if (isBack) ...[
              // Keep the question visible above the answer.
              FormattedText(
                args.reverse ? c.back : c.front,
                style: context.text.titleMedium?.copyWith(color: t.inkSoft),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.lg),
                child: Divider(color: t.line, height: 1),
              ),
            ] else ...[
              Text('card_front'.tr, style: context.text.labelSmall),
              const SizedBox(height: Gap.xl),
            ],
            FormattedText(text, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w500, height: 1.4)),
            if (!isBack) ...[
              const SizedBox(height: Gap.xl),
              AttachmentStrip(owner: AttachmentOwner.card, ownerId: c.id),
            ],
            if (!_shown) ...[const SizedBox(height: Gap.xxl), Text('tap_to_flip'.tr, style: context.text.bodySmall)],
          ],
        ),
      ),
    );
  }
}
