import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/text_normalizer.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../database/app_database.dart';
import 'change_tracker.dart';
import 'mappers.dart';
import 'row_order.dart';

class NoteRepositoryImpl implements NoteRepository {
  NoteRepositoryImpl(this._db, this._tracker, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final ChangeTracker _tracker;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  /// A new history snapshot is taken at most this often per note.
  static const revisionInterval = Duration(minutes: 10);
  static const maxRevisionsPerNote = 30;

  $NotesTable get _t => _db.notes;

  /// Characters of text a list card can show.
  static const previewLength = 420;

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
      ..where(_t.deletedAt.isNull());
    if (q.trashed) {
      s.where(_t.trashedAt.isNotNull());
    } else {
      s.where(_t.trashedAt.isNull() & _t.isArchived.equals(q.archived));
    }
    if (q.folderId != null) s.where(_t.folderId.equals(q.folderId!));
    if (q.favoritesOnly) s.where(_t.isFavorite.equals(true));
    for (final tagId in q.tagIds) {
      // Tag ids are UUIDs, so a quoted substring match is exact.
      s.where(_t.tagIds.like('%"$tagId"%'));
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
    return s.watch().map((rows) => [for (final r in rows) _preview(r, excerpt)]);
  }

  Note _preview(TypedResult r, Expression<String> excerpt) => Note(
    isPreview: true,
    id: r.read(_t.id)!,
    title: r.read(_t.title)!,
    body: '',
    plainText: r.read(excerpt) ?? '',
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
  );

  @override
  Stream<int> watchCount() {
    final c = _t.id.count();
    final q = _db.selectOnly(_t)
      ..addColumns([c])
      ..where(_t.deletedAt.isNull() & _t.trashedAt.isNull() & _t.isArchived.equals(false));
    return q.watchSingle().map((r) => r.read(c) ?? 0);
  }

  @override
  Stream<Note?> watchNote(String id) => (_db.select(
    _t,
  )..where((n) => n.id.equals(id) & n.deletedAt.isNull())).watchSingleOrNull().map((r) => r?.toEntity());

  @override
  Future<Note?> getNote(String id) async =>
      (await (_db.select(_t)..where((n) => n.id.equals(id) & n.deletedAt.isNull())).getSingleOrNull())?.toEntity();

  @override
  Future<List<Note>> byIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await (_db.select(_t)..where((n) => n.id.isIn(ids) & n.deletedAt.isNull())).get();
    return rows.map((r) => r.toEntity()).toList();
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
    await _db
        .into(_t)
        .insert(
          NotesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            title: Value(title),
            body: Value(body),
            plainText: Value(plainText),
            folderId: Value(folderId),
            tagIds: Value(encodeIds(tagIds)),
            source: Value(source.index),
            kind: Value(kind.index),
            codeLanguage: Value(codeLanguage),
            sourceCaptureId: Value(sourceCaptureId),
            sortOrder: Value(-(now.millisecondsSinceEpoch ~/ 1000)),
          ),
        );
    await _index(id, title, plainText);
    await _tracker.track(SyncEntity.notes, id);
    return (await getNote(id))!;
  }

  @override
  Future<void> save(Note note) async {
    final now = _now().toUtc();
    // A preview carries only an excerpt: never write its text back.
    final keepText = note.isPreview;
    await _db.transaction(() async {
      final before = await (_db.select(_t)..where((n) => n.id.equals(note.id))).getSingleOrNull();
      if (before != null && !keepText && (before.body != note.body || before.title != note.title)) {
        await _maybeSnapshot(before, now);
      }
      await (_db.update(_t)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          title: Value(note.title),
          body: keepText ? const Value.absent() : Value(note.body),
          plainText: keepText ? const Value.absent() : Value(note.plainText),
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
    if (!keepText) await _index(note.id, note.title, note.plainText);
    await _tracker.track(SyncEntity.notes, note.id);
  }

  Future<void> _maybeSnapshot(NoteRow before, DateTime now) async {
    final last =
        await (_db.select(_db.noteRevisions)
              ..where((r) => r.noteId.equals(before.id))
              ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    if (last != null && now.difference(last.createdAt) < revisionInterval) return;
    if (before.plainText.trim().isEmpty && before.title.trim().isEmpty) return;
    await _db
        .into(_db.noteRevisions)
        .insert(
          NoteRevisionsCompanion.insert(
            noteId: before.id,
            title: before.title,
            body: before.body,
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
      (r) => r.map((e) => e.toEntity()).toList(),
    );
  }

  @override
  Future<List<Note>> byCapture(String captureId) async => (await (_db.select(
    _t,
  )..where((n) => n.sourceCaptureId.equals(captureId) & n.deletedAt.isNull())).get()).map((e) => e.toEntity()).toList();

  @override
  Future<void> setPinned(String id, bool v) => _patch(id, NotesCompanion(isPinned: Value(v)));

  @override
  Future<void> setFavorite(String id, bool v) => _patch(id, NotesCompanion(isFavorite: Value(v)));

  @override
  Future<void> setArchived(String id, bool v) => _patch(id, NotesCompanion(isArchived: Value(v)));

  @override
  Future<void> trash(String id) =>
      _patch(id, NotesCompanion(trashedAt: Value(_now().toUtc()), isPinned: const Value(false)));

  @override
  Future<void> restore(String id) => _patch(id, const NotesCompanion(trashedAt: Value(null)));

  @override
  Future<void> deleteForever(String id) async {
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
    if (row == null || (row.plainText.trim().isEmpty && row.title.trim().isEmpty)) return;
    await _db
        .into(_db.noteRevisions)
        .insert(
          NoteRevisionsCompanion.insert(
            noteId: row.id,
            title: row.title,
            body: row.body,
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
        NoteRevision(
          id: r.id,
          noteId: r.noteId,
          title: r.title,
          body: r.body,
          plainText: r.plainText,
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
