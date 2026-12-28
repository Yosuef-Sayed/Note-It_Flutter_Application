import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:uuid/uuid.dart';

import '../../core/utils/text_normalizer.dart';
import '../../domain/entities/entities.dart';
import '../../domain/entities/flashcards.dart';
import '../../domain/repositories/repositories.dart';
import '../database/app_database.dart';
import 'change_tracker.dart';
import 'mappers.dart';
import 'row_order.dart';

enum StudyOrder { scheduled, sequential, random }

/// Decks, cards and FSRS scheduling. Everything is local; edits are tracked
/// for optional sync.
class FlashcardRepository {
  FlashcardRepository(
    this._db,
    this._tracker, {
    DateTime Function()? clock,
    fsrs.Scheduler? scheduler,
    AttachmentRepository Function()? attachments,
  }) : _now = clock ?? DateTime.now,
       _attachments = attachments,
       scheduler = scheduler ?? fsrs.Scheduler(desiredRetention: 0.9, enableFuzzing: true);

  final AppDatabase _db;
  final ChangeTracker _tracker;
  final DateTime Function() _now;
  final fsrs.Scheduler scheduler;
  final AttachmentRepository Function()? _attachments;
  static const _uuid = Uuid();

  /// A deleted card waits for the other devices to hear of it; its words
  /// don't have to.
  static CardsCompanion _erased(DateTime now) =>
      CardsCompanion(deletedAt: Value(now), updatedAt: Value(now), front: const Value(''), back: const Value(''));

  static const entityDecks = 'decks';
  static const entityCards = 'cards';
  static const entityReviews = 'card_reviews';

  DateTime get _utc => _now().toUtc();

  // ------------------------------------------------------------- mapping

  static Deck deckOf(DeckRow r) => Deck(
    id: r.id,
    name: r.name,
    description: r.description,
    color: r.color,
    icon: r.icon,
    folderId: r.folderId,
    tagIds: decodeIds(r.tagIds),
    isArchived: r.isArchived,
    sortOrder: r.sortOrder,
    newPerDay: r.newPerDay,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
  );

  static Flashcard cardOf(CardRow r) => Flashcard(
    id: r.id,
    deckId: r.deckId,
    front: r.front,
    back: r.back,
    tagIds: decodeIds(r.tagIds),
    sortOrder: r.sortOrder,
    isSuspended: r.isSuspended,
    fsrsState: r.fsrsState,
    step: r.step,
    stability: r.stability,
    difficulty: r.difficulty,
    due: r.due,
    lastReview: r.lastReview,
    reps: r.reps,
    lapses: r.lapses,
    correct: r.correct,
    incorrect: r.incorrect,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
  );

  // --------------------------------------------------------------- decks

  /// Decks with live counts (total / new / due / learning / mature).
  Stream<List<DeckSummary>> watchDecks({bool archived = false}) {
    final now = _utc.millisecondsSinceEpoch ~/ 1000;
    return _db
        .customSelect(
          '''
      SELECT d.*,
        COUNT(c.id) AS total,
        SUM(CASE WHEN c.id IS NOT NULL AND c.last_review IS NULL AND c.is_suspended = 0 THEN 1 ELSE 0 END) AS new_count,
        SUM(CASE WHEN c.last_review IS NOT NULL AND c.is_suspended = 0 AND c.due <= ? THEN 1 ELSE 0 END) AS due_count,
        SUM(CASE WHEN c.last_review IS NOT NULL AND c.fsrs_state != 2 THEN 1 ELSE 0 END) AS learning_count,
        SUM(CASE WHEN c.fsrs_state = 2 AND c.last_review IS NOT NULL AND (c.due - c.last_review) >= 21 * 86400 THEN 1 ELSE 0 END) AS mature_count
      FROM decks d
      LEFT JOIN cards c ON c.deck_id = d.id AND c.deleted_at IS NULL
      WHERE d.deleted_at IS NULL AND d.is_archived = ?
      GROUP BY d.id
      ORDER BY d.sort_order ASC, d.created_at ASC
      ''',
          variables: [Variable.withInt(now), Variable.withBool(archived)],
          readsFrom: {_db.decks, _db.cards},
        )
        .watch()
        .map(
          (rows) => [
            for (final r in rows)
              DeckSummary(
                deck: deckOf(_db.decks.map(r.data)),
                total: r.read<int>('total'),
                newCount: r.read<int?>('new_count') ?? 0,
                dueCount: r.read<int?>('due_count') ?? 0,
                learningCount: r.read<int?>('learning_count') ?? 0,
                matureCount: r.read<int?>('mature_count') ?? 0,
              ),
          ],
        );
  }

