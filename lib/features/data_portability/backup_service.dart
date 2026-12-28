import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/app_name.dart';
import '../../core/security/vault_crypto.dart';
import '../../core/services/file_storage.dart';
import '../../core/utils/text_normalizer.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/note_sealer.dart';
import '../../data/repositories/mappers.dart';
import '../notes/code/code_languages.dart';
import '../notes/export/export_files.dart';
import '../notes/export/markdown_import.dart';
import '../notes/note_export.dart';
import '../privacy/vault_service.dart';
import 'table_snapshot.dart';

class BackupError implements Exception {
  const BackupError(this.reason);
  final String reason;
  @override
  String toString() => 'BackupError($reason)';
}

class RestoreResult {
  const RestoreResult({required this.notes, required this.tasks, required this.files, this.lockedOut = 0});
  final int notes;
  final int tasks;
  final int files;

  /// Private notes left out because the recovery code wasn't given.
  final int lockedOut;
}

/// Full-fidelity backup in the documented `.nauta` format (see
/// docs/BACKUP_FORMAT.md): a zip with `manifest.json`, `data.json` and
/// `files/<attachmentId>/<original name>`.
///
/// Restore merges by id (newer `updated_at` wins) and never deletes local
/// data. Imports are untrusted input: entry names are validated, sizes are
/// capped (zip-bomb protection) and every record is type-checked.
class BackupService {
  BackupService(this._db, this._files, this._tracker, {VaultService? vault}) : _vaultOrNull = vault;
  final AppDatabase _db;
  final FileStorage _files;
  final ChangeTracker _tracker;
  final VaultService? _vaultOrNull;
  VaultService get _vault => _vaultOrNull ?? VaultService.to;

  static const format = 'nauta-backup';

  /// What backups were called while the app was Note It!. They still restore.
  static const _earlierFormat = 'noteit-backup';

  /// 2 adds everything version 1 left out (flashcards, counters, alarms,
  /// focus sessions, note history, recordings, code notes, attachment
  /// layout). Version 1 files still restore.
  static const formatVersion = 2;
  static const _maxEntries = 50000;
  static const _maxTotalBytes = 8 * 1024 * 1024 * 1024; // 8 GiB
  static const _maxDataJson = 256 * 1024 * 1024;

  /// Preferences worth carrying over; the rest of the key-value table is
  /// device state (running timers, sync position, scheduled alarms).
  static bool _isPreference(String key) => key.startsWith('pref.') && key != 'pref.onboarding';

  String _ts(DateTime? d) => d?.toUtc().toIso8601String() ?? '';

  /// [into] is where the file goes instead of the exports, which are
  /// cleared after a day.
  Future<File> createBackup({String? appVersion, Directory? into}) async {
    final out = into ?? await _files.exportsDir();
    final stamp = DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-');
    final path = p.join(out.path, 'Nauta-backup-$stamp.nauta');

    final data = <String, Object?>{};
    // One transaction = one consistent moment, even while the app is in use.
    await _db.transaction(() async {
      for (final t in TableSnapshot.all(_db)) {
        final where = switch (t.name) {
          // A recording still in progress has no finished file yet.
          'recordings' => 'status <> ${CaptureStatus.recording.index}',
          // Files that are only in the cloud aren't part of it.
          'attachments' => "relative_path <> ''",
          _ => null,
        };
        data[t.name] = await t.export(_db, where: where);
      }
      final kv = await _db.select(_db.keyValues).get();
      data['preferences'] = {
        for (final e in kv)
          if (_isPreference(e.key)) e.key: e.value,
      };
      // Locked notes stay encrypted in the backup; this lets the recovery
      // code open them elsewhere.
      if (_vault.portable case final v?) data['vault'] = v;
    });

    final files = <(File, String)>[];
    for (final (name, folder, base) in [
      ('attachments', 'files', await _files.attachmentsDir()),
      ('recordings', 'recordings', await _files.recordingsDir()),
    ]) {
      for (final row in data[name]! as List<Map<String, Object?>>) {
        final relative = row['path']! as String;
        final f = File(FileStorage.resolveInside(base.path, relative));
        row['path'] = '$folder/$relative';
        if (await f.exists()) files.add((f, '$folder/$relative'));
      }
    }

    final manifest = {
      'format': format,
      'version': formatVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'app': {'name': kAppName, 'version': appVersion},
      'counts': {
        for (final e in data.entries)
          if (e.value case final List rows) e.key: rows.length,
      },
    };

    final enc = ZipFileEncoder()..create(path);
    enc.addArchiveFile(ArchiveFile.string('manifest.json', const JsonEncoder.withIndent('  ').convert(manifest)));
    enc.addArchiveFile(ArchiveFile.string('data.json', jsonEncode(data)));
    for (final (file, name) in files) {
      await enc.addFile(file, name);
    }
    await enc.close();
    return File(path);
  }

