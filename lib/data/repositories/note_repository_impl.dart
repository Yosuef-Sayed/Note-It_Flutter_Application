import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/text_normalizer.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/note_sealer.dart';
import '../database/app_database.dart';
import 'change_tracker.dart';
import 'mappers.dart';
import 'row_order.dart';

class NoteRepositoryImpl implements NoteRepository {
  NoteRepositoryImpl(
    this._db,
    this._tracker, {
    DateTime Function()? clock,
    NoteSealer Function()? sealer,
    AttachmentRepository Function()? attachments,
  }) : _now = clock ?? DateTime.now,
       _sealerOf = sealer ?? NoSealer.new,
       _attachments = attachments;

  final AppDatabase _db;
  final ChangeTracker _tracker;
  final DateTime Function() _now;
  final NoteSealer Function() _sealerOf;
  final AttachmentRepository Function()? _attachments;
  NoteSealer get _sealer => _sealerOf();
  static const _uuid = Uuid();

  /// A new history snapshot is taken at most this often per note.
  static const revisionInterval = Duration(minutes: 10);
  static const maxRevisionsPerNote = 30;

  $NotesTable get _t => _db.notes;

  /// Characters of text a list card can show.
  static const previewLength = 420;

  // ------------------------------------------------------------ locked notes

  String _seal(String title, String body, String plain) =>
      _sealer.seal(jsonEncode({'title': title, 'body': body, 'plain': plain}));

  ({String title, String body, String plain})? _unseal(String cipher) {
    final clear = _sealer.unseal(cipher);
    if (clear == null) return null;
    try {
      final j = jsonDecode(clear) as Map<String, dynamic>;
      return (title: j['title'] as String, body: j['body'] as String, plain: j['plain'] as String);
    } catch (_) {
      return null;
    }
  }

  /// A row as the app sees it: with its contents if it isn't locked or the
  /// private space is open, otherwise empty and marked as sealed.
  Note _entity(NoteRow r) {
    final n = r.toEntity();
    if (r.cipher == null) return n;
    final c = _unseal(r.cipher!);
    return c == null ? n : n.copyWith(title: c.title, body: c.body, plainText: c.plain, isSealed: false);
  }

  Future<LockLevel> _folderLock(String? id) async {
    if (id == null) return LockLevel.open;
    final f = await (_db.select(_db.folders)..where((f) => f.id.equals(id))).getSingleOrNull();
    return LockLevel.fromIndex(f?.lock);
  }

  static LockLevel _stricter(LockLevel a, LockLevel b) => a.index >= b.index ? a : b;

