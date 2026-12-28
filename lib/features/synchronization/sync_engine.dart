import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/text_normalizer.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../data_portability/table_snapshot.dart';
import '../privacy/vault_service.dart';
import 'cloud_api.dart';

/// What one round of syncing came to.
class SyncReport {
  /// Something on this device changed.
  bool changed = false;

  /// The plan's space for text is used up; some changes are waiting.
  bool full = false;

  /// This phone's private space has another key than the account's.
  bool otherVault = false;

  /// Files here that were replaced or deleted elsewhere.
  final staleFiles = <String>[];
}

/// Exchanges rows with the account: sends what changed here, then fetches
/// what changed elsewhere. Knows nothing about sign-in, timers or screens.
///
/// Rules that keep people's words safe:
///  * a change leaves the queue only once the server has confirmed it;
///  * two different texts of one note, task or card are both kept;
///  * an edit wins over a deletion;
///  * a note that is open in the editor isn't replaced under the cursor;
///  * a locked note is only ever sent encrypted.
class SyncEngine {
  SyncEngine(this._db, this._tracker, this._api, {VaultService? vault, this.conflictSuffix = _noSuffix})
    : _vaultOrNull = vault;

  final AppDatabase _db;
  final ChangeTracker _tracker;
  final CloudApi _api;
  final VaultService? _vaultOrNull;
  VaultService get _vault => _vaultOrNull ?? VaultService.to;

  /// Added to the title of the second version after a conflict.
  final String Function() conflictSuffix;
  static String _noSuffix() => '';

  /// Notes being edited right now.
  static final openNotes = <String>{};

  /// Whether files take part. Without it only files stored in the cloud
  /// earlier are kept up to date.
  bool withFiles = false;

  static const _batch = 100, _batchBytes = 1500000, _page = 200;
  static const maxAttempts = 6;
  static const _kVault = 'sync.vault', _kLater = 'sync.later';
  static String cursorKey(String entity) => 'sync.cursor.$entity';

  /// Columns that only mean something on this device.
  static const _localOnly = {'rev', 'relative_path', 'remote_key'};

  /// Where people write: different versions are kept side by side.
  static const _texts = {
    SyncEntity.notes: ['title', 'body', 'plain_text', 'cipher'],
    SyncEntity.tasks: ['title', 'notes'],
    SyncEntity.cards: ['front', 'back'],
  };

  late final Map<String, TableSnapshot> _tables = {
    for (final t in TableSnapshot.all(_db))
      if (t.entity != null) t.entity!: t,
  };

  Future<SyncReport> run() async {
    final report = SyncReport();
    await _syncVault(report);
    await _push(report);
    await _pull(report);
    return report;
  }

  // ---------------------------------------------------- the first connection

  static const _named = {
    SyncEntity.folders: ['notes', 'tasks', 'decks'],
    SyncEntity.tags: ['notes', 'tasks', 'decks', 'cards'],
  };

  static String _nameKey(Map<Object?, Object?> r) =>
      '${TextNormalizer.normalize('${r['name'] ?? ''}').trim()}|${r['kind'] ?? ''}|${r['lock'] ?? ''}';

  /// Connects this phone to an account and queues everything on it.
  ///
  /// Folders and tags of the same name here and there become one, so that
  /// nobody ends up with two of each. The account is asked first; what then
  /// happens here happens in one step, together with [alongside].
  Future<void> addToAccount({required Future<void> Function() alongside}) async {
    final theirs = <String, Map<String, String>>{};
    for (final entity in _named.keys) {
      final names = theirs[entity] = {};
      await _pages(entity, (rows) async {
        for (final r in rows) {
          if (r['deleted_at'] == null && TableSnapshot.isId(r['id']))
            names.putIfAbsent(_nameKey(r), () => '${r['id']}');
        }
      });
    }
    await _db.transaction(() async {
      await forgetServer();
      for (final MapEntry(key: entity, value: uses) in _named.entries) {
        final mine = [for (final r in await _db.customSelect('SELECT * FROM $entity').get()) r.data];
        final ids = {for (final r in mine) r['id']};
        for (final r in mine) {
          final to = theirs[entity]![_nameKey(r)], from = r['id']! as String;
          if (to == null || ids.contains(to)) continue;
          for (final t in uses) {
            await (entity == SyncEntity.folders
                ? _run('UPDATE $t SET folder_id = ? WHERE folder_id = ?', [to, from], t)
                : _run("UPDATE $t SET tag_ids = replace(tag_ids, ?, ?) WHERE instr(tag_ids, ?) > 0", [
                    from,
                    to,
                    from,
                  ], t));
          }
          await _run('UPDATE $entity SET id = ? WHERE id = ?', [to, from], entity);
          ids.add(to);
        }
      }
      await alongside();
    });
  }