  /// [foreignKey] is asked for when the backup has private notes from another
  /// private space than the one on this phone. It returns that space's key,
  /// or null to leave those notes out. This phone's space must be open then.
  Future<RestoreResult> restore(
    String path, {
    Future<Uint8List?> Function(Map<Object?, Object?> vault)? foreignKey,
  }) async {
    final input = InputFileStream(path);
    try {
      final archive = ZipDecoder().decodeStream(input);
      checkArchive(archive);
      final manifestFile = archive.findFile('manifest.json');
      final dataFile = archive.findFile('data.json');
      if (manifestFile == null || dataFile == null || dataFile.size > _maxDataJson) throw const BackupError('invalid');
      final manifest = jsonDecode(utf8.decode(manifestFile.readBytes()!));
      if (manifest is! Map || (manifest['format'] != format && manifest['format'] != _earlierFormat))
        throw const BackupError('invalid');
      final version = manifest['version'];
      if (version is! num) throw const BackupError('invalid');
      if (version > formatVersion) throw const BackupError('newer_version');
      final data = jsonDecode(utf8.decode(dataFile.readBytes()!));
      if (data is! Map) throw const BackupError('invalid');

      final lockedOut = await _bringPrivate(data, foreignKey);
      final changed = <String, int>{};
      await _db.transaction(() async {
        for (final t in TableSnapshot.all(_db)) {
          if (t.name == 'attachments' || t.name == 'recordings') continue; // with their files, below
          for (final row in _list(data[t.name])) {
            final r = await t.import(_db, _tracker, row);
            if (r == RowResult.added || r == RowResult.updated) changed[t.name] = (changed[t.name] ?? 0) + 1;
          }
        }
        // Preferences only fill gaps: what's set on this device stays.
        if (data['preferences'] case final Map prefs) {
          for (final MapEntry(:key, :value) in prefs.entries) {
            if (key is! String || value is! String || !_isPreference(key) || value.length > 10000) continue;
            if (await _db.getKv(key) == null) await _db.setKv(key, value);
          }
        }
      });

      var files = 0;
      final attachments = TableSnapshot.attachments(_db);
      for (final row in _list(data['attachments'])) {
        if (await _restoreAttachment(archive, attachments, row)) files++;
      }
      final recordings = TableSnapshot.captures(_db);
      for (final row in _list(data['recordings'])) {
        await _restoreRecording(archive, recordings, row);
      }
      return RestoreResult(
        notes: changed['notes'] ?? 0,
        tasks: changed['tasks'] ?? 0,
        files: files,
        lockedOut: lockedOut,
      );
    } on FormatException {
      throw const BackupError('invalid');
    } finally {
      await input.close();
    }
  }

  /// The key of the backup's own private space while its rows are read.
  Uint8List? _otherKey;

  /// Makes the backup's private notes readable by this phone's private space:
  /// takes over the space when there is none, or re-encrypts its notes.
  /// Returns how many notes had to be left out.
  Future<int> _bringPrivate(Map data, Future<Uint8List?> Function(Map<Object?, Object?>)? foreignKey) async {
    _otherKey = null;
    final notes = _list(data['notes']), history = _list(data['noteHistory']), files = _list(data['attachments']);
    bool sealed(Object? v) => v is String && isSealedText(v);
    final locked = {
      for (final n in notes)
        if (sealed(n['cipher'])) n['id'],
    };
    if (locked.isEmpty) return 0;
    final vault = data['vault'];
    if (VaultService.isPortable(vault)) {
      if (!_vault.exists.value) await _vault.adopt(vault as Map);
      if (_vault.id == (vault as Map)['id']) return 0;
      final key = await foreignKey?.call(vault);
      if (key != null && _vault.isOpen) {
        _otherKey = key;
        String again(Object? v) => _vault.seal(VaultCrypto.openText(key, v! as String));
        try {
          for (final n in notes) {
            if (sealed(n['cipher'])) n['cipher'] = again(n['cipher']);
          }
          for (final h in history) {
            if (sealed(h['body'])) h['body'] = again(h['body']);
          }
          for (final f in files) {
            if (sealed(f['fileName'])) f['fileName'] = again(f['fileName']);
          }
          return 0;
        } on VaultDamaged {
          throw const BackupError('invalid');
        }
      }
    }
    // Without the key these rows would be unreadable for good.
    data['notes'] = notes.where((n) => !locked.contains(n['id'])).toList();
    data['noteHistory'] = history.where((h) => !locked.contains(h['noteId'])).toList();
    data['attachments'] = files.where((f) => !locked.contains(f['ownerId'])).toList();
    return locked.length;
  }