  @override
  Future<void> setLock(String id, LockLevel level) async {
    final row = await (_db.select(_t)..where((n) => n.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    if (!_sealer.isOpen) throw const PrivateSpaceClosed();
    final lock = _stricter(level, await _folderLock(row.folderId));
    final note = _entity(row);
    if (note.isSealed) throw const PrivateSpaceClosed();
    // Files are locked with their note, so they have to be here.
    if ((lock != LockLevel.open) != (row.cipher != null)) {
      await _attachments?.call().bringHere(AttachmentOwner.note, id);
    }
    await _db.transaction(() async {
      await _write(note.copyWith(lock: lock));
      for (final r in await (_db.select(_db.noteRevisions)..where((r) => r.noteId.equals(id))).get()) {
        final clear = isSealedText(r.body) ? _unseal(r.body) : (title: r.title, body: r.body, plain: r.plainText);
        if (clear == null) continue;
        final sealed = lock != LockLevel.open;
        await (_db.update(_db.noteRevisions)..where((x) => x.id.equals(r.id))).write(
          NoteRevisionsCompanion(
            title: Value(sealed ? '' : clear.title),
            body: Value(sealed ? _seal(clear.title, clear.body, clear.plain) : clear.body),
            plainText: Value(sealed ? '' : clear.plain),
          ),
        );
      }
    });
    await _attachments?.call().setEncrypted(id, encrypted: lock != LockLevel.open);
    if (lock != LockLevel.open) await _db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    await _tracker.track(SyncEntity.notes, id);
  }

  @override
  Future<void> setFolderLock(String folderId, LockLevel level) async {
    if (!_sealer.isOpen) throw const PrivateSpaceClosed();
    await (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
      FoldersCompanion(lock: Value(level.index), updatedAt: Value(_now().toUtc())),
    );
    await _tracker.track(SyncEntity.folders, folderId);
    final ids =
        await (_db.selectOnly(_t)
              ..addColumns([_t.id])
              ..where(_t.folderId.equals(folderId) & _t.deletedAt.isNull()))
            .map((r) => r.read(_t.id)!)
            .get();
    for (final id in ids) {
      await setLock(id, level);
    }
  }

  @override
  Stream<List<Note>> watchNotes(NoteQuery q) {
    // Only what a card needs: the rich-text body (often tens of KB per note)
    // stays on disk, and the text is cut in SQL.
    final excerpt = _t.plainText.substr(1, previewLength);
    final s = _db.selectOnly(_t)
      ..addColumns([
        for (final c in _t.$columns)
          if (c.name != _t.body.name && c.name != _t.plainText.name) c,
        excerpt,
      ])
      ..where(_t.deletedAt.isNull())
      ..where(q.private ? _t.lock.isBiggerThanValue(0) : _t.lock.isSmallerThanValue(LockLevel.hidden.index));
    if (q.trashed) {
      s.where(_t.trashedAt.isNotNull());
    } else if (q.private) {
      s.where(_t.trashedAt.isNull());
    } else {
      s.where(_t.trashedAt.isNull() & _t.isArchived.equals(q.archived));
    }
    if (q.folderId != null) s.where(_t.folderId.equals(q.folderId!));
    if (q.favoritesOnly) s.where(_t.isFavorite.equals(true));
    if (q.tagIds.isNotEmpty) {
      // Tag ids are UUIDs, so a quoted substring match is exact.
      s.where(Expression.or([for (final id in q.tagIds) _t.tagIds.like('%"$id"%')]));
    }
    s.orderBy([
      if (!q.trashed) OrderingTerm.desc(_t.isPinned),
      switch (q.sort) {
        NoteSort.updated => OrderingTerm.desc(_t.updatedAt),
        NoteSort.created => OrderingTerm.desc(_t.createdAt),
        NoteSort.title => OrderingTerm.asc(_t.title.collate(Collate.noCase)),
        NoteSort.custom => OrderingTerm.asc(_t.sortOrder),
      },
      if (q.sort == NoteSort.custom) OrderingTerm.desc(_t.updatedAt),
    ]);
    if (q.limit != null) s.limit(q.limit!);
    return s.watch().map((rows) => [for (final r in rows) _preview(r, excerpt, private: q.private)]);
  }

  Note _preview(TypedResult r, Expression<String> excerpt, {required bool private}) {
    final cipher = r.read(_t.cipher);
    // Outside the private space a locked note never shows what it says, even
    // while the space is open.
    final clear = cipher != null && private ? _unseal(cipher) : null;
    final text = clear?.plain ?? r.read(excerpt) ?? '';
    return _card(r, clear?.title ?? r.read(_t.title)!, text, sealed: cipher != null && clear == null);
  }

  Note _card(TypedResult r, String title, String text, {required bool sealed}) => Note(
    isPreview: true,
    id: r.read(_t.id)!,
    title: title,
    body: '',
    plainText: text.length > previewLength ? text.substring(0, previewLength) : text,
    lock: LockLevel.fromIndex(r.read(_t.lock)),
    isSealed: sealed,
    folderId: r.read(_t.folderId),
    tagIds: decodeIds(r.read(_t.tagIds)!),
    tint: r.read(_t.tint)!,
    isPinned: r.read(_t.isPinned)!,
    isFavorite: r.read(_t.isFavorite)!,
    isArchived: r.read(_t.isArchived)!,
    source: NoteSource.values[r.read(_t.source)!.clamp(0, NoteSource.values.length - 1)],
    createdAt: r.read(_t.createdAt)!,
    updatedAt: r.read(_t.updatedAt)!,
    trashedAt: r.read(_t.trashedAt),
    kind: NoteKind.values[r.read(_t.kind)!.clamp(0, NoteKind.values.length - 1)],
    codeLanguage: r.read(_t.codeLanguage),
    fontSize: r.read(_t.fontSize),
    sortOrder: r.read(_t.sortOrder)!,
    sourceCaptureId: r.read(_t.sourceCaptureId),
    cardStyle: r.read(_t.cardStyle),
    cardColor: r.read(_t.cardColor),
    remindAt: decodeLocalTime(r.read(_t.remindAt)),
  );

  @override
  Stream<int> watchCount() {
    final c = _t.id.count();
    final q = _db.selectOnly(_t)
      ..addColumns([c])
      ..where(
        _t.deletedAt.isNull() & _t.trashedAt.isNull() & _t.isArchived.equals(false) & _t.lock.isSmallerThanValue(2),
      );
    return q.watchSingle().map((r) => r.read(c) ?? 0);
  }

  @override
  Stream<NoteCounts> watchCounts() {
    final c = _t.id.count();
    final q = _db.selectOnly(_t)
      ..addColumns([_t.folderId, _t.isFavorite, _t.tagIds, c])
      ..where(
        _t.deletedAt.isNull() & _t.trashedAt.isNull() & _t.isArchived.equals(false) & _t.lock.isSmallerThanValue(2),
      )
      ..groupBy([_t.folderId, _t.isFavorite, _t.tagIds]);
    return q.watch().map(
      (rows) => NoteCounts([
        for (final r in rows)
          (
            folderId: r.read(_t.folderId),
            favorite: r.read(_t.isFavorite)!,
            tagIds: decodeIds(r.read(_t.tagIds)!),
            count: r.read(c)!,
          ),
      ]),
    );
  }

  @override
  Stream<Note?> watchNote(String id) => (_db.select(_t)..where((n) => n.id.equals(id) & n.deletedAt.isNull()))
      .watchSingleOrNull()
      .map((r) => r == null ? null : _entity(r));

  @override
  Future<Note?> getNote(String id) async {
    final r = await (_db.select(_t)..where((n) => n.id.equals(id) & n.deletedAt.isNull())).getSingleOrNull();
    return r == null ? null : _entity(r);
  }

  @override
  Future<List<Note>> byIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await (_db.select(_t)..where((n) => n.id.isIn(ids) & n.deletedAt.isNull())).get();
    return rows.map(_entity).toList();
  }

  @override
  Future<Note> create({
    String title = '',
    String body = '',
    String plainText = '',
    String? folderId,
    List<String> tagIds = const [],
    NoteSource source = NoteSource.manual,
    NoteKind kind = NoteKind.rich,
    String? codeLanguage,
    String? sourceCaptureId,
  }) async {
    final now = _now().toUtc();
    final id = _uuid.v4();
    final lock = await _folderLock(folderId);
    final sealed = lock != LockLevel.open;
    await _db
        .into(_t)
        .insert(
          NotesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            title: Value(sealed ? '' : title),
            body: Value(sealed ? '' : body),
            plainText: Value(sealed ? '' : plainText),
            lock: Value(lock.index),
            cipher: Value(sealed ? _seal(title, body, plainText) : null),
            folderId: Value(folderId),
            tagIds: Value(encodeIds(tagIds)),
            source: Value(source.index),
            kind: Value(kind.index),
            codeLanguage: Value(codeLanguage),
            sourceCaptureId: Value(sourceCaptureId),
            sortOrder: Value(-(now.millisecondsSinceEpoch ~/ 1000)),
          ),
        );
    if (!sealed) await _index(id, title, plainText);
    await _tracker.track(SyncEntity.notes, id);
    return (await getNote(id))!;
  }