  Future<int> _pages(String entity, Future<void> Function(List<Map<String, dynamic>> rows) use) async {
    var cursor = 0;
    while (true) {
      final rows = await _api.pull(entity, after: cursor, limit: _page);
      if (rows.isEmpty) return cursor;
      await use(rows);
      for (final r in rows) {
        cursor = math.max(cursor, (r['server_rev'] as num).toInt());
      }
      if (rows.length < _page) return cursor;
    }
  }

  /// Makes this phone hold what the account holds, and nothing else of the
  /// synced kinds.
  ///
  /// Everything is fetched into [stage] first. Only then is it put in place,
  /// in one step: whatever goes wrong before leaves this phone as it was.
  /// [alongside] is part of that step.
  Future<SyncReport> replaceWithAccount(File stage, {required Future<void> Function() alongside}) async {
    final report = SyncReport();
    final vault = await _api.vault();
    final cursors = <String, int>{};
    final out = stage.openWrite();
    try {
      for (final entity in SyncEntity.all) {
        cursors[entity] = await _pages(entity, (rows) async {
          for (final r in rows) {
            out.writeln(jsonEncode([entity, r]));
          }
          await out.flush();
        });
      }
    } finally {
      await out.close();
    }

    await _db.transaction(() async {
      // Files both sides have needn't be fetched again.
      final files = {
        for (final r in await _db.customSelect("SELECT id, sha256, relative_path FROM attachments").get())
          if (r.data['relative_path'] != '') r.data['id']! as String: r.data,
      };
      await forgetServer();
      for (final e in SyncEntity.all) {
        await _run('DELETE FROM $e', const [], e);
      }
      await _db.customStatement('DELETE FROM note_revisions');
      await _db.customStatement('DELETE FROM counter_events');
      await _db.customStatement('DELETE FROM search_index');
      await for (final line in stage.openRead().transform(utf8.decoder).transform(const LineSplitter())) {
        final [String entity, Map<String, dynamic> row] = jsonDecode(line) as List;
        if (row['deleted_at'] == null) await _apply(entity, row, report);
      }
      for (final MapEntry(key: id, value: f) in files.entries) {
        final now = await _raw(SyncEntity.attachments, id);
        if (now != null && now['sha256'] == f['sha256']) {
          await _run('UPDATE attachments SET relative_path = ? WHERE id = ?', [
            f['relative_path'],
            id,
          ], SyncEntity.attachments);
        } else {
          report.staleFiles.add(f['relative_path']! as String);
        }
      }
      for (final MapEntry(key: entity, value: n) in cursors.entries) {
        await _db.setKv(cursorKey(entity), '$n');
      }
      await alongside();
    });
    report.changed = true;
    if (vault != null && _vault.id != vault['id']) {
      await _vault.replaceWith({...vault, 'recoverySalt': vault['recovery_salt']});
    }
    return report;
  }

  /// Another account: nothing here has been sent to it yet.
  Future<void> forgetServer() => _db.transaction(() async {
    for (final e in SyncEntity.all) {
      await _db.deleteKv(cursorKey(e));
      await _db.customStatement('UPDATE $e SET rev = 0');
      // Deletions the previous account was still to hear about.
      await _db.customStatement('DELETE FROM $e WHERE deleted_at IS NOT NULL');
    }
    // Files that are only in the other account stay there.
    await _db.customStatement("DELETE FROM attachments WHERE relative_path = ''");
    await _db.customStatement('UPDATE attachments SET remote_key = NULL');
    await _db.deleteKv(_kVault);
    await _db.deleteKv(_kLater);
    await _db.deleteKv(ChangeTracker.discardedKey);
    await _db.delete(_db.syncOutbox).go();
  });

