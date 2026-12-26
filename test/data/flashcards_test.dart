import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/data/repositories/change_tracker.dart';
import 'package:note_it/data/repositories/flashcard_repository.dart';
import 'package:note_it/domain/entities/flashcards.dart';

void main() {
  late AppDatabase db;
  late FlashcardRepository repo;
  var now = DateTime.utc(2026, 12, 21, 9);

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final tracker = ChangeTracker(db);
    await tracker.load();
    repo = FlashcardRepository(
      db,
      tracker,
      clock: () => now,
      scheduler: fsrs.Scheduler(desiredRetention: 0.9, enableFuzzing: false),
    );
  });
  tearDown(() => db.close());

  test('new cards are new, then FSRS moves them through learning to review', () async {
    final deck = await repo.createDeck(name: 'Arabic verbs', color: 0xFF6E5BF5);
    final card = await repo.createCard(deckId: deck.id, front: 'كتب', back: 'to write');
    expect(card.isNew, isTrue);
    expect(card.maturity, CardMaturity.newCard);

    var c = await repo.review(card, fsrs.Rating.good);
    expect(c.isNew, isFalse);
    expect(c.reps, 1);
    expect(c.correct, 1);
    expect(c.due.isAfter(now), isTrue, reason: 'scheduled into the future');

    // Keep answering Good on schedule until the card graduates to review.
    for (var i = 0; i < 4 && c.fsrsState != 2; i++) {
      now = c.due.add(const Duration(minutes: 1));
      c = await repo.review(c, fsrs.Rating.good);
    }
    expect(c.fsrsState, 2, reason: 'graduated to review');
    expect(c.maturity, anyOf(CardMaturity.young, CardMaturity.mature));
  });

  test('Again counts as incorrect and a lapse once in review', () async {
    final deck = await repo.createDeck(name: 'D', color: 1);
    var c = await repo.createCard(deckId: deck.id, front: 'a', back: 'b');
    c = await repo.review(c, fsrs.Rating.easy);
    expect(c.fsrsState, 2);
    now = c.due.add(const Duration(hours: 1));
    c = await repo.review(c, fsrs.Rating.again);
    expect(c.incorrect, 1);
    expect(c.lapses, 1);
    expect(c.fsrsState, 3, reason: 'relearning');
  });

  test('preview gives increasing intervals from Again to Easy', () async {
    final deck = await repo.createDeck(name: 'D', color: 1);
    var c = await repo.createCard(deckId: deck.id, front: 'a', back: 'b');
    c = await repo.review(c, fsrs.Rating.easy);
    now = c.due;
    final p = repo.preview(c);
    expect(p[fsrs.Rating.again]!.isBefore(p[fsrs.Rating.hard]!), isTrue);
    expect(p[fsrs.Rating.hard]!.isBefore(p[fsrs.Rating.good]!) || p[fsrs.Rating.hard] == p[fsrs.Rating.good], isTrue);
    expect(p[fsrs.Rating.good]!.isBefore(p[fsrs.Rating.easy]!), isTrue);
  });

  test('practice never changes the schedule', () async {
    final deck = await repo.createDeck(name: 'D', color: 1);
    var c = await repo.createCard(deckId: deck.id, front: 'a', back: 'b');
    c = await repo.review(c, fsrs.Rating.good);
    final due = c.due;
    await repo.recordPractice(c, false);
    final after = (await repo.cards(deck.id)).single;
    expect(after.due, due);
    expect(after.incorrect, 1);
  });

  test('review queue: due first, new cards limited per day', () async {
    final deck = await repo.createDeck(name: 'D', color: 1);
    await repo.saveDeck(deck.copyWith(newPerDay: 2));
    for (var i = 0; i < 5; i++) {
      await repo.createCard(deckId: deck.id, front: 'f$i', back: 'b$i');
    }
    var q = await repo.reviewQueue(deckId: deck.id);
    expect(q.length, 2, reason: 'only 2 new per day');
    await repo.review(q.first, fsrs.Rating.good);
    q = await repo.reviewQueue(deckId: deck.id);
    expect(q.where((c) => c.isNew).length, 1, reason: 'one new card already started today');
  });

  test('deck summary counts are live', () async {
    final deck = await repo.createDeck(name: 'D', color: 1);
    await repo.createCard(deckId: deck.id, front: 'a', back: 'b');
    await repo.createCard(deckId: deck.id, front: 'c', back: 'd');
    final s = (await repo.watchDecks().first).single;
    expect(s.total, 2);
    expect(s.newCount, 2);
    expect(s.dueCount, 0);
  });
}