  @override
  Future<void> save(Note note) async {
    final before = await (_db.select(_t)..where((n) => n.id.equals(note.id))).getSingleOrNull();
    // Only [setLock] changes a lock: an editor holding an older copy of the
    // note must not write it back in the open. Moving a note into a locked
    // folder does lock it.
    final lock = _stricter(LockLevel.fromIndex(before?.lock), await _folderLock(note.folderId));
    if (lock != LockLevel.open && before != null && before.cipher == null) {
      if (!_sealer.isOpen) throw const PrivateSpaceClosed();
      await _write(note.copyWith(lock: LockLevel.open), before: before);
      return setLock(note.id, lock);
    }
    await _write(note.copyWith(lock: lock), before: before);
    await _tracker.track(SyncEntity.notes, note.id);
  }

  Future<void> _write(Note note, {NoteRow? before}) async {
    final now = _now().toUtc();
    // A preview carries only an excerpt and a sealed note nothing at all:
    // never write their text back.
    final keepText = note.isPreview || note.isSealed;
    final sealed = note.lock != LockLevel.open;
    await _db.transaction(() async {
      if (before != null && !keepText) {
        final was = _entity(before);
        if (was.body != note.body || was.title != note.title) await _maybeSnapshot(before, was, now);
      }
      await (_db.update(_t)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          title: keepText ? const Value.absent() : Value(sealed ? '' : note.title),
          body: keepText ? const Value.absent() : Value(sealed ? '' : note.body),
          plainText: keepText ? const Value.absent() : Value(sealed ? '' : note.plainText),
          cipher: keepText ? const Value.absent() : Value(sealed ? _seal(note.title, note.body, note.plainText) : null),
          lock: Value(note.lock.index),
          folderId: Value(note.folderId),
          tagIds: Value(encodeIds(note.tagIds)),
          tint: Value(note.tint),
          isPinned: Value(note.isPinned),
          isFavorite: Value(note.isFavorite),
          isArchived: Value(note.isArchived),
          trashedAt: Value(note.trashedAt),
          kind: Value(note.kind.index),
          codeLanguage: Value(note.codeLanguage),
          fontSize: Value(note.fontSize),
          cardStyle: Value(note.cardStyle),
          cardColor: Value(note.cardColor),
          updatedAt: Value(now),
        ),
      );
    });
    if (keepText) return;
    if (sealed) {
      await _db.removeSearch(note.id);
    } else {
      await _index(note.id, note.title, note.plainText);
    }
  }

  Future<void> _maybeSnapshot(NoteRow before, Note was, DateTime now) async {
    final last =
        await (_db.select(_db.noteRevisions)
              ..where((r) => r.noteId.equals(before.id))
              ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    if (last != null && now.difference(last.createdAt) < revisionInterval) return;
    if (was.isSealed || (was.plainText.trim().isEmpty && was.title.trim().isEmpty)) return;
    await _db
        .into(_db.noteRevisions)
        .insert(
          NoteRevisionsCompanion.insert(
            noteId: before.id,
            title: before.title,
            body: before.cipher ?? before.body,
            plainText: before.plainText,
            createdAt: now,
          ),
        );
    // Keep history bounded.
    await _db.customStatement(
      'DELETE FROM note_revisions WHERE note_id = ? AND id NOT IN '
      '(SELECT id FROM note_revisions WHERE note_id = ? ORDER BY created_at DESC LIMIT ?)',
      [before.id, before.id, maxRevisionsPerNote],
    );
  }

  Future<void> _patch(String id, NotesCompanion c) async {
    await (_db.update(_t)..where((n) => n.id.equals(id))).write(c.copyWith(updatedAt: Value(_now().toUtc())));
    await _tracker.track(SyncEntity.notes, id);
  }

  @override
  Future<void> moveBetween(String id, {String? above, String? below, NoteSort from = NoteSort.custom}) async {
    final order = switch (from) {
      NoteSort.updated => 'updated_at DESC',
      NoteSort.created => 'created_at DESC',
      NoteSort.title => 'title COLLATE NOCASE ASC',
      NoteSort.custom => 'sort_order ASC, updated_at DESC',
    };
    final touched = await moveRowBetween(
      _db,
      table: _t.actualTableName,
      id: id,
      above: above,
      below: below,
      listOrder: 'is_pinned DESC, $order',
      listFilter: 'deleted_at IS NULL AND trashed_at IS NULL',
      renumberFirst: from != NoteSort.custom,
      updates: {_t},
    );
    for (final x in touched) {
      await _tracker.track(SyncEntity.notes, x);
    }
  }

  @override
  Stream<List<Note>> watchByIds(List<String> ids) {
    if (ids.isEmpty) return Stream.value(const []);
    return (_db.select(_t)..where((n) => n.id.isIn(ids) & n.deletedAt.isNull() & n.trashedAt.isNull())).watch().map(
      (r) => r.map(_entity).toList(),
    );
  }

  @override
  Future<List<Note>> byCapture(String captureId) async => (await (_db.select(
    _t,
  )..where((n) => n.sourceCaptureId.equals(captureId) & n.deletedAt.isNull())).get()).map(_entity).toList();

  @override
  Future<void> setPinned(String id, bool v) => _patch(id, NotesCompanion(isPinned: Value(v)));

  @override
  Future<void> setFavorite(String id, bool v) => _patch(id, NotesCompanion(isFavorite: Value(v)));

  @override
  Future<void> setArchived(String id, bool v) => _patch(id, NotesCompanion(isArchived: Value(v)));

  @override
  Future<void> setReminder(String id, DateTime? at) => _patch(id, NotesCompanion(remindAt: Value(encodeLocalTime(at))));

  /// Rows only: a locked note keeps its title to itself.
  @override
  Stream<List<Note>> watchReminders() =>
      (_db.select(_t)..where((n) => n.remindAt.isNotNull() & n.deletedAt.isNull() & n.trashedAt.isNull())).watch().map(
        (rows) => [for (final r in rows) r.toEntity()],
      );

  @override
  Future<void> trash(String id) =>
      _patch(id, NotesCompanion(trashedAt: Value(_now().toUtc()), isPinned: const Value(false)));

  @override
  Future<void> restore(String id) => _patch(id, const NotesCompanion(trashedAt: Value(null)));

  @override
  Future<void> deleteForever(String id) async {
    await _attachments?.call().deleteOf(AttachmentOwner.note, [id]);
    await _db.removeSearch(id);
    await (_db.delete(_db.noteRevisions)..where((r) => r.noteId.equals(id))).go();
    if (_tracker.keepTombstones) {
      // Clear content but keep a tombstone until the server confirms.
      await (_db.update(_t)..where((n) => n.id.equals(id))).write(
        NotesCompanion(
          deletedAt: Value(_now().toUtc()),
          updatedAt: Value(_now().toUtc()),
          title: const Value(''),
          body: const Value(''),
          plainText: const Value(''),
          cipher: const Value(null),
        ),
      );
      await _tracker.track(SyncEntity.notes, id);
    } else {
      await (_db.delete(_t)..where((n) => n.id.equals(id))).go();
    }
  }

  @override
  Future<int> emptyTrash() async {
    final ids =
        await (_db.selectOnly(_t)
              ..addColumns([_t.id])
              ..where(_t.trashedAt.isNotNull() & _t.deletedAt.isNull()))
            .map((r) => r.read(_t.id)!)
            .get();
    for (final id in ids) {
      await deleteForever(id);
    }
    return ids.length;
  }

  @override
  Future<void> snapshot(String noteId) async {
    final row = await (_db.select(_t)..where((n) => n.id.equals(noteId))).getSingleOrNull();
    if (row == null) return;
    if (row.cipher == null && row.plainText.trim().isEmpty && row.title.trim().isEmpty) return;
    await _db
        .into(_db.noteRevisions)
        .insert(
          NoteRevisionsCompanion.insert(
            noteId: row.id,
            title: row.title,
            body: row.cipher ?? row.body,
            plainText: row.plainText,
            createdAt: _now().toUtc(),
          ),
        );
  }

  @override
  Future<List<NoteRevision>> revisions(String noteId) async {
    final rows =
        await (_db.select(_db.noteRevisions)
              ..where((r) => r.noteId.equals(noteId))
              ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
            .get();
    return [
      for (final r in rows)
        if (isSealedText(r.body) ? _unseal(r.body) : (title: r.title, body: r.body, plain: r.plainText) case final c?)
          NoteRevision(
            id: r.id,
            noteId: r.noteId,
            title: c.title,
            body: c.body,
            plainText: c.plain,
            createdAt: r.createdAt,
          ),
    ];
  }

  Future<void> _index(String id, String title, String plain) => _db.upsertSearch(
    entityId: id,
    entityType: 'note',
    title: TextNormalizer.normalize(title),
    body: TextNormalizer.normalize(plain),
  );
}