  /// Gives changes the server refused another chance, e.g. on a larger plan.
  Future<void> retryRefused() =>
      _db.update(_db.syncOutbox).write(const SyncOutboxCompanion(attempts: Value(0), nextAttemptAt: Value(null)));

  // -------------------------------------------------------- private space

  Future<void> _syncVault(SyncReport report) async {
    final server = await _api.vault();
    final local = _vault.portable;
    Map<String, Object?> toServer(Map<String, Object?> v) => {
      'id': v['id'],
      'v': v['v'] ?? 1,
      'recovery_salt': v['recoverySalt'],
      'recovery': v['recovery'],
    };
    Map<String, Object?> toLocal(Map<String, dynamic> v) => {
      'id': v['id'],
      'v': v['v'],
      'recoverySalt': v['recovery_salt'],
      'recovery': v['recovery'],
    };
    if (server == null) {
      if (local == null) return;
      await _api.saveVault(toServer(local));
      return _db.setKv(_kVault, '${local['recovery']}');
    }
    if (local == null) {
      await _vault.adopt(toLocal(server));
      return _db.setKv(_kVault, '${server['recovery']}');
    }
    if (local['id'] != server['id']) {
      report.otherVault = true;
      return;
    }
    if (local['recovery'] == server['recovery']) return _db.setKv(_kVault, '${server['recovery']}');
    // Someone asked for a new recovery code: here, or on another device?
    if (await _db.getKv(_kVault) == server['recovery']) {
      await _api.saveVault(toServer(local));
      await _db.setKv(_kVault, '${local['recovery']}');
    } else {
      await _vault.takeRecovery(toLocal(server));
      await _db.setKv(_kVault, '${server['recovery']}');
    }
  }

  // ------------------------------------------------------------- sending

  Future<void> _push(SyncReport report) async {
    // A conflict can put a row back into the queue, so there is more than one
    // pass; a limit, because no row may keep this going forever.
    for (var pass = 0; pass < 50; pass++) {
      final now = DateTime.now().toUtc();
      final queue =
          await (_db.select(_db.syncOutbox)
                ..where(
                  (o) =>
                      o.attempts.isSmallerThanValue(maxAttempts) &
                      (o.nextAttemptAt.isNull() | o.nextAttemptAt.isSmallerOrEqualValue(now)),
                )
                ..orderBy([(o) => OrderingTerm.asc(o.id)])
                ..limit(_batch))
              .get();
      if (queue.isEmpty) return;
      for (final entity in SyncEntity.all) {
        final mine = queue.where((o) => o.entity == entity).toList();
        if (mine.isNotEmpty) await _pushTable(entity, mine, report);
      }
      // Left over from an app version that synced other tables.
      final unknown = queue.where((o) => !SyncEntity.all.contains(o.entity)).map((o) => o.id);
      if (unknown.isNotEmpty) await (_db.delete(_db.syncOutbox)..where((o) => o.id.isIn(unknown))).go();
    }
  }

  Future<void> _pushTable(String entity, List<OutboxRow> queue, SyncReport report) async {
    var rows = <Map<String, Object?>>[], sent = <OutboxRow>[];
    var bytes = 0;
    Future<void> send() async {
      if (rows.isEmpty) return;
      final answer = await _api.push(entity, rows);
      final byId = {for (final r in rows) r['id']! as String: r};
      for (final o in sent) {
        await _settle(entity, o, byId[o.entityId]!, answer, report);
      }
      rows = [];
      sent = [];
      bytes = 0;
    }

    for (final o in queue) {
      final row = await _local(entity, o.entityId);
      if (row == null) {
        // Created and deleted before it was ever sent.
        await _done(o);
        continue;
      }
      if (!_mayLeave(entity, row, report)) {
        await _later(o, const Duration(hours: 1));
        continue;
      }
      final size = utf8.encode(jsonEncode(row)).length;
      if (bytes + size > _batchBytes) await send();
      rows.add(row);
      sent.add(o);
      bytes += size;
    }
    await send();
  }