  Future<Deck?> getDeck(String id) async {
    final r = await (_db.select(_db.decks)..where((d) => d.id.equals(id) & d.deletedAt.isNull())).getSingleOrNull();
    return r == null ? null : deckOf(r);
  }

  Stream<Deck?> watchDeck(String id) => (_db.select(
    _db.decks,
  )..where((d) => d.id.equals(id) & d.deletedAt.isNull())).watchSingleOrNull().map((r) => r == null ? null : deckOf(r));

  Future<Deck> createDeck({required String name, required int color, String description = ''}) async {
    final now = _utc;
    final id = _uuid.v4();
    await _db
        .into(_db.decks)
        .insert(
          DecksCompanion.insert(
            id: id,
            name: name.trim(),
            color: color,
            createdAt: now,
            updatedAt: now,
            description: Value(description),
            sortOrder: Value(now.millisecondsSinceEpoch ~/ 1000),
          ),
        );
    await _tracker.track(entityDecks, id);
    return (await getDeck(id))!;
  }

  Future<void> saveDeck(Deck d) async {
    await (_db.update(_db.decks)..where((x) => x.id.equals(d.id))).write(
      DecksCompanion(
        name: Value(d.name.trim()),
        description: Value(d.description),
        color: Value(d.color),
        folderId: Value(d.folderId),
        tagIds: Value(encodeIds(d.tagIds)),
        isArchived: Value(d.isArchived),
        sortOrder: Value(d.sortOrder),
        newPerDay: Value(d.newPerDay.clamp(0, 500)),
        updatedAt: Value(_utc),
      ),
    );
    await _tracker.track(entityDecks, d.id);
  }

  Future<void> moveDeck(String id, {String? above, String? below}) =>
      _move(_db.decks, entityDecks, id, above, below, 'deleted_at IS NULL', 'sort_order ASC, created_at ASC');

  Future<void> moveCard(String id, {String? above, String? below}) async {
    final deck = await (_db.select(_db.cards)..where((c) => c.id.equals(id))).map((c) => c.deckId).getSingleOrNull();
    if (deck == null || !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(deck)) return;
    await _move(
      _db.cards,
      entityCards,
      id,
      above,
      below,
      "deleted_at IS NULL AND deck_id = '$deck'",
      'sort_order ASC, created_at ASC',
    );
  }

  Future<void> _move(
    TableInfo<Table, dynamic> table,
    String entity,
    String id,
    String? above,
    String? below,
    String filter,
    String order,
  ) async {
    final touched = await moveRowBetween(
      _db,
      table: table.actualTableName,
      id: id,
      above: above,
      below: below,
      listOrder: order,
      listFilter: filter,
      updates: {table},
    );
    for (final x in touched) {
      await _tracker.track(entity, x);
    }
  }

  Future<int> countCards({String? deckId}) async {
    final n = _db.cards.id.count();
    final q = _db.selectOnly(_db.cards)
      ..addColumns([n])
      ..where(_db.cards.deletedAt.isNull());
    if (deckId != null) q.where(_db.cards.deckId.equals(deckId));
    return (await q.getSingle()).read(n) ?? 0;
  }

