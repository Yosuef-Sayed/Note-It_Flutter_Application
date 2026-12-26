import 'dart:async';

import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Names of synced entities; they match the Supabase table names.
abstract final class SyncEntity {
  static const folders = 'folders';
  static const tags = 'tags';
  static const notes = 'notes';
  static const tasks = 'tasks';
  static const completions = 'task_completions';
  static const decks = 'decks';
  static const cards = 'cards';
  static const cardReviews = 'card_reviews';
  static const counters = 'counters';

  /// Push/pull order: parents before children.
  static const all = [folders, tags, notes, tasks, completions, decks, cards, cardReviews, counters];
}

/// Records local changes in the outbox while cloud sync is enabled.
///
/// Rows coalesce on (entity, entityId) so editing a note 50 times offline
/// produces exactly one push of its latest state.
class ChangeTracker {
  ChangeTracker(this._db);
  final AppDatabase _db;

  static const _kSyncEnabled = 'sync.enabled';
  bool _enabled = false;
  final _changes = StreamController<void>.broadcast();

  /// Fires after any tracked change (the sync engine debounces this).
  Stream<void> get changes => _changes.stream;
  bool get enabled => _enabled;

  Future<void> load() async => apply({_kSyncEnabled: await _db.getKv(_kSyncEnabled) ?? ''});

  void apply(Map<String, String> kv) => _enabled = kv[_kSyncEnabled] == 'true';

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    await _db.setKv(_kSyncEnabled, value.toString());
  }

  Future<void> track(String entity, String id) async {
    if (!_enabled) return;
    await _db
        .into(_db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(entity: entity, entityId: id, enqueuedAt: DateTime.now().toUtc()),
          onConflict: DoUpdate(
            (old) => SyncOutboxCompanion(
              enqueuedAt: Value(DateTime.now().toUtc()),
              attempts: const Value(0),
              nextAttemptAt: const Value(null),
            ),
            target: [_db.syncOutbox.entity, _db.syncOutbox.entityId],
          ),
        );
    _changes.add(null);
  }

  /// Queues every existing synced row (first sign-in / re-enable).
  Future<void> enqueueEverything() async {
    final now = DateTime.now().toUtc();
    Future<void> queue(String entity, String table) => _db.customStatement(
      'INSERT OR IGNORE INTO sync_outbox(entity, entity_id, enqueued_at, attempts) '
      'SELECT ?, id, ?, 0 FROM $table',
      [entity, now.millisecondsSinceEpoch ~/ 1000],
    );
    await _db.transaction(() async {
      await queue(SyncEntity.folders, 'folders');
      await queue(SyncEntity.tags, 'tags');
      await queue(SyncEntity.notes, 'notes');
      await queue(SyncEntity.tasks, 'tasks');
      await queue(SyncEntity.completions, 'task_completions');
      await queue(SyncEntity.decks, 'decks');
      await queue(SyncEntity.cards, 'cards');
      await queue(SyncEntity.cardReviews, 'card_reviews');
      await queue(SyncEntity.counters, 'counters');
    });
    _changes.add(null);
  }

  /// Without sync, deletions are final immediately; with sync the tombstone
  /// must reach the server first.
  bool get keepTombstones => _enabled;
}