  bool _mayLeave(String entity, Map<String, Object?> row, SyncReport report) {
    if (entity == SyncEntity.notes) {
      final locked = (row['lock']! as int) > 0 || row['cipher'] != null;
      if (!locked || row['deleted_at'] != null) return true;
      return row['cipher'] != null && !report.otherVault;
    }
    if (entity == SyncEntity.attachments) return withFiles || (row['base_rev']! as int) > 0;
    return true;
  }

  Future<void> _settle(
    String entity,
    OutboxRow o,
    Map<String, Object?> sent,
    Map<String, dynamic> answer,
    SyncReport report,
  ) async {
    Map? find(String list) =>
        (answer[list] as List? ?? const []).cast<Map>().firstWhereOrNull((e) => e['id'] == o.entityId);
    if (find('applied') case final ok?) {
      if (sent['deleted_at'] != null) {
        await _run('DELETE FROM $entity WHERE id = ? AND deleted_at IS NOT NULL', [o.entityId], entity);
      } else {
        await _db.customStatement('UPDATE $entity SET rev = ? WHERE id = ?', [(ok['rev'] as num).toInt(), o.entityId]);
      }
      return _done(o);
    }
    if (find('conflicts') case final c? when c['server'] is Map) {
      return _resolve(entity, o, Map<String, dynamic>.from(c['server'] as Map), report);
    }
    // Refused. Kept, and tried again later: at longer and longer intervals,
    // or when the plan has room.
    if (find('rejected')?['code'] == 'full') {
      report.full = true;
      return _later(o, const Duration(hours: 6));
    }
    final n = o.attempts + 1;
    return _later(o, Duration(minutes: math.pow(4, n).toInt()), attempts: n);
  }

  Future<void> _done(OutboxRow o) => (_db.delete(_db.syncOutbox)..where((x) => x.id.equals(o.id))).go();

  Future<void> _later(OutboxRow o, Duration wait, {int? attempts}) =>
      (_db.update(_db.syncOutbox)..where((x) => x.id.equals(o.id))).write(
        SyncOutboxCompanion(
          nextAttemptAt: Value(DateTime.now().toUtc().add(wait)),
          attempts: attempts == null ? const Value.absent() : Value(attempts),
        ),
      );

  Future<void> _resolve(String entity, OutboxRow o, Map<String, dynamic> server, SyncReport report) async {
    final local = await _local(entity, o.entityId);
    final serverRev = (server['server_rev'] as num).toInt();
    final here = local != null && local['deleted_at'] == null, there = server['deleted_at'] == null;

    // Sent again on the next pass, now based on the server's row.
    Future<void> mineWins() => _db.customStatement('UPDATE $entity SET rev = ? WHERE id = ?', [serverRev, o.entityId]);
    Future<void> theirsWins() async {
      await _apply(entity, server, report);
      await _done(o);
    }

    if (!here) return theirsWins();
    if (!there) return mineWins();
    final differs = (_texts[entity] ?? const []).any((k) => (local[k] ?? '') != (server[k] ?? ''));
    if (differs) {
      if (entity == SyncEntity.notes && openNotes.contains(o.entityId)) {
        // The editor goes on with the version on screen, so the other one
        // becomes the copy.
        final theirs = _values(entity, server, isNew: true);
        if (theirs != null) await _keepCopy(entity, theirs);
        return mineWins();
      }
      await _keepCopy(entity, (await _raw(entity, o.entityId))!);
      return theirsWins();
    }
    // Of a file, the encrypted form: whoever locked the note meant it.
    if (entity == SyncEntity.attachments && local['is_encrypted'] != server['is_encrypted']) {
      return local['is_encrypted'] == true ? mineWins() : theirsWins();
    }
    final mine = DateTime.parse(local['updated_at']! as String),
        theirs = DateTime.parse(server['updated_at'] as String);
    return mine.isBefore(theirs) ? theirsWins() : mineWins();
  }

  /// One of two versions as a note, task or card of its own.
  Future<void> _keepCopy(String entity, Map<String, Object?> row) async {
    final copy = {...row, 'id': const Uuid().v4(), 'rev': 0};
    if (entity != SyncEntity.cards && copy['cipher'] == null) {
      copy['title'] = '${copy['title'] ?? ''} ${conflictSuffix()}'.trim();
    }
    await _write(entity, copy, isNew: true);
    await _index(entity, copy);
    await _tracker.track(entity, copy['id']! as String);
  }