  Future<Deck> duplicateDeck(String id) async {
    final src = (await getDeck(id))!;
    final copy = await createDeck(name: '${src.name} (2)', color: src.color, description: src.description);
    for (final c in await cards(id)) {
      await createCard(deckId: copy.id, front: c.front, back: c.back, tagIds: c.tagIds);
    }
    return copy;
  }

  /// Deletes a deck and its cards (tombstoned while sync is on).
  Future<void> deleteDeck(String id) async {
    final now = _utc;
    final cardIds =
        await (_db.selectOnly(_db.cards)
              ..addColumns([_db.cards.id])
              ..where(_db.cards.deckId.equals(id)))
            .map((r) => r.read(_db.cards.id)!)
            .get();
    await _attachments?.call().deleteOf(AttachmentOwner.card, cardIds);
    for (final c in cardIds) {
      await _db.removeSearch(c);
    }
    if (_tracker.keepTombstones) {
      await (_db.update(_db.cards)..where((c) => c.deckId.equals(id))).write(_erased(now));
      await (_db.update(
        _db.decks,
      )..where((d) => d.id.equals(id))).write(DecksCompanion(deletedAt: Value(now), updatedAt: Value(now)));
      for (final c in cardIds) {
        await _tracker.track(entityCards, c);
      }
      await _tracker.track(entityDecks, id);
    } else {
      await (_db.delete(_db.cardReviews)..where((r) => r.deckId.equals(id))).go();
      await (_db.delete(_db.cards)..where((c) => c.deckId.equals(id))).go();
      await (_db.delete(_db.decks)..where((d) => d.id.equals(id))).go();
    }
  }

  // --------------------------------------------------------------- cards

  Stream<List<Flashcard>> watchCards(String deckId, {String query = ''}) {
    final s = _db.select(_db.cards)
      ..where((c) => c.deckId.equals(deckId) & c.deletedAt.isNull())
      ..orderBy([(c) => OrderingTerm.asc(c.sortOrder), (c) => OrderingTerm.asc(c.createdAt)]);
    final q = TextNormalizer.normalize(query);
    return s.watch().map((rows) {
      final all = rows.map(cardOf);
      if (q.isEmpty) return all.toList();
      return all
          .where((c) => TextNormalizer.normalize(c.front).contains(q) || TextNormalizer.normalize(c.back).contains(q))
          .toList();
    });
  }

  Future<List<Flashcard>> cards(String deckId) => watchCards(deckId).first;

  Future<Flashcard> createCard({
    required String deckId,
    required String front,
    required String back,
    List<String> tagIds = const [],
  }) async {
    final now = _utc;
    final id = _uuid.v4();
    final maxOrder = _db.cards.sortOrder.max();
    final last =
        await (_db.selectOnly(_db.cards)
              ..addColumns([maxOrder])
              ..where(_db.cards.deckId.equals(deckId)))
            .map((r) => r.read(maxOrder))
            .getSingle();
    await _db
        .into(_db.cards)
        .insert(
          CardsCompanion.insert(
            id: id,
            deckId: deckId,
            front: front,
            back: back,
            due: now,
            createdAt: now,
            updatedAt: now,
            tagIds: Value(encodeIds(tagIds)),
            sortOrder: Value((last ?? -1) + 1),
          ),
        );
    await _index(id, front, back);
    await _tracker.track(entityCards, id);
    return cardOf(await (_db.select(_db.cards)..where((c) => c.id.equals(id))).getSingle());
  }

  Future<void> saveCard(Flashcard c) async {
    await (_db.update(_db.cards)..where((x) => x.id.equals(c.id))).write(
      CardsCompanion(
        deckId: Value(c.deckId),
        front: Value(c.front),
        back: Value(c.back),
        tagIds: Value(encodeIds(c.tagIds)),
        isSuspended: Value(c.isSuspended),
        updatedAt: Value(_utc),
      ),
    );
    await _index(c.id, c.front, c.back);
    await _tracker.track(entityCards, c.id);
  }

  Future<void> duplicateCard(Flashcard c) =>
      createCard(deckId: c.deckId, front: c.front, back: c.back, tagIds: c.tagIds);