  /// Unpacks one file into private storage and records it only once its size
  /// and hash are right.
  Future<bool> _restoreAttachment(Archive archive, TableSnapshot table, Map row) async {
    final id = row['id'];
    final sealed = row['isEncrypted'] == true;
    final fileName = _str(row['fileName'], sealed ? 4000 : 255);
    if (sealed && !isSealedText(fileName)) return false;
    final entry = row['path'] is String ? archive.findFile(row['path'] as String) : null;
    if (!TableSnapshot.isId(id) || fileName.isEmpty || entry == null) return false;
    final local = await (_db.select(_db.attachments)..where((x) => x.id.equals(id as String))).getSingleOrNull();
    if (local != null && local.deletedAt == null) return false;
    final base = (await _files.attachmentsDir()).path;
    final relative = p.join(id as String, sealed ? 'sealed' : FileStorage.sanitizeFileName(fileName));
    final dest = File(FileStorage.resolveInside(base, relative));
    await _extract(entry, dest);
    var hash = await FileStorage.sha256Of(dest);
    if (row['sha256'] is String && row['sha256'] != hash) {
      await dest.parent.delete(recursive: true);
      return false;
    }
    if (_otherKey case final key? when sealed) {
      final clear = '${dest.path}.clear';
      try {
        await VaultCrypto.openFile(key, dest.path, clear);
        await _vault.sealFile(clear, dest.path);
        hash = await FileStorage.sha256Of(dest);
      } on VaultDamaged {
        await dest.parent.delete(recursive: true);
        return false;
      } finally {
        if (await File(clear).exists()) await File(clear).delete();
      }
    }
    final mime = _str(row['mimeType'], 120);
    final result = await table.import(
      _db,
      _tracker,
      row,
      fixed: {
        'file_name': fileName,
        'relative_path': relative,
        'sha256': hash,
        if (!sealed) 'size_bytes': await dest.length(),
        'mime_type': mime.isEmpty ? 'application/octet-stream' : mime,
      },
    );
    return result == RowResult.added || result == RowResult.updated;
  }

  Future<void> _restoreRecording(Archive archive, TableSnapshot table, Map row) async {
    final path = row['path'];
    final id = row['id'];
    if (path is! String || !TableSnapshot.isId(id)) return;
    if (await (_db.select(_db.captures)..where((c) => c.id.equals(id as String))).getSingleOrNull() != null) return;
    final name = FileStorage.sanitizeFileName(p.basename(path));
    final dest = File(FileStorage.resolveInside((await _files.recordingsDir()).path, name));
    final entry = archive.findFile(path);
    // The transcript is worth keeping even when the audio is gone.
    if (entry != null && !await dest.exists()) await _extract(entry, dest);
    await table.import(_db, _tracker, row, fixed: {'audio_path': name});
  }

  static Future<void> _extract(ArchiveFile entry, File dest) async {
    await dest.parent.create(recursive: true);
    final out = OutputFileStream(dest.path);
    entry.writeContent(out);
    await out.close();
  }

  /// Rejects archives that are too big or name files outside their folder.
  static void checkArchive(Archive archive) {
    if (archive.length > _maxEntries) throw const BackupError('too_many_entries');
    var total = 0;
    for (final f in archive) {
      total += f.size;
      if (total > _maxTotalBytes) throw const BackupError('too_large');
      _checkEntryName(f.name);
    }
  }

  static void _checkEntryName(String name) {
    final n = name.replaceAll('\\', '/');
    if (n.startsWith('/') || n.split('/').contains('..') || n.contains('\u0000')) {
      throw const BackupError('unsafe_path');
    }
  }

  static String _str(Object? v, int max) => v is String ? (v.length > max ? v.substring(0, max) : v) : '';
  static int? _int(Object? v) => v is num ? v.toInt() : null;
  static int? _minute(Object? v) {
    final m = _int(v);
    return m != null && m >= 0 && m < 1440 ? m : null;
  }

