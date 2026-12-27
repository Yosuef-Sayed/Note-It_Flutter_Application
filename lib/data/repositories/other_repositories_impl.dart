import 'dart:io';

import 'package:drift/drift.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/services/file_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/text_normalizer.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/note_sealer.dart';
import '../database/app_database.dart';
import 'change_tracker.dart';
import 'flashcard_repository.dart';
import 'mappers.dart';
import 'row_order.dart';

const _uuid = Uuid();

class OrganizationRepositoryImpl implements OrganizationRepository {
  OrganizationRepositoryImpl(this._db, this._tracker);
  final AppDatabase _db;
  final ChangeTracker _tracker;

  @override
  Stream<List<Folder>> watchFolders() =>
      (_db.select(_db.folders)
            ..where((f) => f.deletedAt.isNull())
            ..orderBy([(f) => OrderingTerm.asc(f.sortOrder), (f) => OrderingTerm.asc(f.createdAt)]))
          .watch()
          .map((r) => r.map((e) => e.toEntity()).toList());

  @override
  Stream<List<Tag>> watchTags() =>
      (_db.select(_db.tags)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder), (t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
          .watch()
          .map((r) => r.map((e) => e.toEntity()).toList());

  @override
  Future<List<Folder>> folders() => watchFolders().first;

  @override
  Future<List<Tag>> tags() => watchTags().first;

  @override
  Future<Folder> createFolder(
    String name,
    int color, {
    String icon = 'folder',
    FolderKind kind = FolderKind.both,
  }) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    await _db
        .into(_db.folders)
        .insert(
          FoldersCompanion.insert(
            id: id,
            name: name.trim(),
            color: color,
            createdAt: now,
            updatedAt: now,
            icon: Value(icon),
            kind: Value(kind.index),
            sortOrder: Value(now.millisecondsSinceEpoch ~/ 1000),
          ),
        );
    await _tracker.track(SyncEntity.folders, id);
    return (await (_db.select(_db.folders)..where((f) => f.id.equals(id))).getSingle()).toEntity();
  }

  @override
  Future<void> saveFolder(Folder f) async {
    await (_db.update(_db.folders)..where((x) => x.id.equals(f.id))).write(
      FoldersCompanion(
        name: Value(f.name.trim()),
        color: Value(f.color),
        icon: Value(f.icon),
        kind: Value(f.kind.index),
        sortOrder: Value(f.sortOrder),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await _tracker.track(SyncEntity.folders, f.id);
  }

  @override
  Future<void> deleteFolder(String id) async {
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      // Contents move to "no folder" rather than being deleted.
      final noteIds =
          await (_db.selectOnly(_db.notes)
                ..addColumns([_db.notes.id])
                ..where(_db.notes.folderId.equals(id)))
              .map((r) => r.read(_db.notes.id)!)
              .get();
      final taskIds =
          await (_db.selectOnly(_db.tasks)
                ..addColumns([_db.tasks.id])
                ..where(_db.tasks.folderId.equals(id)))
              .map((r) => r.read(_db.tasks.id)!)
              .get();
      await (_db.update(
        _db.notes,
      )..where((n) => n.folderId.equals(id))).write(NotesCompanion(folderId: const Value(null), updatedAt: Value(now)));
      await (_db.update(
        _db.tasks,
      )..where((t) => t.folderId.equals(id))).write(TasksCompanion(folderId: const Value(null), updatedAt: Value(now)));
      for (final n in noteIds) {
        await _tracker.track(SyncEntity.notes, n);
      }
      for (final t in taskIds) {
        await _tracker.track(SyncEntity.tasks, t);
      }
      if (_tracker.keepTombstones) {
        await (_db.update(
          _db.folders,
        )..where((f) => f.id.equals(id))).write(FoldersCompanion(deletedAt: Value(now), updatedAt: Value(now)));
        await _tracker.track(SyncEntity.folders, id);
      } else {
        await (_db.delete(_db.folders)..where((f) => f.id.equals(id))).go();
      }
    });
  }