  Future<void> deleteCard(String id) async {
    await _attachments?.call().deleteOf(AttachmentOwner.card, [id]);
    await _db.removeSearch(id);
    if (_tracker.keepTombstones) {
      await (_db.update(_db.cards)..where((c) => c.id.equals(id))).write(_erased(_utc));
      await _tracker.track(entityCards, id);
    } else {
      await (_db.delete(_db.cardReviews)..where((r) => r.cardId.equals(id))).go();
      await (_db.delete(_db.cards)..where((c) => c.id.equals(id))).go();
    }
  }

  Future<void> _index(String id, String front, String back) => _db.upsertSearch(
    entityId: id,
    entityType: 'card',
    title: TextNormalizer.normalize(front),
    body: TextNormalizer.normalize(back),
  );

  // ------------------------------------------------------------- studying

  /// FSRS review queue: due cards first (most overdue first), then up to
  /// `newPerDay` new cards minus the new cards already started today.
  Future<List<Flashcard>> reviewQueue({String? deckId}) async {
    final now = _utc;
    final s = _db.select(_db.cards)..where((c) => c.deletedAt.isNull() & c.isSuspended.equals(false));
    if (deckId != null) s.where((c) => c.deckId.equals(deckId));
    final all = (await s.get()).map(cardOf).toList();
    final due = all.where((c) => c.isDue(now)).toList()..sort((a, b) => a.due.compareTo(b.due));
    final decks = {
      for (final d in await (_db.select(
        _db.decks,
      )..where((d) => d.deletedAt.isNull() & d.isArchived.equals(false))).get())
        d.id: d,
    };
    final startOfDay = DateTime(now.toLocal().year, now.toLocal().month, now.toLocal().day).toUtc();
    final newsByDeck = <String, int>{};
    for (final r in await (_db.select(
      _db.cardReviews,
    )..where((r) => r.reviewedAt.isBiggerOrEqualValue(startOfDay) & r.stateBefore.equals(0))).get()) {
      newsByDeck[r.deckId] = (newsByDeck[r.deckId] ?? 0) + 1;
    }
    final fresh = <Flashcard>[];
    final byDeck = <String, List<Flashcard>>{};
    for (final c in all.where((c) => c.isNew && decks.containsKey(c.deckId))) {
      byDeck.putIfAbsent(c.deckId, () => []).add(c);
    }
    byDeck.forEach((deck, list) {
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      final allowance = math.max(0, (decks[deck]?.newPerDay ?? 20) - (newsByDeck[deck] ?? 0));
      fresh.addAll(list.take(allowance));
    });
    return [...due.where((c) => decks.containsKey(c.deckId)), ...fresh];
  }

  /// Practice queue (doesn't affect scheduling).
  Future<List<Flashcard>> practiceQueue(String deckId, StudyOrder order) async {
    final list = (await cards(deckId)).where((c) => !c.isSuspended).toList();
    if (order == StudyOrder.random) list.shuffle(math.Random());
    return list;
  }

  fsrs.Card _toFsrs(Flashcard c) => fsrs.Card(
    cardId: c.createdAt.millisecondsSinceEpoch,
    state: fsrs.State.fromValue(c.fsrsState.clamp(1, 3)),
    step: c.isNew ? 0 : c.step,
    stability: c.stability,
    difficulty: c.difficulty,
    due: c.due.toUtc(),
    lastReview: c.lastReview?.toUtc(),
  );

  /// Next due date for each rating (for the buttons' labels).
  Map<fsrs.Rating, DateTime> preview(Flashcard c) {
    final now = _utc;
    return {for (final r in fsrs.Rating.values) r: scheduler.reviewCard(_toFsrs(c), r, reviewDateTime: now).card.due};
  }

