import 'dart:async';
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
import '../../core/widgets/formatted_text.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../data/repositories/flashcard_repository.dart';
import '../../domain/entities/entities.dart' show AttachmentOwner;
import '../../domain/entities/flashcards.dart';
import '../../domain/entities/local_date.dart';
import '../../domain/repositories/repositories.dart' show AttachmentRepository;
import '../../routes/app_routes.dart';
import '../attachments/attachment_strip.dart';
import '../notifications/notification_service.dart';
import 'study_view.dart';

class DeckView extends StatefulWidget {
  const DeckView({super.key});
  @override
  State<DeckView> createState() => _DeckViewState();
}

class _DeckViewState extends State<DeckView> {
  final repo = sl<FlashcardRepository>();
  final id = Get.arguments as String;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return StreamBuilder<Deck?>(
      stream: repo.watchDeck(id),
      builder: (context, ds) {
        final deck = ds.data;
        if (deck == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: ds.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : Text('deleted'.tr),
            ),
          );
        }
        final color = Color(deck.color);
        return Scaffold(
          appBar: AppBar(
            title: AutoDirText(deck.name, maxLines: 1),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) => DeckActions.run(v, deck, onDeck: true),
                itemBuilder: (_) => [
                  for (final (id, icon, label, danger) in DeckActions._items(deck))
                    PopupMenuItem(
                      value: id,
                      child: ListTile(
                        leading: Icon(icon, color: danger ? t.danger : null),
                        title: Text(label),
                      ),
                    ),
                ],
              ),
            ],
          ),
          floatingActionButton: AboveToast(
            child: FloatingActionButton.extended(
              onPressed: () => CardEditor.show(deckId: deck.id),
              backgroundColor: color,
              foregroundColor: onColor(color),
              icon: const Icon(Icons.add_rounded),
              label: Text('new_card'.tr),
            ),
          ),
          body: StreamBuilder<List<Flashcard>>(
            stream: repo.watchCards(id, query: _query),
            builder: (context, cs) {
              final cards = cs.data ?? const <Flashcard>[];
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 0),
                    sliver: SliverToBoxAdapter(
                      child: _Stats(deck: deck, cards: cards, repo: repo),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 0),
                    sliver: SliverToBoxAdapter(
                      child: Wrap(
                        spacing: Gap.sm,
                        runSpacing: Gap.sm,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: onColor(color)),
                            onPressed: () => Get.toNamed(Routes.study, arguments: StudyArgs.review(deckId: id)),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text('review'.tr),
                          ),
                          OutlinedButton.icon(
                            onPressed: cards.isEmpty ? () => Toast.show('deck_empty_title'.tr) : () => _practice(),
                            icon: const Icon(Icons.school_outlined),
                            label: Text('practice'.tr),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.sm),
                    sliver: SliverToBoxAdapter(
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'search_cards'.tr,
                          prefixIcon: const Icon(Icons.search_rounded),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 120),
                    sliver: cards.isEmpty
                        ? SliverToBoxAdapter(
                            child: EmptyState(
                              compact: true,
                              illustration: Illustration.cards,
                              title: _query.isEmpty ? 'deck_empty_title'.tr : 'search_empty'.tr,
                              body: _query.isEmpty ? 'deck_empty_body'.tr : '',
                            ),
                          )
                        : SliverDragReorder<Flashcard>(
                            items: cards,
                            idOf: (c) => c.id,
                            spacing: Gap.sm,
                            itemBuilder: (_, c) => _CardRow(card: c),
                            onMenu: (c) => CardEditor.show(deckId: c.deckId, card: c),
                            onMove: _query.isEmpty
                                ? (c, above, below) => repo.moveCard(c.id, above: above?.id, below: below?.id)
                                : null,
                          ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _practice() async {
    final order = await Dialogs.sheet<StudyArgs>(
      Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('practice'.tr, style: context.text.titleLarge),
              subtitle: Text('practice_desc'.tr),
            ),
            SheetAction(
              icon: Icons.format_list_numbered_rounded,
              label: 'order_sequential'.tr,
              onTap: () => Get.back(result: StudyArgs.practice(deckId: id)),
            ),
            SheetAction(
              icon: Icons.shuffle_rounded,
              label: 'order_random'.tr,
              onTap: () => Get.back(
                result: StudyArgs.practice(deckId: id, order: StudyOrder.random),
              ),
            ),
            SheetAction(
              icon: Icons.flip_rounded,
              label: 'order_reverse'.tr,
              onTap: () => Get.back(result: StudyArgs.practice(deckId: id, reverse: true)),
            ),
            const SizedBox(height: Gap.md),
          ],
        ),
      ),
    );
    if (order != null) await Get.toNamed(Routes.study, arguments: order);
  }
}

