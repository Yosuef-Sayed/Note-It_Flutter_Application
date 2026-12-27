import 'dart:async';
import 'dart:convert';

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

  /// Only with a plan that syncs files.
  static const attachments = 'attachments';

  /// Push/pull order: parents before children.
  static const all = [folders, tags, notes, tasks, completions, decks, cards, cardReviews, counters, attachments];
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
    // Replacing gives the entry a new number. An upload that is under way
    // removes only the number it read, so a change made meanwhile stays
    // queued.
    await _db
        .into(_db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(entity: entity, entityId: id, enqueuedAt: DateTime.now().toUtc()),
          mode: InsertMode.insertOrReplace,
        );
    _changes.add(null);
  }

  static const discardedKey = 'sync.discarded';

  /// A copy in the cloud that has to go: its file was deleted, or encrypted
  /// since. Removed after the next successful sync.
  Future<void> discard(String? cloudKey) async {
    if (cloudKey == null) return;
    await _db.setKv(discardedKey, jsonEncode({...await discarded(), cloudKey}.toList()));
  }

  Future<Set<String>> discarded() async =>
      (jsonDecode(await _db.getKv(discardedKey) ?? '[]') as List).cast<String>().toSet();

  /// Queues every existing synced row (first sign-in / re-enable).
  Future<void> enqueueEverything() async {
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      for (final t in SyncEntity.all) {
        await _db.customStatement(
          'INSERT OR IGNORE INTO sync_outbox(entity, entity_id, enqueued_at, attempts) SELECT ?, id, ?, 0 FROM $t',
          [t, now.millisecondsSinceEpoch ~/ 1000],
        );
      }
    });
    _changes.add(null);
  }

  /// Without sync, deletions are final immediately; with sync the tombstone
  /// must reach the server first.
  bool get keepTombstones => _enabled;
}