  /// Grades a card with FSRS and persists the new state + review log.
  Future<Flashcard> review(Flashcard c, fsrs.Rating rating, {int? durationMs}) async {
    final now = _utc;
    final result = scheduler.reviewCard(_toFsrs(c), rating, reviewDateTime: now, reviewDuration: durationMs);
    final n = result.card;
    final good = rating != fsrs.Rating.again;
    await _db.transaction(() async {
      await (_db.update(_db.cards)..where((x) => x.id.equals(c.id))).write(
        CardsCompanion(
          fsrsState: Value(n.state.value),
          step: Value(n.step),
          stability: Value(n.stability),
          difficulty: Value(n.difficulty),
          due: Value(n.due),
          lastReview: Value(now),
          reps: Value(c.reps + 1),
          lapses: Value(c.lapses + (rating == fsrs.Rating.again && c.fsrsState == 2 ? 1 : 0)),
          correct: Value(c.correct + (good ? 1 : 0)),
          incorrect: Value(c.incorrect + (good ? 0 : 1)),
          updatedAt: Value(now),
        ),
      );
      final rid = _uuid.v4();
      await _db
          .into(_db.cardReviews)
          .insert(
            CardReviewsCompanion.insert(
              id: rid,
              cardId: c.id,
              deckId: c.deckId,
              rating: rating.value,
              // 0 = was new
              stateBefore: c.isNew ? 0 : c.fsrsState,
              reviewedAt: now,
              dueAfter: n.due,
              durationMs: Value(durationMs),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _tracker.track(entityReviews, rid);
    });
    await _tracker.track(entityCards, c.id);
    return cardOf(await (_db.select(_db.cards)..where((x) => x.id.equals(c.id))).getSingle());
  }

  /// Practice grading: accuracy only, scheduling untouched.
  Future<void> recordPractice(Flashcard c, bool correct) async {
    await (_db.update(_db.cards)..where((x) => x.id.equals(c.id))).write(
      CardsCompanion(correct: Value(c.correct + (correct ? 1 : 0)), incorrect: Value(c.incorrect + (correct ? 0 : 1))),
    );
  }

  /// Reviews per local day for the last [days] days (oldest first).
  Future<List<int>> reviewHistory({String? deckId, int days = 14}) async {
    final now = _now();
    final from = DateTime(now.year, now.month, now.day).subtract(Duration(days: days - 1));
    final s = _db.select(_db.cardReviews)..where((r) => r.reviewedAt.isBiggerOrEqualValue(from.toUtc()));
    if (deckId != null) s.where((r) => r.deckId.equals(deckId));
    final counts = List.filled(days, 0);
    for (final r in await s.get()) {
      final l = r.reviewedAt.toLocal();
      final i = DateTime(l.year, l.month, l.day).difference(from).inDays;
      if (i >= 0 && i < days) counts[i]++;
    }
    return counts;
  }

  /// Cards due on each of the next [days] days (index 0 = today, incl. overdue).
  Future<List<int>> forecast({String? deckId, int days = 7}) async {
    final now = _now();
    final s = _db.select(_db.cards)
      ..where((c) => c.deletedAt.isNull() & c.isSuspended.equals(false) & c.lastReview.isNotNull());
    if (deckId != null) s.where((c) => c.deckId.equals(deckId));
    // In UTC every day is 24 hours long, also when the clocks change.
    final start = DateTime.utc(now.year, now.month, now.day);
    final counts = List.filled(days, 0);
    for (final c in await s.get()) {
      final l = c.due.toLocal();
      final i = DateTime.utc(l.year, l.month, l.day).difference(start).inDays;
      // Overdue cards count toward today; beyond the window is ignored.
      if (i < days) counts[i < 0 ? 0 : i]++;
    }
    return counts;
  }

  /// Consecutive days (ending today or yesterday) with at least one review.
  Future<int> streak() async {
    final history = await reviewHistory(days: 365);
    var n = 0;
    var i = history.length - 1;
    if (history[i] == 0) i--; // today not studied yet doesn't break it
    for (; i >= 0 && history[i] > 0; i--) {
      n++;
    }
    return n;
  }
}