  static List<Map> _list(Object? v) => v is List ? v.whereType<Map>().toList() : const [];

  // ------------------------------------------------------------- exports

  /// Every note as a file other apps can open: Markdown for text, the
  /// source file for code. A note with attachments gets its own folder, with
  /// the original files next to it. Locked notes are left out: these files
  /// can be read by anyone.
  Future<File> exportNotes() async {
    final out = await _files.exportsDir();
    final path = p.join(out.path, 'Nauta-notes-${DateTime.now().millisecondsSinceEpoch}.zip');
    final notes = await (_db.select(
      _db.notes,
    )..where((n) => n.deletedAt.isNull() & n.trashedAt.isNull() & n.cipher.isNull())).get();
    final rows =
        await (_db.select(_db.attachments)..where(
              (a) =>
                  a.deletedAt.isNull() &
                  a.ownerType.equals(AttachmentOwner.note.index) &
                  a.isEncrypted.equals(false) &
                  a.relativePath.equals('').not(),
            ))
            .get();
    final owned = <String, List<Attachment>>{};
    for (final a in rows) {
      if (a.ownerId case final id?) (owned[id] ??= []).add(a.toEntity());
    }
    final base = (await _files.attachmentsDir()).path;
    final enc = ZipFileEncoder()..create(path);
    final used = <String>{};
    for (final row in notes) {
      final n = row.toEntity();
      var name = NoteExporter.fileStem(n);
      for (var i = 2; !used.add(name.toLowerCase()); i++) {
        name = '${NoteExporter.fileStem(n)} ($i)';
      }
      final files = await ExportFile.prepare(
        owned[n.id] ?? const [],
        (a) async => FileStorage.resolveInside(base, a.relativePath),
      );
      final folder = files.isEmpty ? '' : '$name/';
      if (n.isCode) {
        enc.addArchiveFile(ArchiveFile.string('$folder${NoteExporter.sourceFileName(n, stem: name)}', n.plainText));
      } else {
        final front = '---\ncreated: ${_ts(n.createdAt)}\nupdated: ${_ts(n.updatedAt)}\n---\n\n';
        enc.addArchiveFile(
          ArchiveFile.string('$folder$name.md', '$front${NoteExporter.toMarkdown(n, files: files)}\n'),
        );
      }
      for (final f in files) {
        await enc.addFile(f.file, '${folder}attachments/${f.name}');
      }
    }
    await enc.close();
    return File(path);
  }

  Future<File> exportTasksCsv() async {
    final out = await _files.exportsDir();
    final path = p.join(out.path, 'Nauta-tasks-${DateTime.now().millisecondsSinceEpoch}.csv');
    final tasks = await (_db.select(_db.tasks)..where((t) => t.deletedAt.isNull() & t.trashedAt.isNull())).get();
    String cell(Object? v) {
      var s = '${v ?? ''}';
      // Neutralize spreadsheet formula injection.
      if (s.isNotEmpty && '=+-@\t\r'.contains(s[0])) s = "'$s";
      return '"${s.replaceAll('"', '""')}"';
    }

    final b = StringBuffer('\uFEFFtitle,notes,due_date,due_time,priority,done,completed_at,repeat\n');
    for (final t in tasks) {
      final time = t.dueMinute == null
          ? ''
          : '${(t.dueMinute! ~/ 60).toString().padLeft(2, '0')}:${(t.dueMinute! % 60).toString().padLeft(2, '0')}';
      b.writeln(
        [
          t.title,
          t.notes,
          t.dueDate ?? '',
          time,
          t.priority,
          t.isDone ? 1 : 0,
          t.completedAt == null ? '' : _ts(t.completedAt),
          t.recurrence ?? '',
        ].map(cell).join(','),
      );
    }
    await File(path).writeAsString(b.toString());
    return File(path);
  }