  @override
  Future<Tag> createTag(String name, int color) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    await _db
        .into(_db.tags)
        .insert(TagsCompanion.insert(id: id, name: _cleanTag(name), color: color, createdAt: now, updatedAt: now));
    await _tracker.track(SyncEntity.tags, id);
    return (await (_db.select(_db.tags)..where((t) => t.id.equals(id))).getSingle()).toEntity();
  }

  /// Finds a tag by normalized name or creates it (used by the AI organizer).
  // Hidden notes don't show up in counts either.
  static const _liveNote = 'n.deleted_at IS NULL AND n.trashed_at IS NULL AND n.lock < 2';
  static const _liveTask = 't.deleted_at IS NULL AND t.trashed_at IS NULL AND t.is_done = 0 AND t.parent_id IS NULL';

  Stream<Map<String, ({int notes, int tasks})>> _usage(String sql, ResultSetImplementation<dynamic, dynamic> table) =>
      _db
          .customSelect(sql, readsFrom: {table, _db.notes, _db.tasks})
          .watch()
          .map(
            (rows) => {for (final r in rows) r.read<String>('id'): (notes: r.read<int>('n'), tasks: r.read<int>('t'))},
          );

  @override
  Stream<Map<String, ({int notes, int tasks})>> watchFolderUsage() => _usage(
    'SELECT f.id, (SELECT COUNT(*) FROM notes n WHERE n.folder_id = f.id AND $_liveNote) AS n, '
    '(SELECT COUNT(*) FROM tasks t WHERE t.folder_id = f.id AND $_liveTask) AS t '
    'FROM folders f WHERE f.deleted_at IS NULL',
    _db.folders,
  );

  @override
  Stream<Map<String, ({int notes, int tasks})>> watchTagUsage() => _usage(
    "SELECT g.id, (SELECT COUNT(*) FROM notes n WHERE n.tag_ids LIKE '%\"' || g.id || '\"%' AND $_liveNote) AS n, "
    "(SELECT COUNT(*) FROM tasks t WHERE t.tag_ids LIKE '%\"' || g.id || '\"%' AND $_liveTask) AS t "
    'FROM tags g WHERE g.deleted_at IS NULL',
    _db.tags,
  );

  @override
  Future<void> moveFolder(String id, {String? above, String? below}) =>
      _move('folders', SyncEntity.folders, id, above, below, 'sort_order ASC, created_at ASC', _db.folders);

  @override
  Future<void> moveTag(String id, {String? above, String? below}) =>
      _move('tags', SyncEntity.tags, id, above, below, 'sort_order ASC, name COLLATE NOCASE ASC', _db.tags);

  Future<void> _move(
    String table,
    String entity,
    String id,
    String? above,
    String? below,
    String order,
    ResultSetImplementation<dynamic, dynamic> t,
  ) async {
    final touched = await moveRowBetween(
      _db,
      table: table,
      id: id,
      above: above,
      below: below,
      listOrder: order,
      listFilter: 'deleted_at IS NULL',
      updates: {t},
    );
    for (final x in touched) {
      await _tracker.track(entity, x);
    }
  }

  @override
  Future<Tag> ensureTag(String name) async {
    final clean = _cleanTag(name);
    final key = TextNormalizer.normalize(clean);
    for (final t in await tags()) {
      if (TextNormalizer.normalize(t.name) == key) return t;
    }
    final color = AppColors.labelColors[key.hashCode.abs() % AppColors.labelColors.length];
    return createTag(clean, color.toARGB32());
  }

  static String _cleanTag(String s) {
    final t = s.trim().replaceAll(RegExp(r'^#+'), '').replaceAll(RegExp(r'\s+'), ' ');
    return t.length > 40 ? t.substring(0, 40) : (t.isEmpty ? 'tag' : t);
  }

  @override
  Future<void> renameTag(String id, String name, int color) async {
    await (_db.update(_db.tags)..where((t) => t.id.equals(id))).write(
      TagsCompanion(name: Value(_cleanTag(name)), color: Value(color), updatedAt: Value(DateTime.now().toUtc())),
    );
    await _tracker.track(SyncEntity.tags, id);
  }

  @override
  Future<void> deleteTag(String id) async {
    final now = DateTime.now().toUtc();
    // Remove the id from every note/task that references it.
    await _db.transaction(() async {
      for (final n in await (_db.select(_db.notes)..where((x) => x.tagIds.like('%"$id"%'))).get()) {
        final ids = decodeIds(n.tagIds)..remove(id);
        await (_db.update(
          _db.notes,
        )..where((x) => x.id.equals(n.id))).write(NotesCompanion(tagIds: Value(encodeIds(ids)), updatedAt: Value(now)));
        await _tracker.track(SyncEntity.notes, n.id);
      }
      for (final t in await (_db.select(_db.tasks)..where((x) => x.tagIds.like('%"$id"%'))).get()) {
        final ids = decodeIds(t.tagIds)..remove(id);
        await (_db.update(
          _db.tasks,
        )..where((x) => x.id.equals(t.id))).write(TasksCompanion(tagIds: Value(encodeIds(ids)), updatedAt: Value(now)));
        await _tracker.track(SyncEntity.tasks, t.id);
      }
      if (_tracker.keepTombstones) {
        await (_db.update(
          _db.tags,
        )..where((t) => t.id.equals(id))).write(TagsCompanion(deletedAt: Value(now), updatedAt: Value(now)));
        await _tracker.track(SyncEntity.tags, id);
      } else {
        await (_db.delete(_db.tags)..where((t) => t.id.equals(id))).go();
      }
    });
  }
}