/// Deck options, shared by the deck screen's menu and long-press on a deck.
abstract final class DeckActions {
  static List<(String, IconData, String, bool)> _items(Deck d) => [
    ('rename', Icons.edit_outlined, 'rename'.tr, false),
    ('color', Icons.palette_outlined, 'color'.tr, false),
    ('limit', Icons.tune_rounded, 'new_per_day'.tr, false),
    ('dup', Icons.copy_all_rounded, 'duplicate'.tr, false),
    (
      'archive',
      d.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
      d.isArchived ? 'unarchive'.tr : 'archive'.tr,
      false,
    ),
    ('delete', Icons.delete_outline_rounded, 'delete'.tr, true),
  ];

  static Future<void> sheet(Deck d) => Dialogs.sheet(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.style_rounded, color: Color(d.color)),
            title: AutoDirText(d.name, maxLines: 1, style: context.text.titleLarge),
          ),
          SheetAction(
            icon: Icons.add_rounded,
            label: 'new_card'.tr,
            onTap: () {
              Get.back();
              CardEditor.show(deckId: d.id);
            },
          ),
          for (final (id, icon, label, danger) in _items(d))
            SheetAction(
              icon: icon,
              label: label,
              danger: danger,
              onTap: () {
                Get.back();
                run(id, d);
              },
            ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );

  /// [onDeck] = called from the deck's own screen, which must close itself
  /// when the deck goes away.
  static Future<void> run(String v, Deck d, {bool onDeck = false}) async {
    final repo = sl<FlashcardRepository>();
    switch (v) {
      case 'rename':
        final n = await Dialogs.prompt(title: 'rename'.tr, initial: d.name, maxLength: 120);
        if (n != null) await repo.saveDeck(d.copyWith(name: n));
      case 'color':
        final c = await Dialogs.sheet<Color>(
          Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: Wrap(
              spacing: Gap.md,
              runSpacing: Gap.md,
              children: [
                for (final c in AppColors.labelColors)
                  GestureDetector(
                    onTap: () => Get.back(result: c),
                    child: CircleAvatar(radius: 22, backgroundColor: c),
                  ),
              ],
            ),
          ),
        );
        if (c != null) await repo.saveDeck(d.copyWith(color: c.toARGB32()));
      case 'limit':
        final n = await Dialogs.prompt(title: 'new_per_day'.tr, initial: '${d.newPerDay}', maxLength: 3);
        final v = int.tryParse(n ?? '');
        if (v != null) await repo.saveDeck(d.copyWith(newPerDay: v));
      case 'dup':
        final copy = await repo.duplicateDeck(d.id);
        Toast.success('duplicated'.tr);
        if (onDeck) unawaited(Get.offNamed(Routes.deck, arguments: copy.id));
      case 'archive':
        await repo.saveDeck(d.copyWith(isArchived: !d.isArchived));
      case 'delete':
        if (await Dialogs.confirm(title: 'delete'.tr, message: 'delete_deck_confirm'.tr, destructive: true)) {
          await repo.deleteDeck(d.id);
          if (onDeck) Get.back();
        }
    }
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.deck, required this.cards, required this.repo});
  final Deck deck;
  final List<Flashcard> cards;
  final FlashcardRepository repo;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = DateTime.now().toUtc();
    int count(CardMaturity m) => cards.where((c) => c.maturity == m).length;
    final due = cards.where((c) => c.isDue(now)).length;
    final reviewed = cards.fold(0, (a, c) => a + c.correct + c.incorrect);
    final right = cards.fold(0, (a, c) => a + c.correct);
    final segments = [
      (count(CardMaturity.newCard), 'new_cards'.tr, t.inkFaint),
      (count(CardMaturity.learning), 'learning'.tr, t.warning),
      (count(CardMaturity.young), 'young'.tr, t.accent),
      (count(CardMaturity.mature), 'mature'.tr, t.success),
    ];
    final total = cards.isEmpty ? 1 : cards.length;
    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: Radii.card,
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('cards_count'.trCount(cards.length), style: context.text.titleMedium)),
              Text('${'due_today'.tr}: $due', style: context.text.labelLarge?.copyWith(color: t.accent)),
            ],
          ),
          const SizedBox(height: Gap.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                for (final (n, _, c) in segments)
                  if (n > 0)
                    Expanded(
                      flex: (n * 1000 / total).round(),
                      child: Container(height: 10, color: c),
                    ),
                if (cards.isEmpty) Expanded(child: Container(height: 10, color: t.sunken)),
              ],
            ),
          ),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.lg,
            runSpacing: Gap.xs,
            children: [
              for (final (n, label, c) in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(radius: 4, backgroundColor: c),
                    const SizedBox(width: 4),
                    Text('$label $n', style: context.text.labelMedium),
                  ],
                ),
            ],
          ),
          if (reviewed > 0) ...[
            const SizedBox(height: Gap.sm),
            Text('accuracy'.trWith({'pct': (right * 100 / reviewed).round()}), style: context.text.bodySmall),
          ],
          FutureBuilder<List<int>>(
            future: repo.forecast(deckId: deck.id),
            builder: (_, s) => switch (s.data) {
              final f? when f.any((n) => n > 0) => Padding(
                padding: const EdgeInsets.only(top: Gap.lg),
                child: ReviewForecast(f),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }
}

/// How many cards come up for review on each of the next days, today first:
/// the number above every bar and the day below it.
class ReviewForecast extends StatelessWidget {
  const ReviewForecast(this.counts, {super.key});
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final most = counts.reduce(math.max);
    final today = LocalDate.today();
    Widget fit(String text, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style, maxLines: 1),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('upcoming_reviews'.tr, style: context.text.labelMedium?.copyWith(color: t.inkSoft)),
        const SizedBox(height: Gap.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, n) in counts.indexed)
              Expanded(
                child: Semantics(
                  container: true,
                  label: '${Fmt.relativeDate(today.addDays(i))}: $n',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      children: [
                        fit('$n', context.text.labelMedium?.copyWith(color: n == 0 ? t.inkFaint : t.ink)),
                        const SizedBox(height: 2),
                        Container(
                          height: n == 0 ? 3 : 8 + 34 * n / most,
                          decoration: BoxDecoration(
                            color: n == 0 ? t.line : (i == 0 ? t.accent : t.accent.withValues(alpha: 0.45)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        fit(
                          i == 0 ? 'today'.tr : Fmt.weekdayShort(today.addDays(i).weekday),
                          context.text.labelSmall?.copyWith(
                            color: i == 0 ? t.ink : t.inkSoft,
                            fontWeight: i == 0 ? FontWeight.w700 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({required this.card});
  final Flashcard card;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = switch (card.maturity) {
      CardMaturity.newCard => t.inkFaint,
      CardMaturity.learning => t.warning,
      CardMaturity.young => t.accent,
      CardMaturity.mature => t.success,
    };
    return MarginCard(
      railColor: color,
      padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.xs, Gap.md),
      onTap: () => CardEditor.show(deckId: card.deckId, card: card),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormattedText(card.front, textAlign: TextAlign.start, style: context.text.titleSmall),
                const SizedBox(height: 2),
                FormattedText(card.back, textAlign: TextAlign.start, style: context.text.bodySmall),
              ],
            ),
          ),
          if (card.isSuspended) Icon(Icons.pause_circle_outline_rounded, color: t.inkFaint),
          PopupMenuButton<String>(
            onSelected: (v) async {
              final repo = sl<FlashcardRepository>();
              switch (v) {
                case 'dup':
                  await repo.duplicateCard(card);
                case 'suspend':
                  await repo.saveCard(
                    Flashcard(
                      id: card.id,
                      deckId: card.deckId,
                      front: card.front,
                      back: card.back,
                      due: card.due,
                      createdAt: card.createdAt,
                      updatedAt: card.updatedAt,
                      tagIds: card.tagIds,
                      isSuspended: !card.isSuspended,
                    ),
                  );
                case 'delete':
                  await repo.deleteCard(card.id);
                  Toast.show('deleted'.tr);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'dup', child: Text('duplicate'.tr)),
              PopupMenuItem(value: 'suspend', child: Text(card.isSuspended ? 'unsuspend'.tr : 'suspend'.tr)),
              PopupMenuItem(
                value: 'delete',
                child: Text('delete'.tr, style: TextStyle(color: t.danger)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Create / edit a card: formatted front & back, images and files.
abstract final class CardEditor {
  static Future<void> show({required String deckId, Flashcard? card}) {
    final frontField = RequiredText(TextEditingController(text: card?.front ?? ''));
    final backField = RequiredText(TextEditingController(text: card?.back ?? ''));
    final front = frontField.controller, back = backField.controller;
    final repo = sl<FlashcardRepository>();
    final currentId = (card?.id).obs;

    void wrap(TextEditingController c, String mark) {
      final sel = c.selection;
      if (!sel.isValid) return;
      final text = c.text;
      final selected = sel.textInside(text);
      final replaced = '$mark$selected$mark';
      c.value = TextEditingValue(
        text: sel.textBefore(text) + replaced + sel.textAfter(text),
        selection: TextSelection.collapsed(offset: sel.start + replaced.length - (selected.isEmpty ? mark.length : 0)),
      );
    }

    Widget field(BuildContext context, RequiredText f, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: context.text.labelMedium),
            const Spacer(),
            IconButton(
              tooltip: 'bold'.tr,
              icon: const Icon(Icons.format_bold_rounded, size: 20),
              onPressed: () => wrap(f.controller, '**'),
            ),
            IconButton(
              tooltip: 'italic'.tr,
              icon: const Icon(Icons.format_italic_rounded, size: 20),
              onPressed: () => wrap(f.controller, '*'),
            ),
            IconButton(
              tooltip: 'code',
              icon: const Icon(Icons.code_rounded, size: 20),
              onPressed: () => wrap(f.controller, '`'),
            ),
          ],
        ),
        ValueListenableBuilder(
          valueListenable: f.controller,
          builder: (_, v, _) => Obx(
            () => TextField(
              controller: f.controller,
              focusNode: f.focus,
              minLines: 2,
              maxLines: 8,
              textDirection: detectDirection(v.text),
              decoration: InputDecoration(errorText: f.error.value),
            ),
          ),
        ),
      ],
    );

    Future<bool> hasFiles() async {
      final id = currentId.value;
      return id != null && (await sl<AttachmentRepository>().watchFor(AttachmentOwner.card, id).first).isNotEmpty;
    }

    // A side may stay blank only when a picture or file stands in for it.
    Future<bool> valid() async {
      if (front.text.trim().isEmpty || back.text.trim().isEmpty) {
        if ((front.text.trim().isNotEmpty || back.text.trim().isNotEmpty) && await hasFiles()) return true;
        return frontField.check() && backField.check();
      }
      return true;
    }

    Future<String?> save() async {
      final f = front.text.trim(), b = back.text.trim();
      if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
      if (currentId.value == null) {
        final c = await repo.createCard(deckId: deckId, front: f, back: b);
        currentId.value = c.id;
      } else {
        final existing = (await repo.cards(deckId)).where((x) => x.id == currentId.value).firstOrNull;
        if (existing != null) {
          await repo.saveCard(
            Flashcard(
              id: existing.id,
              deckId: existing.deckId,
              front: f,
              back: b,
              due: existing.due,
              createdAt: existing.createdAt,
              updatedAt: existing.updatedAt,
              tagIds: existing.tagIds,
              isSuspended: existing.isSuspended,
            ),
          );
        }
      }
      return currentId.value;
    }

    return Dialogs.sheet(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(card == null ? 'new_card'.tr : 'edit_card'.tr, style: context.text.titleLarge),
              const SizedBox(height: Gap.md),
              field(context, frontField, 'card_front'.tr),
              const SizedBox(height: Gap.md),
              field(context, backField, 'card_back'.tr),
              const SizedBox(height: Gap.md),
              Obx(
                () => currentId.value == null
                    ? const SizedBox.shrink()
                    : AttachmentStrip(owner: AttachmentOwner.card, ownerId: currentId.value!),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () async {
                    final id = await save();
                    if (id != null) await AttachmentStrip.pickAndAttach(AttachmentOwner.card, id);
                  },
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text('attach_file'.tr),
                ),
              ),
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  if (card == null)
                    TextButton(
                      onPressed: () async {
                        if (!await valid()) return;
                        await save();
                        currentId.value = null;
                        front.clear();
                        back.clear();
                        Toast.success('saved'.tr);
                      },
                      child: Text('save_and_add'.tr),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () async {
                      if (!await valid()) return;
                      await save();
                      Get.back();
                    },
                    child: Text('save'.tr),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      onDisposed: () {
        // Attaching a file creates the card first; if nothing came of it,
        // don't leave a blank card in the deck.
        final id = currentId.value;
        if (card == null && id != null && front.text.trim().isEmpty && back.text.trim().isEmpty) {
          hasFiles().then((has) => has ? null : repo.deleteCard(id));
        }
        frontField.dispose();
        backField.dispose();
      },
    );
  }
}