  // ----------------------------------------------------------- fetching

  Future<void> _pull(SyncReport report) async {
    await _pullPostponed(report);
    for (final entity in SyncEntity.all) {
      var cursor = int.tryParse(await _db.getKv(cursorKey(entity)) ?? '') ?? 0;
      while (true) {
        final rows = await _api.pull(entity, after: cursor, limit: _page);
        if (rows.isEmpty) break;
        await _db.transaction(() async {
          for (final r in rows) {
            await _receive(entity, r, report);
            cursor = math.max(cursor, (r['server_rev'] as num).toInt());
          }
          await _db.setKv(cursorKey(entity), '$cursor');
        });
        if (rows.length < _page) break;
      }
    }
  }

  Future<void> _receive(String entity, Map<String, dynamic> r, SyncReport report) async {
    final id = r['id'] as String;
    final queued = await (_db.select(
      _db.syncOutbox,
    )..where((o) => o.entity.equals(entity) & o.entityId.equals(id))).getSingleOrNull();
    // Changed here as well: sorted out when this device's change is sent.
    if (queued != null) return;
    // This device's own change, coming back.
    if ((await _raw(entity, id))?['rev'] == r['server_rev']) return;
    if (entity == SyncEntity.notes && openNotes.contains(id)) return _postpone(entity, id);
    if (entity == SyncEntity.attachments && await _notReady(r)) return _postpone(entity, id);
    await _apply(entity, r, report);
  }

  /// The row is ahead of its file: the other device hasn't finished sending
  /// it. Until then the copy here is kept.
  Future<bool> _notReady(Map<String, dynamic> r) async {
    if (r['deleted_at'] != null) return false;
    final here = await _raw(SyncEntity.attachments, r['id'] as String);
    if (here == null || here['relative_path'] == '' || here['sha256'] == r['sha256']) return false;
    return !_stored(r);
  }

  static bool _stored(Map<String, dynamic> r) {
    final key = r['object_key'], sha = '${r['sha256']}';
    return key is String && sha.length == 64 && key.endsWith('/${sha.substring(0, 32)}');
  }

  Future<void> _postpone(String entity, String id) async {
    final list = await _postponed();
    if (list.any((e) => e.$1 == entity && e.$2 == id)) return;
    await _savePostponed([...list, (entity, id)]);
  }

  Future<List<(String, String)>> _postponed() async => [
    for (final e in jsonDecode(await _db.getKv(_kLater) ?? '[]') as List) ((e as List)[0] as String, e[1] as String),
  ];

  Future<void> _savePostponed(List<(String, String)> l) => _db.setKv(
    _kLater,
    jsonEncode([
      for (final e in l) [e.$1, e.$2],
    ]),
  );

  Future<void> _pullPostponed(SyncReport report) async {
    final list = await _postponed();
    if (list.isEmpty) return;
    await _savePostponed(const []);
    for (final entity in {for (final e in list) e.$1}) {
      final ids = [
        for (final e in list)
          if (e.$1 == entity) e.$2,
      ];
      for (final r in await _api.rows(entity, ids)) {
        await _receive(entity, r, report);
      }
    }
  }

  // ----------------------------------------------------------- local rows

  Future<Map<String, Object?>?> _raw(String entity, String id) async =>
      (await _db.customSelect('SELECT * FROM $entity WHERE id = ?', variables: [Variable(id)]).getSingleOrNull())?.data;

  /// The row as it goes to the server.
  Future<Map<String, Object?>?> _local(String entity, String id) async {
    final row = await _raw(entity, id);
    if (row == null) return null;
    final t = _tables[entity]!;
    return {
      'base_rev': row['rev'],
      for (final c in t.table.$columns)
        if (!_localOnly.contains(c.name)) c.name: t.toJson(c, row[c.name]),
      if (entity == SyncEntity.notes) 'vault_id': row['cipher'] == null ? null : _vault.id,
    };
  }