class AttachmentRepositoryImpl implements AttachmentRepository {
  AttachmentRepositoryImpl(
    this._db,
    this._tracker,
    this._files, {
    NoteSealer Function()? sealer,
    Future<bool> Function(String id)? fetch,
  }) : _sealerOf = sealer ?? NoSealer.new,
       _fetch = fetch;
  final AppDatabase _db;
  final ChangeTracker _tracker;
  final FileStorage _files;

  /// Brings a file from the cloud; false when it can't.
  final Future<bool> Function(String id)? _fetch;
  final NoteSealer Function() _sealerOf;
  NoteSealer get _sealer => _sealerOf();

  /// Files of locked notes keep their name encrypted as well.
  Attachment _entity(AttachmentRow r) {
    final a = r.toEntity();
    if (!r.isEncrypted) return a;
    return a.copyWith(fileName: _sealer.unseal(r.fileName) ?? '');
  }

  /// Hard cap per imported file to protect device storage (2 GiB).
  static const maxFileBytes = 2 * 1024 * 1024 * 1024;

  @override
  Stream<List<Attachment>> watchFor(AttachmentOwner owner, String? ownerId) {
    final s = _db.select(_db.attachments)
      ..where((a) => a.deletedAt.isNull() & a.ownerType.equals(owner.index))
      ..orderBy([(a) => OrderingTerm.asc(a.sortOrder), (a) => OrderingTerm.asc(a.createdAt)]);
    if (ownerId != null) s.where((a) => a.ownerId.equals(ownerId));
    return s.watch().map((r) => r.map(_entity).toList());
  }

  @override
  Stream<List<Attachment>> watchAll() =>
      (_db.select(_db.attachments)
            // Files of locked notes are only seen in their note.
            ..where((a) => a.deletedAt.isNull() & a.isEncrypted.equals(false))
            ..orderBy([(a) => OrderingTerm.desc(a.createdAt)]))
          .watch()
          .map((r) => r.map(_entity).toList());

  @override
  Stream<int> watchTotalBytes() {
    final sum = _db.attachments.sizeBytes.sum();
    return (_db.selectOnly(_db.attachments)
          ..addColumns([sum])
          ..where(_db.attachments.deletedAt.isNull()))
        .watchSingle()
        .map((r) => r.read(sum) ?? 0);
  }

