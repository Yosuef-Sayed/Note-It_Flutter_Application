import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../data/repositories/flashcard_repository.dart';
import '../../domain/entities/flashcards.dart';
import '../../routes/app_routes.dart';
import 'deck_view.dart';
import 'study_view.dart';

/// Flashcards home: today's review, learning stats and decks.
class FlashcardsView extends StatefulWidget {
  const FlashcardsView({super.key});
  @override
  State<FlashcardsView> createState() => _FlashcardsViewState();
}

class _FlashcardsViewState extends State<FlashcardsView> {
  final repo = sl<FlashcardRepository>();
  bool _archived = false;
  String _query = '';

  Future<void> _newDeck() async {
    final name = await Dialogs.prompt(title: 'new_deck'.tr, hint: 'deck_name'.tr, maxLength: 120);
    if (name == null) return;
    final count = (await repo.watchDecks().first).length;
    final d = await repo.createDeck(
      name: name,
      color: AppColors.labelColors[count % AppColors.labelColors.length].toARGB32(),
    );
    await Get.toNamed(Routes.deck, arguments: d.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      floatingActionButton: AboveToast(
        child: FloatingActionButton.extended(
          onPressed: _newDeck,
          backgroundColor: t.ink,
          foregroundColor: t.paper,
          icon: const Icon(Icons.add_rounded),
          label: Text('new_deck'.tr),
        ),
      ),
      body: DotGrid(
        child: SafeArea(
          child: StreamBuilder<List<DeckSummary>>(
            stream: repo.watchDecks(archived: _archived),
            builder: (context, snap) {
              final all = snap.data ?? const <DeckSummary>[];
              final q = _query.toLowerCase();
              final decks = q.isEmpty
                  ? all
                  : all
                        .where(
                          (d) => d.deck.name.toLowerCase().contains(q) || d.deck.description.toLowerCase().contains(q),
                        )
                        .toList();
              final cards = all.fold(0, (a, d) => a + d.total);
              final due = all.fold(0, (a, d) => a + d.dueCount);
              final fresh = all.fold(0, (a, d) => a + math.min(d.newCount, d.deck.newPerDay));
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(Gap.sm, Gap.sm, Gap.lg, 0),
                      child: Row(
                        children: [
                          const BackButton(),
                          Expanded(child: HighlightTitle('flashcards'.tr, style: context.text.headlineLarge)),
                          IconButton(
                            tooltip: _archived ? 'decks_active'.tr : 'archived'.tr,
                            icon: Icon(_archived ? Icons.unarchive_outlined : Icons.archive_outlined),
                            onPressed: () => setState(() => _archived = !_archived),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!_archived)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
                      sliver: SliverToBoxAdapter(
                        child: _TodayCard(due: due, fresh: fresh, cards: cards, decks: all.length, repo: repo),
                      ),
                    ),
                  if (all.isNotEmpty || _query.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
                      sliver: SliverToBoxAdapter(
                        child: TextField(
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: 'search_decks'.tr,
                            prefixIcon: const Icon(Icons.search_rounded),
                          ),
                        ),
                      ),
                    ),
                  if (snap.hasData && all.isEmpty)
                    SliverToBoxAdapter(
                      child: EmptyState(
                        illustration: Illustration.cards,
                        title: _archived ? 'archive'.tr : 'decks_empty_title'.tr,
                        body: _archived ? '' : 'decks_empty_body'.tr,
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, 120),
                      sliver: SliverDragReorder<DeckSummary>(
                        items: decks,
                        idOf: (d) => d.deck.id,
                        spacing: Gap.md,
                        itemBuilder: (_, d) => DeckCard(summary: d),
                        onMenu: (d) => DeckActions.sheet(d.deck),
                        onMove: q.isEmpty
                            ? (d, above, below) =>
                                  repo.moveDeck(d.deck.id, above: above?.deck.id, below: below?.deck.id)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.due,
    required this.fresh,
    required this.cards,
    required this.decks,
    required this.repo,
  });
  final int due;
  final int fresh;

  /// Totals, to tell "nothing to study yet" from "all caught up".
  final int cards;
  final int decks;
  final FlashcardRepository repo;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final total = due + fresh;
    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          // Deepened in dark mode (light accents) so white text stays legible.
          colors: [
            Color.lerp(t.accent, Colors.black, t.isDark ? 0.5 : 0.08)!,
            Color.lerp(Color.lerp(t.accent, const Color(0xFFEF4F8B), 0.55)!, Colors.black, t.isDark ? 0.45 : 0.05)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('daily_review'.tr, style: context.text.labelLarge?.copyWith(color: Colors.white70)),
          const SizedBox(height: Gap.xs),
          Text(
            total > 0
                ? 'cards_to_review'.trCount(total)
                : (cards == 0 ? (decks == 0 ? 'decks_empty_title'.tr : 'review_no_cards'.tr) : 'review_all_done'.tr),
            style: context.text.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: Gap.sm),
          FutureBuilder<int>(
            future: repo.streak(),
            builder: (_, s) => Wrap(
              spacing: Gap.md,
              children: [
                _pill(context, Icons.event_repeat_rounded, '${'due_today'.tr}: $due'),
                _pill(context, Icons.fiber_new_rounded, '${'new_cards'.tr}: $fresh'),
                _pill(context, Icons.local_fire_department_rounded, 'streak_days'.trCount(s.data ?? 0)),
              ],
            ),
          ),
          const SizedBox(height: Gap.lg),
          FilledButton.icon(
            // The panel is always deep-toned, so its button is always white with
            // ink text; the light accent on white was unreadable in dark mode.
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: onColor(Colors.white),
              disabledBackgroundColor: Colors.white24,
              disabledForegroundColor: Colors.white70,
            ),
            onPressed: () => Get.toNamed(Routes.study, arguments: const StudyArgs.review()),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('start_review'.tr),
          ),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: Colors.white),
      const SizedBox(width: 4),
      Text(text, style: context.text.labelMedium?.copyWith(color: Colors.white)),
    ],
  );
}

class DeckCard extends StatelessWidget {
  const DeckCard({super.key, required this.summary});
  final DeckSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = summary.deck;
    final color = Color(d.color);
    return MarginCard(
      railColor: color,
      onTap: () => Get.toNamed(Routes.deck, arguments: d.id),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: summary.total == 0 ? 0 : summary.masteredShare,
                  strokeWidth: 5,
                  color: color,
                  backgroundColor: t.sunken,
                ),
                Icon(Icons.style_rounded, color: color),
              ],
            ),
          ),
          const SizedBox(width: Gap.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoDirText(d.name, maxLines: 2, style: context.text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  [
                    'cards_count'.trCount(summary.total),
                    if (summary.dueCount > 0) '${'due_today'.tr}: ${summary.dueCount}',
                    if (summary.newCount > 0) '${'new_cards'.tr}: ${summary.newCount}',
                  ].join(' · '),
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          if (summary.dueCount + math.min(summary.newCount, d.newPerDay) > 0)
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: color),
              tooltip: 'study'.tr,
              onPressed: () => Get.toNamed(Routes.study, arguments: StudyArgs.review(deckId: d.id)),
              icon: Icon(Icons.play_arrow_rounded, color: onColor(color)),
            ),
        ],
      ),
    );
  }
}
