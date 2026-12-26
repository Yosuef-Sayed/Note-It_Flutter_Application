import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart' hide Value;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/text_normalizer.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../notifications/notification_service.dart';

/// Build-time configuration. The publishable (anon) key is designed to be
/// public — Row Level Security enforces access — but it is still injected
/// via --dart-define-from-file so it never lives in source control.
/// The service-role key is never part of the app.
abstract final class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static bool get isConfigured => url.startsWith('https://') && anonKey.isNotEmpty;
}

/// Supabase session storage in the platform keystore/keychain instead of
/// plain shared preferences.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();
  static const _storage = FlutterSecureStorage();
  static const _key = 'noteit.supabase.session';

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => (await _storage.read(key: _key)) != null;
  @override
  Future<String?> accessToken() => _storage.read(key: _key);
  @override
  Future<void> persistSession(String persistSessionString) => _storage.write(key: _key, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

enum SyncStatus { off, idle, syncing, offline, error }

/// Offline-first synchronization of text data (notes, tasks, routines,
/// folders, tags). Media is never uploaded here.
class SyncService extends GetxService {
  final AppDatabase _db = sl<AppDatabase>();
  final ChangeTracker _tracker = sl<ChangeTracker>();

  final status = SyncStatus.off.obs;
  final userEmail = RxnString();
  final pending = 0.obs;
  final lastSynced = Rxn<DateTime>();

  StreamSubscription<void>? _changesSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  StreamSubscription<AuthState>? _authSub;
  Timer? _debounce;
  Timer? _periodic;
  Timer? _retry;
  int _failures = 0;
  bool _running = false;
  bool _online = true;

  static const _kLastSync = 'sync.lastSyncedAt';
  static String _kCursor(String e) => 'sync.cursor.$e';
  static const _batch = 100;

  bool get configured => SupabaseConfig.isConfigured;
  SupabaseClient get _client => Supabase.instance.client;

  String get statusLabel => switch (status.value) {
    SyncStatus.off => 'sync_status_off'.tr,
    SyncStatus.syncing => 'sync_status_syncing'.tr,
    SyncStatus.offline => 'sync_status_offline'.tr,
    SyncStatus.error => 'sync_status_error'.tr,
    SyncStatus.idle =>
      lastSynced.value == null ? 'never_synced'.tr : 'last_synced'.trWith({'time': Fmt.ago(lastSynced.value!)}),
  };

  Future<SyncService> init() async {
    if (!configured) return this;
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
      authOptions: const FlutterAuthClientOptions(localStorage: SecureSessionStorage()),
      debug: false,
    );
    final last = await _db.getKv(_kLastSync);
    if (last != null) lastSynced.value = DateTime.tryParse(last);
    _authSub = _client.auth.onAuthStateChange.listen((s) => _onAuth(s.session));
    _onAuth(_client.auth.currentSession);
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      final online = !r.contains(ConnectivityResult.none) || r.isEmpty;
      final cameBack = online && !_online;
      _online = online;
      if (!online && status.value != SyncStatus.off) status.value = SyncStatus.offline;
      if (cameBack) unawaited(syncNow());
    });
    _changesSub = _tracker.changes.listen((_) {
      _refreshPending();
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), () => syncNow());
    });
    return this;
  }

  void _onAuth(Session? session) {
    final user = session?.user;
    userEmail.value = user?.email;
    if (user == null) {
      status.value = SyncStatus.off;
      _periodic?.cancel();
      return;
    }
    _periodic?.cancel();
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => syncNow());
    unawaited(_startForUser(user.id));
  }

  /// On first sign-in for this account, upload everything that exists
  /// locally; nothing created before signing in is lost or left behind.
  Future<void> _startForUser(String uid) async {
    final previous = await _db.getKv('sync.userId');
    if (previous != uid) {
      if (previous != null) await _resetCursors();
      await _db.setKv('sync.userId', uid);
      await _tracker.setEnabled(true);
      await _tracker.enqueueEverything();
    } else if (!_tracker.enabled) {
      await _tracker.setEnabled(true);
    }
    await _refreshPending();
    await syncNow();
  }

  Future<void> _resetCursors() async {
    for (final e in SyncEntity.all) {
      await _db.deleteKv(_kCursor(e));
    }
    await _db.customStatement('UPDATE notes SET rev = 0');
    await _db.customStatement('UPDATE tasks SET rev = 0');
    await _db.customStatement('UPDATE folders SET rev = 0');
    await _db.customStatement('UPDATE tags SET rev = 0');
    await _db.customStatement('UPDATE task_completions SET rev = 0');
  }

  Future<void> _refreshPending() async {
    final c = _db.syncOutbox.id.count();
    pending.value = await (_db.selectOnly(_db.syncOutbox)..addColumns([c])).map((r) => r.read(c) ?? 0).getSingle();
  }

  // ---------------------------------------------------------------- auth

  Future<void> signUp(String email, String password) async {
    await _client.auth.signUp(email: email.trim(), password: password);
  }

  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> resetPassword(String email) => _client.auth.resetPasswordForEmail(email.trim());

  /// Signing out stops sync; local data stays on the device.
  Future<void> signOut() async {
    await _client.auth.signOut();
    await _tracker.setEnabled(false);
    await _db.delete(_db.syncOutbox).go();
    await _refreshPending();
  }

  /// Deletes the cloud account and synced data (server-side, service role).
  /// Local data on this device is kept.
  Future<void> deleteAccount() async {
    final r = await _client.functions.invoke('delete-account');
    if (r.status != 200) throw Exception('delete failed');
    await signOut();
  }

  /// Opt-in email reminders, stored server-side under RLS.
  Future<Map<String, dynamic>?> emailPrefs() async => await _client.from('notification_prefs').select().maybeSingle();

  Future<void> setEmailPrefs({
    required bool daily,
    required bool overdue,
    required String timezone,
    required int dailyMinute,
  }) => _client.from('notification_prefs').upsert({
    'email_daily': daily,
    'email_overdue': overdue,
    'timezone': timezone,
    'daily_minute': dailyMinute,
    'locale': Get.locale?.languageCode == 'ar' ? 'ar' : 'en',
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  });

  // ---------------------------------------------------------------- sync

  Future<void> syncNow() async {
    if (!configured || _running) return;
    if (_client.auth.currentUser == null) return;
    if (!_online) {
      status.value = SyncStatus.offline;
      return;
    }
    _running = true;
    status.value = SyncStatus.syncing;
    var changedLocally = false;
    try {
      await _push();
      changedLocally = await _pull();
      _failures = 0;
      lastSynced.value = DateTime.now().toUtc();
      await _db.setKv(_kLastSync, lastSynced.value!.toIso8601String());
      status.value = SyncStatus.idle;
    } catch (e) {
      if (kDebugMode) debugPrint('sync failed: ${e.runtimeType}');
      _failures++;
      status.value = _online ? SyncStatus.error : SyncStatus.offline;
      // Exponential backoff: 15s, 30s, 1m … capped at 15m.
      final delay = Duration(seconds: math.min(900, 15 * math.pow(2, _failures - 1).toInt()));
      _retry?.cancel();
      _retry = Timer(delay, syncNow);
    } finally {
      _running = false;
      await _refreshPending();
      if (changedLocally && Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
    }
  }

  Future<void> _push() async {
    // Bounded passes: conflict re-pushes need a second pass, but a row the
    // server keeps rejecting must never spin forever (it waits, parked,
    // until its attempt budget resets on a later edit).
    for (var pass = 0; pass < 6; pass++) {
      final rows =
          await (_db.select(_db.syncOutbox)
                ..where((o) => o.attempts.isSmallerThanValue(5))
                ..orderBy([(o) => OrderingTerm.asc(o.id)])
                ..limit(_batch))
              .get();
      if (rows.isEmpty) return;
      final byEntity = <String, List<OutboxRow>>{};
      for (final r in rows) {
        byEntity.putIfAbsent(r.entity, () => []).add(r);
      }
      for (final entry in byEntity.entries) {
        await _pushEntity(entry.key, entry.value);
      }
    }
  }

  Future<void> _pushEntity(String entity, List<OutboxRow> outbox) async {
    final payload = <Map<String, Object?>>[];
    final ids = <String>[];
    for (final o in outbox) {
      final row = await _localRow(entity, o.entityId);
      if (row == null) {
        // Row hard-deleted locally before it was ever pushed: nothing to do.
        await _dequeue(o, null);
        continue;
      }
      payload.add(row);
      ids.add(o.entityId);
    }
    if (payload.isEmpty) return;
    final res = await _client.rpc('push_changes', params: {'p_table': entity, 'p_rows': payload});
    final map = (res is Map) ? res : const {};
    final applied = {
      for (final a in (map['applied'] as List? ?? const [])) a['id'] as String: (a['rev'] as num).toInt(),
    };
    final conflicts = {
      for (final c in (map['conflicts'] as List? ?? const []))
        (c as Map)['id'] as String: Map<String, dynamic>.from(c['server'] as Map),
    };
    for (final o in outbox.where((o) => ids.contains(o.entityId))) {
      if (applied.containsKey(o.entityId)) {
        await _markPushed(entity, o, applied[o.entityId]!);
      } else if (conflicts.containsKey(o.entityId)) {
        await _resolveConflict(entity, o, conflicts[o.entityId]!);
      } else {
        // Rejected by the server (validation): keep it, retry later.
        await (_db.update(_db.syncOutbox)..where((x) => x.id.equals(o.id))).write(
          SyncOutboxCompanion(attempts: Value(o.attempts + 1), lastError: const Value('rejected')),
        );
      }
    }
  }

  Future<void> _dequeue(OutboxRow o, [Object? _]) => (_db.delete(
    _db.syncOutbox,
  )..where((x) => x.id.equals(o.id) & x.enqueuedAt.isSmallerOrEqualValue(o.enqueuedAt))).go();

  Future<void> _markPushed(String entity, OutboxRow o, int rev) async {
    final table = _tableName(entity);
    // Tombstones confirmed by the server can now be removed locally.
    await _db.customStatement('UPDATE $table SET rev = ? WHERE id = ?', [rev, o.entityId]);
    await _db.customStatement('DELETE FROM $table WHERE id = ? AND deleted_at IS NOT NULL', [o.entityId]);
    // Only dequeue if no newer edit was enqueued while we were pushing.
    await _dequeue(o, o.enqueuedAt);
  }

  /// Keeps both versions when content diverged; otherwise last writer wins.
  Future<void> _resolveConflict(String entity, OutboxRow o, Map<String, dynamic> server) async {
    final local = await _localRow(entity, o.entityId);
    final serverRev = (server['server_rev'] as num).toInt();
    if (local == null) {
      await _applyServerRow(entity, server);
      await _dequeue(o, null);
      return;
    }
    final localDeleted = local['deleted_at'] != null;
    final serverDeleted = server['deleted_at'] != null;
    bool differs(String k) => (local[k] ?? '') != (server[k] ?? '');
    final contentDiverged = switch (entity) {
      SyncEntity.notes => differs('title') || differs('body') || differs('plain_text'),
      SyncEntity.tasks => differs('title') || differs('notes'),
      _ => false,
    };

    if (localDeleted && !serverDeleted) {
      // Another device edited what we deleted: keep their edit.
      await _applyServerRow(entity, server);
      await _dequeue(o, null);
    } else if (serverDeleted && !localDeleted) {
      // We edited what another device deleted: our edit survives.
      await _forceRepush(entity, o, serverRev);
    } else if (contentDiverged && (entity == SyncEntity.notes || entity == SyncEntity.tasks)) {
      await _saveConflictCopy(entity, local);
      await _applyServerRow(entity, server);
      await _dequeue(o, null);
    } else {
      final localNewer = DateTime.parse(local['updated_at'] as String)
          .isAfter(DateTime.parse(server['updated_at'] as String));
      if (localNewer) {
        await _forceRepush(entity, o, serverRev);
      } else {
        await _applyServerRow(entity, server);
        await _dequeue(o, null);
      }
    }
  }

  Future<void> _forceRepush(String entity, OutboxRow o, int serverRev) async {
    await _db.customStatement('UPDATE ${_tableName(entity)} SET rev = ? WHERE id = ?', [serverRev, o.entityId]);
    // Stays in the outbox with the new base revision → next push applies.
  }

  Future<void> _saveConflictCopy(String entity, Map<String, Object?> local) async {
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();
    final suffix = ' ${'conflict_copy'.tr}';
    if (entity == SyncEntity.notes) {
      await _db
          .into(_db.notes)
          .insert(
            NotesCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              title: Value('${local['title'] ?? ''}$suffix'.trim()),
              body: Value(local['body'] as String? ?? ''),
              plainText: Value(local['plain_text'] as String? ?? ''),
              folderId: Value(local['folder_id'] as String?),
              tagIds: Value(jsonEncode(local['tag_ids'] ?? const [])),
              kind: Value((local['kind'] as num?)?.toInt() ?? 0),
              codeLanguage: Value(local['code_language'] as String?),
            ),
          );
      await _db.upsertSearch(
        entityId: id,
        entityType: 'note',
        title: TextNormalizer.normalize('${local['title'] ?? ''}'),
        body: TextNormalizer.normalize('${local['plain_text'] ?? ''}'),
      );
    } else {
      await _db
          .into(_db.tasks)
          .insert(
            TasksCompanion.insert(
              id: id,
              title: '${local['title'] ?? ''}$suffix'.trim(),
              createdAt: now,
              updatedAt: now,
              notes: Value(local['notes'] as String? ?? ''),
              dueDate: Value(local['due_date'] as String?),
              dueMinute: Value((local['due_minute'] as num?)?.toInt()),
              priority: Value((local['priority'] as num?)?.toInt() ?? 0),
            ),
          );
    }
    await _tracker.track(entity, id);
  }

  Future<bool> _pull() async {
    var changed = false;
    for (final entity in SyncEntity.all) {
      var cursor = int.tryParse(await _db.getKv(_kCursor(entity)) ?? '') ?? 0;
      while (true) {
        final rows = await _client
            .from(entity)
            .select()
            .gt('server_rev', cursor)
            .order('server_rev', ascending: true)
            .limit(500);
        if (rows.isEmpty) break;
        for (final r in rows) {
          final id = r['id'] as String;
          // Local unsynced edits win until pushed (conflicts handled on push).
          final queued = await (_db.select(
            _db.syncOutbox,
          )..where((o) => o.entity.equals(entity) & o.entityId.equals(id))).getSingleOrNull();
          if (queued == null) {
            await _applyServerRow(entity, r);
            changed = true;
          }
          cursor = math.max(cursor, (r['server_rev'] as num).toInt());
        }
        await _db.setKv(_kCursor(entity), '$cursor');
        if (rows.length < 500) break;
      }
    }
    return changed;
  }

  // ------------------------------------------------------------ mapping

  static String _tableName(String entity) => switch (entity) {
    SyncEntity.folders => 'folders',
    SyncEntity.tags => 'tags',
    SyncEntity.notes => 'notes',
    SyncEntity.tasks => 'tasks',
    SyncEntity.completions => 'task_completions',
    SyncEntity.decks => 'decks',
    SyncEntity.cards => 'cards',
    SyncEntity.cardReviews => 'card_reviews',
    SyncEntity.counters => 'counters',
    _ => throw ArgumentError(entity),
  };

  static String? _ts(DateTime? d) => d?.toUtc().toIso8601String();
  static DateTime? _dt(Object? v) => v is String ? DateTime.parse(v).toUtc() : null;

  Future<Map<String, Object?>?> _localRow(String entity, String id) async {
    switch (entity) {
      case SyncEntity.notes:
        final n = await (_db.select(_db.notes)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (n == null) return null;
        return {
          'id': n.id,
          'base_rev': n.rev,
          'title': n.title,
          'body': n.body,
          'plain_text': n.plainText,
          'folder_id': n.folderId,
          'tag_ids': jsonDecode(n.tagIds),
          'tint': n.tint,
          'is_pinned': n.isPinned,
          'is_favorite': n.isFavorite,
          'is_archived': n.isArchived,
          'source': n.source,
          'kind': n.kind,
          'code_language': n.codeLanguage,
          'font_size': n.fontSize,
          'sort_order': n.sortOrder,
          'source_capture_id': n.sourceCaptureId,
          'trashed_at': _ts(n.trashedAt),
          'created_at': _ts(n.createdAt),
          'updated_at': _ts(n.updatedAt),
          'deleted_at': _ts(n.deletedAt),
        };
      case SyncEntity.tasks:
        final t = await (_db.select(_db.tasks)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (t == null) return null;
        return {
          'id': t.id,
          'base_rev': t.rev,
          'title': t.title,
          'notes': t.notes,
          'priority': t.priority,
          'due_date': t.dueDate,
          'due_minute': t.dueMinute,
          'reminder_minutes_before': t.reminderMinutesBefore,
          'is_done': t.isDone,
          'completed_at': _ts(t.completedAt),
          'folder_id': t.folderId,
          'tag_ids': jsonDecode(t.tagIds),
          'parent_id': t.parentId,
          'sort_order': t.sortOrder,
          'recurrence': t.recurrence == null ? null : jsonDecode(t.recurrence!),
          'planned_for': t.plannedFor,
          'source_capture_id': t.sourceCaptureId,
          'urgency': t.urgency,
          'trashed_at': _ts(t.trashedAt),
          'created_at': _ts(t.createdAt),
          'updated_at': _ts(t.updatedAt),
          'deleted_at': _ts(t.deletedAt),
        };
      case SyncEntity.folders:
        final f = await (_db.select(_db.folders)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (f == null) return null;
        return {
          'id': f.id,
          'base_rev': f.rev,
          'name': f.name,
          'color': f.color,
          'icon': f.icon,
          'kind': f.kind,
          'sort_order': f.sortOrder,
          'created_at': _ts(f.createdAt),
          'updated_at': _ts(f.updatedAt),
          'deleted_at': _ts(f.deletedAt),
        };
      case SyncEntity.tags:
        final g = await (_db.select(_db.tags)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (g == null) return null;
        return {
          'id': g.id,
          'base_rev': g.rev,
          'name': g.name,
          'color': g.color,
          'sort_order': g.sortOrder,
          'created_at': _ts(g.createdAt),
          'updated_at': _ts(g.updatedAt),
          'deleted_at': _ts(g.deletedAt),
        };
      case SyncEntity.completions:
        final c = await (_db.select(_db.taskCompletions)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (c == null) return null;
        return {
          'id': c.id,
          'base_rev': c.rev,
          'task_id': c.taskId,
          'occurrence_date': c.occurrenceDate,
          'completed_at': _ts(c.completedAt),
          'created_at': _ts(c.createdAt),
          'updated_at': _ts(c.updatedAt),
          'deleted_at': _ts(c.deletedAt),
        };
      case SyncEntity.decks:
        final d = await (_db.select(_db.decks)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (d == null) return null;
        return {
          'id': d.id,
          'base_rev': d.rev,
          'name': d.name,
          'description': d.description,
          'color': d.color,
          'icon': d.icon,
          'folder_id': d.folderId,
          'tag_ids': jsonDecode(d.tagIds),
          'is_archived': d.isArchived,
          'sort_order': d.sortOrder,
          'new_per_day': d.newPerDay,
          'created_at': _ts(d.createdAt),
          'updated_at': _ts(d.updatedAt),
          'deleted_at': _ts(d.deletedAt),
        };
      case SyncEntity.cards:
        final c = await (_db.select(_db.cards)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (c == null) return null;
        return {
          'id': c.id,
          'base_rev': c.rev,
          'deck_id': c.deckId,
          'front': c.front,
          'back': c.back,
          'tag_ids': jsonDecode(c.tagIds),
          'sort_order': c.sortOrder,
          'is_suspended': c.isSuspended,
          'fsrs_state': c.fsrsState,
          'step': c.step,
          'stability': c.stability,
          'difficulty': c.difficulty,
          'due': _ts(c.due),
          'last_review': _ts(c.lastReview),
          'reps': c.reps,
          'lapses': c.lapses,
          'correct': c.correct,
          'incorrect': c.incorrect,
          'created_at': _ts(c.createdAt),
          'updated_at': _ts(c.updatedAt),
          'deleted_at': _ts(c.deletedAt),
        };
      case SyncEntity.cardReviews:
        final r = await (_db.select(_db.cardReviews)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (r == null) return null;
        return {
          'id': r.id,
          'base_rev': r.rev,
          'card_id': r.cardId,
          'deck_id': r.deckId,
          'rating': r.rating,
          'state_before': r.stateBefore,
          'reviewed_at': _ts(r.reviewedAt),
          'due_after': _ts(r.dueAfter),
          'duration_ms': r.durationMs,
          'created_at': _ts(r.createdAt),
          'updated_at': _ts(r.updatedAt),
          'deleted_at': _ts(r.deletedAt),
        };
      case SyncEntity.counters:
        final k = await (_db.select(_db.counters)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (k == null) return null;
        return {
          'id': k.id,
          'base_rev': k.rev,
          'name': k.name,
          'description': k.description,
          'icon': k.icon,
          'color': k.color,
          'target': k.target,
          'count': k.count,
          'step': k.step,
          'sort_order': k.sortOrder,
          'completed_at': _ts(k.completedAt),
          'created_at': _ts(k.createdAt),
          'updated_at': _ts(k.updatedAt),
          'deleted_at': _ts(k.deletedAt),
        };
    }
    return null;
  }

  /// Writes a server row locally without touching the outbox.
  Future<void> _applyServerRow(String entity, Map<String, dynamic> r) async {
    final id = r['id'] as String;
    final rev = (r['server_rev'] as num).toInt();
    final deleted = r['deleted_at'] != null;
    final table = _tableName(entity);
    if (deleted) {
      await _db.customStatement('DELETE FROM $table WHERE id = ?', [id]);
      await _db.removeSearch(id);
      return;
    }
    final created = _dt(r['created_at']) ?? DateTime.now().toUtc();
    final updated = _dt(r['updated_at']) ?? created;
    String ids(Object? v) => jsonEncode(v is List ? v.whereType<String>().toList() : const <String>[]);
    switch (entity) {
      case SyncEntity.notes:
        await _db
            .into(_db.notes)
            .insertOnConflictUpdate(
              NotesCompanion.insert(
                id: id,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                title: Value(r['title'] as String? ?? ''),
                body: Value(r['body'] as String? ?? ''),
                plainText: Value(r['plain_text'] as String? ?? ''),
                folderId: Value(r['folder_id'] as String?),
                tagIds: Value(ids(r['tag_ids'])),
                tint: Value((r['tint'] as num?)?.toInt() ?? 0),
                isPinned: Value(r['is_pinned'] == true),
                isFavorite: Value(r['is_favorite'] == true),
                isArchived: Value(r['is_archived'] == true),
                source: Value((r['source'] as num?)?.toInt() ?? 0),
                kind: Value((r['kind'] as num?)?.toInt() ?? 0),
                codeLanguage: Value(r['code_language'] as String?),
                fontSize: Value((r['font_size'] as num?)?.toDouble()),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
                sourceCaptureId: Value(r['source_capture_id'] as String?),
                trashedAt: Value(_dt(r['trashed_at'])),
              ),
            );
        await _db.upsertSearch(
          entityId: id,
          entityType: 'note',
          title: TextNormalizer.normalize(r['title'] as String? ?? ''),
          body: TextNormalizer.normalize(r['plain_text'] as String? ?? ''),
        );
      case SyncEntity.tasks:
        final rec = r['recurrence'];
        await _db
            .into(_db.tasks)
            .insertOnConflictUpdate(
              TasksCompanion.insert(
                id: id,
                title: r['title'] as String? ?? '',
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                notes: Value(r['notes'] as String? ?? ''),
                priority: Value((r['priority'] as num?)?.toInt() ?? 0),
                dueDate: Value(r['due_date'] as String?),
                dueMinute: Value((r['due_minute'] as num?)?.toInt()),
                reminderMinutesBefore: Value((r['reminder_minutes_before'] as num?)?.toInt()),
                isDone: Value(r['is_done'] == true),
                completedAt: Value(_dt(r['completed_at'])),
                folderId: Value(r['folder_id'] as String?),
                tagIds: Value(ids(r['tag_ids'])),
                parentId: Value(r['parent_id'] as String?),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
                recurrence: Value(rec == null ? null : jsonEncode(rec)),
                plannedFor: Value(r['planned_for'] as String?),
                sourceCaptureId: Value(r['source_capture_id'] as String?),
                urgency: Value((r['urgency'] as num?)?.toInt() ?? 0),
                trashedAt: Value(_dt(r['trashed_at'])),
              ),
            );
        await _db.upsertSearch(
          entityId: id,
          entityType: 'task',
          title: TextNormalizer.normalize(r['title'] as String? ?? ''),
          body: TextNormalizer.normalize(r['notes'] as String? ?? ''),
        );
      case SyncEntity.folders:
        await _db
            .into(_db.folders)
            .insertOnConflictUpdate(
              FoldersCompanion.insert(
                id: id,
                name: (r['name'] as String? ?? 'Folder'),
                color: (r['color'] as num?)?.toInt() ?? 0xFF6E5BF5,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                icon: Value(r['icon'] as String? ?? 'folder'),
                kind: Value((r['kind'] as num?)?.toInt() ?? 2),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
              ),
            );
      case SyncEntity.tags:
        await _db
            .into(_db.tags)
            .insertOnConflictUpdate(
              TagsCompanion.insert(
                id: id,
                name: r['name'] as String? ?? 'tag',
                color: (r['color'] as num?)?.toInt() ?? 0xFF6E5BF5,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
              ),
            );
      case SyncEntity.completions:
        await _db
            .into(_db.taskCompletions)
            .insertOnConflictUpdate(
              TaskCompletionsCompanion.insert(
                id: id,
                taskId: r['task_id'] as String,
                occurrenceDate: r['occurrence_date'] as String,
                completedAt: _dt(r['completed_at']) ?? updated,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
              ),
            );
      case SyncEntity.decks:
        await _db
            .into(_db.decks)
            .insertOnConflictUpdate(
              DecksCompanion.insert(
                id: id,
                name: r['name'] as String? ?? 'Deck',
                color: (r['color'] as num?)?.toInt() ?? 0xFF6E5BF5,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                description: Value(r['description'] as String? ?? ''),
                icon: Value(r['icon'] as String? ?? 'style'),
                folderId: Value(r['folder_id'] as String?),
                tagIds: Value(ids(r['tag_ids'])),
                isArchived: Value(r['is_archived'] == true),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
                newPerDay: Value((r['new_per_day'] as num?)?.toInt() ?? 20),
              ),
            );
      case SyncEntity.cards:
        await _db
            .into(_db.cards)
            .insertOnConflictUpdate(
              CardsCompanion.insert(
                id: id,
                deckId: r['deck_id'] as String,
                front: r['front'] as String? ?? '',
                back: r['back'] as String? ?? '',
                due: _dt(r['due']) ?? updated,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                tagIds: Value(ids(r['tag_ids'])),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
                isSuspended: Value(r['is_suspended'] == true),
                fsrsState: Value((r['fsrs_state'] as num?)?.toInt() ?? 1),
                step: Value((r['step'] as num?)?.toInt()),
                stability: Value((r['stability'] as num?)?.toDouble()),
                difficulty: Value((r['difficulty'] as num?)?.toDouble()),
                lastReview: Value(_dt(r['last_review'])),
                reps: Value((r['reps'] as num?)?.toInt() ?? 0),
                lapses: Value((r['lapses'] as num?)?.toInt() ?? 0),
                correct: Value((r['correct'] as num?)?.toInt() ?? 0),
                incorrect: Value((r['incorrect'] as num?)?.toInt() ?? 0),
              ),
            );
        await _db.upsertSearch(
          entityId: id,
          entityType: 'card',
          title: TextNormalizer.normalize(r['front'] as String? ?? ''),
          body: TextNormalizer.normalize(r['back'] as String? ?? ''),
        );
      case SyncEntity.cardReviews:
        await _db
            .into(_db.cardReviews)
            .insertOnConflictUpdate(
              CardReviewsCompanion.insert(
                id: id,
                cardId: r['card_id'] as String,
                deckId: r['deck_id'] as String,
                rating: (r['rating'] as num).toInt(),
                stateBefore: (r['state_before'] as num?)?.toInt() ?? 0,
                reviewedAt: _dt(r['reviewed_at']) ?? created,
                dueAfter: _dt(r['due_after']) ?? created,
                durationMs: Value((r['duration_ms'] as num?)?.toInt()),
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
              ),
            );
      case SyncEntity.counters:
        await _db
            .into(_db.counters)
            .insertOnConflictUpdate(
              CountersCompanion.insert(
                id: id,
                name: r['name'] as String? ?? 'Counter',
                color: (r['color'] as num?)?.toInt() ?? 0xFF14A896,
                createdAt: created,
                updatedAt: updated,
                rev: Value(rev),
                description: Value(r['description'] as String? ?? ''),
                icon: Value(r['icon'] as String? ?? 'touch_app'),
                target: Value((r['target'] as num?)?.toInt()),
                count: Value((r['count'] as num?)?.toInt() ?? 0),
                step: Value((r['step'] as num?)?.toInt() ?? 1),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
                completedAt: Value(_dt(r['completed_at'])),
              ),
            );
    }
  }

  @override
  void onClose() {
    _changesSub?.cancel();
    _connSub?.cancel();
    _authSub?.cancel();
    _debounce?.cancel();
    _periodic?.cancel();
    _retry?.cancel();
    super.onClose();
  }
}