  @override
  Future<Attachment> importFile(
    String sourcePath, {
    required String fileName,
    AttachmentOwner owner = AttachmentOwner.none,
    String? ownerId,
  }) async {
    final src = File(sourcePath);
    final stat = await src.stat();
    if (stat.type != FileSystemEntityType.file) {
      throw const FileSystemException('Not a regular file');
    }
    if (stat.size > maxFileBytes) {
      throw const FileSystemException('File too large');
    }
    final id = _uuid.v4();
    final safeName = FileStorage.sanitizeFileName(fileName);
    final base = (await _files.attachmentsDir()).path;
    final relative = p.join(id, safeName);
    final dest = File(FileStorage.resolveInside(base, relative));
    await dest.parent.create(recursive: true);
    await src.copy(dest.path);
    final hash = await FileStorage.sha256Of(dest);
    final header = await _readHeader(dest);
    final mimeType = lookupMimeType(safeName, headerBytes: header) ?? 'application/octet-stream';
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.attachments)
        .insert(
          AttachmentsCompanion.insert(
            id: id,
            fileName: fileName.length > 255 ? fileName.substring(0, 255) : fileName,
            mimeType: mimeType,
            sizeBytes: stat.size,
            sha256: hash,
            relativePath: relative,
            createdAt: now,
            updatedAt: now,
            ownerType: Value(owner.index),
            ownerId: Value(ownerId),
          ),
        );
    if (owner == AttachmentOwner.note && await _noteIsLocked(ownerId)) await _encrypt(id);
    await _changed(id);
    return _entity(await (_db.select(_db.attachments)..where((a) => a.id.equals(id))).getSingle());
  }

  Future<List<int>> _readHeader(File f) async {
    final raf = await f.open();
    try {
      return await raf.read(defaultMagicNumbersMaxLength);
    } finally {
      await raf.close();
    }
  }

  Future<AttachmentRow?> _row(String id) =>
      (_db.select(_db.attachments)..where((a) => a.id.equals(id))).getSingleOrNull();

  /// The row once its file is on this device.
  Future<AttachmentRow> _here(String id) async {
    var r = await _row(id);
    if (r != null && r.relativePath.isEmpty && await (_fetch?.call(id) ?? Future.value(false))) r = await _row(id);
    if (r == null || r.relativePath.isEmpty) throw const FileElsewhere();
    return r;
  }

  @override
  Future<void> bringHere(AttachmentOwner owner, String ownerId) async {
    final missing =
        await (_db.select(_db.attachments)..where(
              (a) =>
                  a.deletedAt.isNull() &
                  a.relativePath.equals('') &
                  a.ownerType.equals(owner.index) &
                  a.ownerId.equals(ownerId),
            ))
            .get();
    for (final r in missing) {
      await _here(r.id);
    }
  }

  @override
  Future<String> absolutePath(Attachment a) async {
    final relative = a.isHere ? a.relativePath : (await _here(a.id)).relativePath;
    final stored = FileStorage.resolveInside((await _files.attachmentsDir()).path, relative);
    if (!a.isEncrypted) return stored;
    if (!_sealer.isOpen) throw const PrivateSpaceClosed();
    final dir = Directory(p.join((await _files.dir('tmp/private')).path, a.id));
    final name = FileStorage.sanitizeFileName(a.fileName);
    final clear = File(FileStorage.resolveInside(dir.path, name));
    if (await clear.exists()) return clear.path;
    await dir.create(recursive: true);
    // Opened under another name first: two viewers asking at once must not
    // see half a file.
    final part = '${clear.path}.${_uuid.v4()}';
    await _sealer.unsealFile(stored, part);
    await File(part).rename(clear.path);
    return clear.path;
  }

  Future<bool> _noteIsLocked(String? noteId) async {
    if (noteId == null) return false;
    final n = await (_db.select(_db.notes)..where((n) => n.id.equals(noteId))).getSingleOrNull();
    return n?.cipher != null;
  }

  @override
  Future<void> setEncrypted(String noteId, {required bool encrypted}) async {
    final rows =
        await (_db.select(_db.attachments)..where(
              (a) =>
                  a.ownerType.equals(AttachmentOwner.note.index) &
                  a.ownerId.equals(noteId) &
                  a.isEncrypted.equals(!encrypted),
            ))
            .get();
    for (final r in rows) {
      encrypted ? await _encrypt(r.id) : await _decrypt(r);
    }
  }

  Future<void> _encrypt(String id) async {
    final r = await (_db.select(_db.attachments)..where((a) => a.id.equals(id))).getSingle();
    if (r.isEncrypted) return;
    await _swap(r, p.join(r.id, 'sealed'), _sealer.sealFile, name: _sealer.seal(r.fileName), encrypted: true);
  }

  Future<void> _decrypt(AttachmentRow r) async {
    final name = _sealer.unseal(r.fileName);
    if (name == null) throw const PrivateSpaceClosed();
    final path = p.join(r.id, FileStorage.sanitizeFileName(name));
    await _swap(r, path, _sealer.unsealFile, name: name, encrypted: false);
  }

  /// Writes the other form of a file next to it, points the row at it, and
  /// only then removes the first: at every moment one complete copy exists.
  Future<void> _swap(
    AttachmentRow r,
    String to,
    Future<void> Function(String, String) convert, {
    required String name,
    required bool encrypted,
  }) async {
    final base = (await _files.attachmentsDir()).path;
    if (r.relativePath.isEmpty) return;
    final from = File(FileStorage.resolveInside(base, r.relativePath));
    final target = to == r.relativePath ? '$to.1' : to;
    final dest = File(FileStorage.resolveInside(base, target));
    if (!await from.exists()) return;
    await convert(from.path, dest.path);
    final hash = await FileStorage.sha256Of(dest);
    await (_db.update(_db.attachments)..where((a) => a.id.equals(r.id))).write(
      AttachmentsCompanion(
        fileName: Value(name),
        relativePath: Value(target),
        sha256: Value(hash),
        isEncrypted: Value(encrypted),
        // A copy uploaded in the other form no longer matches.
        remoteKey: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await from.delete();
    await _tracker.discard(r.remoteKey);
    await _changed(r.id);
  }

  Future<void> _changed(String id) => _tracker.track(SyncEntity.attachments, id);

  @override
  Future<void> matchLocks() async {
    if (!_sealer.isOpen) return;
    final rows = await _db
        .customSelect(
          'SELECT a.id, a.is_encrypted FROM attachments a JOIN notes n ON n.id = a.owner_id '
          "WHERE a.owner_type = ${AttachmentOwner.note.index} AND a.relative_path <> '' AND a.deleted_at IS NULL "
          'AND a.is_encrypted <> (n.cipher IS NOT NULL)',
        )
        .get();
    for (final r in rows) {
      final id = r.read<String>('id');
      r.read<bool>('is_encrypted') ? await _decrypt((await _row(id))!) : await _encrypt(id);
    }
  }

  @override
  Future<void> attach(String id, AttachmentOwner owner, String? ownerId) async {
    await (_db.update(_db.attachments)..where((a) => a.id.equals(id))).write(
      AttachmentsCompanion(
        ownerType: Value(owner.index),
        ownerId: Value(ownerId),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    if (owner == AttachmentOwner.note && await _noteIsLocked(ownerId)) await _encrypt(id);
    await _changed(id);
  }

  @override
  Future<void> setLayout(String id, {required int x, required int y, required int w, required int h}) async {
    w = w.clamp(1, 4);
    h = h.clamp(1, 6);
    final r = await _row(id);
    if (r == null || (r.gridX == x && r.gridY == y && r.gridW == w && r.gridH == h)) return;
    await (_db.update(_db.attachments)..where((a) => a.id.equals(id))).write(
      AttachmentsCompanion(
        gridX: Value(x),
        gridY: Value(y),
        gridW: Value(w),
        gridH: Value(h),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await _changed(id);
  }

  @override
  Future<void> setLayouts(Map<String, ({int x, int y, int w, int h})> layout) => _db.transaction(() async {
    for (final e in layout.entries) {
      await setLayout(e.key, x: e.value.x, y: e.value.y, w: e.value.w, h: e.value.h);
    }
  });

  @override
  Future<void> reorder(List<String> orderedIds) => _db.transaction(() async {
    for (var i = 0; i < orderedIds.length; i++) {
      final moved =
          await (_db.update(_db.attachments)..where((a) => a.id.equals(orderedIds[i]) & a.sortOrder.equals(i).not()))
              .write(AttachmentsCompanion(sortOrder: Value(i), updatedAt: Value(DateTime.now().toUtc())));
      if (moved > 0) await _changed(orderedIds[i]);
    }
  });

  @override
  Future<void> delete(String id) async {
    final row = await _row(id);
    if (row == null) return;
    // The row goes first: a file without a row only takes up space.
    if (_tracker.keepTombstones) {
      final now = DateTime.now().toUtc();
      await (_db.update(_db.attachments)..where((a) => a.id.equals(id))).write(
        AttachmentsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          fileName: const Value(''),
          relativePath: const Value(''),
        ),
      );
      await _tracker.discard(row.remoteKey);
      await _changed(id);
    } else {
      await (_db.delete(_db.attachments)..where((a) => a.id.equals(id))).go();
    }
    if (row.relativePath.isEmpty) return;
    try {
      final path = FileStorage.resolveInside((await _files.attachmentsDir()).path, row.relativePath);
      final dir = Directory(p.dirname(path));
      if (await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException {
      // Already gone.
    }
  }

  @override
  Future<void> deleteOf(AttachmentOwner owner, Iterable<String> ownerIds) async {
    final rows = await (_db.select(
      _db.attachments,
    )..where((a) => a.deletedAt.isNull() & a.ownerType.equals(owner.index) & a.ownerId.isIn(ownerIds.toList()))).get();
    for (final r in rows) {
      await delete(r.id);
    }
  }
}

class CaptureRepositoryImpl implements CaptureRepository {
  CaptureRepositoryImpl(this._db);
  final AppDatabase _db;

  @override
  Stream<List<VoiceCapture>> watchRecent({int limit = 30}) =>
      (_db.select(_db.captures)
            ..orderBy([(c) => OrderingTerm.desc(c.createdAt)])
            ..limit(limit))
          .watch()
          .map((r) => r.map((e) => e.toEntity()).toList());

  @override
  Stream<VoiceCapture?> watchCapture(String id) =>
      (_db.select(_db.captures)..where((c) => c.id.equals(id))).watchSingleOrNull().map((r) => r?.toEntity());

  @override
  Future<VoiceCapture?> get(String id) async =>
      (await (_db.select(_db.captures)..where((c) => c.id.equals(id))).getSingleOrNull())?.toEntity();

  @override
  Future<VoiceCapture> create({required String audioPath, int durationMs = 0}) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    await _db
        .into(_db.captures)
        .insert(
          CapturesCompanion.insert(
            id: id,
            audioPath: audioPath,
            status: CaptureStatus.recorded.index,
            createdAt: now,
            updatedAt: now,
            durationMs: Value(durationMs),
          ),
        );
    return (await get(id))!;
  }

  @override
  Future<void> update(
    String id, {
    CaptureStatus? status,
    int? durationMs,
    String? transcript,
    String? language,
    String? resultJson,
    String? error,
    String? quality,
    bool clearQuality = false,
    bool clearError = false,
    bool incrementAttempts = false,
  }) async {
    if (incrementAttempts) {
      await _db.customStatement('UPDATE captures SET attempts = attempts + 1 WHERE id = ?', [id]);
    }
    await (_db.update(_db.captures)..where((c) => c.id.equals(id))).write(
      CapturesCompanion(
        status: status == null ? const Value.absent() : Value(status.index),
        durationMs: durationMs == null ? const Value.absent() : Value(durationMs),
        transcript: transcript == null ? const Value.absent() : Value(transcript),
        language: language == null ? const Value.absent() : Value(language),
        resultJson: resultJson == null ? const Value.absent() : Value(resultJson),
        quality: clearQuality ? const Value(null) : (quality == null ? const Value.absent() : Value(quality)),
        error: clearError ? const Value(null) : (error == null ? const Value.absent() : Value(error)),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  /// Captures that still need work (including ones interrupted by the OS
  /// killing the app mid-step: those are "working" states on cold start).
  @override
  Future<List<VoiceCapture>> pending() async {
    final working = [
      CaptureStatus.recorded,
      CaptureStatus.transcribing,
      CaptureStatus.transcribed,
      CaptureStatus.analyzing,
    ].map((s) => s.index).toList();
    final rows =
        await (_db.select(_db.captures)
              ..where((c) => c.status.isIn(working))
              ..orderBy([(c) => OrderingTerm.asc(c.createdAt)]))
            .get();
    return rows.map((r) => r.toEntity()).toList();
  }

  @override
  Future<void> delete(String id) => (_db.delete(_db.captures)..where((c) => c.id.equals(id))).go();
}

class SearchRepositoryImpl implements SearchRepository {
  SearchRepositoryImpl(this._db, this._notes, this._tasks);
  final AppDatabase _db;
  final NoteRepository _notes;
  final TaskRepository _tasks;

  @override
  Future<List<SearchHit>> search(String query) async {
    final fts = TextNormalizer.toFtsQuery(query);
    if (fts == null) return const [];
    final hits = await _db.searchIds(fts);
    final noteIds = [
      for (final h in hits)
        if (h.$1 == 'note') h.$2,
    ];
    final taskIds = [
      for (final h in hits)
        if (h.$1 == 'task') h.$2,
    ];
    final cardIds = [
      for (final h in hits)
        if (h.$1 == 'card') h.$2,
    ];
    final notes = {for (final n in await _notes.byIds(noteIds)) n.id: n};
    final tasks = {for (final t in await _tasks.byIds(taskIds)) t.id: t};
    final cards = {
      for (final r in await (_db.select(_db.cards)..where((c) => c.id.isIn(cardIds) & c.deletedAt.isNull())).get())
        r.id: FlashcardRepository.cardOf(r),
    };
    // Preserve FTS rank order across both types.
    return [
      for (final h in hits)
        if (h.$1 == 'note' && notes[h.$2] != null && !notes[h.$2]!.isTrashed)
          SearchHit.note(notes[h.$2]!)
        else if (h.$1 == 'task' && tasks[h.$2] != null && !tasks[h.$2]!.isTrashed)
          SearchHit.task(tasks[h.$2]!)
        else if (h.$1 == 'card' && cards[h.$2] != null)
          SearchHit.card(cards[h.$2]!),
    ];
  }
}