  Future<void> _run(String sql, List<Object?> args, String entity) =>
      _db.customUpdate(sql, variables: [for (final a in args) Variable(a)], updates: {_tables[entity]!.table});

  /// Makes a row here equal to the server's, without queueing it.
  Future<void> _apply(String entity, Map<String, dynamic> server, SyncReport report) async {
    final id = server['id'];
    if (!TableSnapshot.isId(id)) return;
    report.changed = true;
    if (server['deleted_at'] != null) return _remove(entity, id as String, report);

    final before = await _raw(entity, id as String);
    final values = _values(entity, server, isNew: before == null);
    if (values == null) return;
    if (entity == SyncEntity.completions) {
      await _run('DELETE FROM $entity WHERE task_id = ? AND occurrence_date = ? AND id <> ?', [
        values['task_id'],
        values['occurrence_date'],
        id,
      ], entity);
    }
    if (entity == SyncEntity.attachments) {
      values['remote_key'] = _stored(server) ? server['object_key'] : null;
      if (before == null) {
        values['relative_path'] = '';
      } else if (before['sha256'] != values['sha256'] && before['relative_path'] != '') {
        // Another version, e.g. encrypted since. It is in the cloud (see
        // _notReady); the file here is out of date.
        report.staleFiles.add(before['relative_path']! as String);
        values['relative_path'] = '';
      }
    }
    await _write(entity, values, isNew: before == null);
    await _index(entity, {...?before, ...values});
  }

  /// The server's row in this database's terms. Every value has to fit its
  /// column; null when a new row can't be made of it.
  Map<String, Object?>? _values(String entity, Map<String, dynamic> server, {required bool isNew}) {
    final t = _tables[entity]!;
    final values = <String, Object?>{'rev': (server['server_rev'] as num).toInt(), 'deleted_at': null};
    for (final c in t.table.$columns) {
      if (values.containsKey(c.name) || _localOnly.contains(c.name) || !server.containsKey(c.name)) continue;
      final v = t.fromJson(c, server[c.name]);
      if (v != null || c.$nullable) {
        values[c.name] = v;
      } else if (isNew && c.defaultValue == null) {
        return null;
      }
    }
    if (entity == SyncEntity.notes) {
      if (values['cipher'] != null) {
        values.addAll({'title': '', 'body': '', 'plain_text': ''});
      } else {
        values['lock'] = 0;
      }
    }
    return values;
  }

  Future<void> _write(String entity, Map<String, Object?> values, {required bool isNew}) {
    if (isNew) {
      return _db.customInsert(
        'INSERT INTO $entity (${values.keys.map((k) => '"$k"').join(', ')}) '
        'VALUES (${List.filled(values.length, '?').join(', ')})',
        variables: [for (final v in values.values) Variable(v)],
        updates: {_tables[entity]!.table},
      );
    }
    final set = values.keys.where((k) => k != 'id').toList();
    return _run('UPDATE $entity SET ${set.map((k) => '"$k" = ?').join(', ')} WHERE id = ?', [
      for (final k in set) values[k],
      values['id'],
    ], entity);
  }

  Future<void> _index(String entity, Map<String, Object?> row) async {
    final s = _tables[entity]!.search;
    if (s == null) return;
    final id = row['id']! as String;
    if (row['cipher'] != null) return _db.removeSearch(id);
    await _db.upsertSearch(
      entityId: id,
      entityType: s.$1,
      title: TextNormalizer.normalize('${row[s.$2] ?? ''}'),
      body: TextNormalizer.normalize('${row[s.$3] ?? ''}'),
    );
  }

  Future<void> _remove(String entity, String id, SyncReport report) async {
    if (entity == SyncEntity.attachments) {
      final row = await _raw(entity, id);
      if (row != null && row['relative_path'] != '') report.staleFiles.add(row['relative_path']! as String);
    }
    await _run('DELETE FROM $entity WHERE id = ?', [id], entity);
    if (entity == SyncEntity.notes) await _db.customStatement('DELETE FROM note_revisions WHERE note_id = ?', [id]);
    await _db.removeSearch(id);
  }
}

extension<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final e in this) {
      if (test(e)) return e;
    }
    return null;
  }
}