  /// Imports text files as notes. Source-code files (by extension) become
  /// code notes with their content kept exactly (only CRLF → LF). Markdown
  /// becomes a formatted note; plain text is kept as written, titled by its
  /// file name.
  Future<int> importTextFiles(List<File> files, {List<String>? names}) async {
    var count = 0;
    final now = DateTime.now().toUtc();
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      if (await f.length() > 5 * 1024 * 1024) continue;
      final name = names != null && i < names.length ? names[i] : p.basename(f.path);
      final text = utf8.decode(await f.readAsBytes(), allowMalformed: true).replaceAll('\r\n', '\n');
      final lang = languageForExtension(p.extension(name));
      if (lang != null && lang.id != 'plaintext' && lang.id != 'markdown') {
        final id = const Uuid().v4();
        final title = p.basename(name);
        await _db
            .into(_db.notes)
            .insert(
              NotesCompanion.insert(
                id: id,
                createdAt: now,
                updatedAt: now,
                title: Value(title.length > 300 ? title.substring(0, 300) : title),
                plainText: Value(text),
                kind: Value(NoteKind.code.index),
                codeLanguage: Value(lang.id),
                source: Value(NoteSource.import.index),
              ),
            );
        await _db.upsertSearch(
          entityId: id,
          entityType: 'note',
          title: TextNormalizer.normalize(title),
          body: TextNormalizer.normalize(text),
        );
        await _tracker.track(SyncEntity.notes, id);
        count++;
        continue;
      }
      final markdown = lang?.id == 'markdown' || const {'.md', '.markdown'}.contains(p.extension(name).toLowerCase());
      var title = p.basenameWithoutExtension(name);
      var body = '';
      var rest = text.trimRight();
      if (markdown) {
        final m = MarkdownImport.parse(text);
        title = m.title ?? title;
        body = m.body;
        rest = m.plainText;
      }
      final id = const Uuid().v4();
      await _db
          .into(_db.notes)
          .insert(
            NotesCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              title: Value(title.length > 300 ? title.substring(0, 300) : title),
              body: Value(body),
              plainText: Value(rest),
              source: Value(NoteSource.import.index),
            ),
          );
      await _db.upsertSearch(
        entityId: id,
        entityType: 'note',
        title: TextNormalizer.normalize(title),
        body: TextNormalizer.normalize(rest),
      );
      await _tracker.track(SyncEntity.notes, id);
      count++;
    }
    return count;
  }

  /// Imports tasks from a CSV with at least a `title` column (our export
  /// format, or most to-do app exports).
  Future<int> importTasksCsv(File f) async {
    if (await f.length() > 10 * 1024 * 1024) throw const BackupError('too_large');
    final rows = parseCsv(utf8.decode(await f.readAsBytes(), allowMalformed: true).replaceFirst('\uFEFF', ''));
    if (rows.isEmpty) return 0;
    final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
    final ti = header.indexOf('title');
    if (ti < 0) throw const BackupError('invalid');
    int col(String n) => header.indexOf(n);
    var count = 0;
    final now = DateTime.now().toUtc();
    for (final r in rows.skip(1)) {
      String at(int i) => i >= 0 && i < r.length ? r[i].replaceFirst(RegExp("^'"), '') : '';
      final title = at(ti).trim();
      if (title.isEmpty) continue;
      final time = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(at(col('due_time')));
      final id = const Uuid().v4();
      final done = at(col('done')) == '1' || at(col('done')).toLowerCase() == 'true';
      await _db
          .into(_db.tasks)
          .insert(
            TasksCompanion.insert(
              id: id,
              title: title.length > 500 ? title.substring(0, 500) : title,
              createdAt: now,
              updatedAt: now,
              notes: Value(at(col('notes'))),
              dueDate: Value(LocalDate.tryParse(at(col('due_date')))?.key),
              dueMinute: Value(time == null ? null : _minute(int.parse(time[1]!) * 60 + int.parse(time[2]!))),
              priority: Value((int.tryParse(at(col('priority'))) ?? 0).clamp(0, 3)),
              isDone: Value(done),
              completedAt: Value(done ? now : null),
            ),
          );
      await _db.upsertSearch(entityId: id, entityType: 'task', title: TextNormalizer.normalize(title), body: '');
      await _tracker.track(SyncEntity.tasks, id);
      count++;
    }
    return count;
  }

  /// RFC 4180 CSV parser (quoted fields, escaped quotes, newlines in quotes).
  static List<List<String>> parseCsv(String input) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var quoted = false;
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (quoted) {
        if (ch == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            quoted = false;
          }
        } else {
          field.write(ch);
        }
      } else if (ch == '"') {
        quoted = true;
      } else if (ch == ',') {
        row.add(field.toString());
        field.clear();
      } else if (ch == '\n' || ch == '\r') {
        if (ch == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++;
        row.add(field.toString());
        field.clear();
        if (row.any((c) => c.isNotEmpty)) rows.add(row);
        row = <String>[];
      } else {
        field.write(ch);
      }
    }
    row.add(field.toString());
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    return rows;
  }
}
