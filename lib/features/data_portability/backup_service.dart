import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/services/file_storage.dart';
import '../../core/utils/text_normalizer.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../domain/entities/entities.dart';
import '../notes/code/code_languages.dart';

class BackupError implements Exception {
  const BackupError(this.reason);
  final String reason;
  @override
  String toString() => 'BackupError($reason)';
}

class RestoreResult {
  const RestoreResult({required this.notes, required this.tasks, required this.files});
  final int notes;
  final int tasks;
  final int files;
}

/// Full-fidelity backup in the documented `.noteit` format (see
/// docs/BACKUP_FORMAT.md): a zip with `manifest.json`, `data.json` and
/// `files/<attachmentId>/<original name>`.
///
/// Restore merges by id (newer `updated_at` wins) and never deletes local
/// data. Imports are untrusted input: entry names are validated, sizes are
/// capped (zip-bomb protection) and every record is type-checked.
class BackupService {
  BackupService(this._db, this._files, this._tracker);
  final AppDatabase _db;
  final FileStorage _files;
  final ChangeTracker _tracker;

  static const format = 'noteit-backup';
  static const formatVersion = 1;
  static const _maxEntries = 50000;
  static const _maxTotalBytes = 8 * 1024 * 1024 * 1024; // 8 GiB
  static const _maxDataJson = 256 * 1024 * 1024;

  String _ts(DateTime? d) => d?.toUtc().toIso8601String() ?? '';

  Future<File> createBackup({String? appVersion}) async {
    final out = await _files.exportsDir();
    final stamp = DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-');
    final path = p.join(out.path, 'NoteIt-backup-$stamp.noteit');
    final notes = await (_db.select(_db.notes)..where((n) => n.deletedAt.isNull())).get();
    final tasks = await (_db.select(_db.tasks)..where((t) => t.deletedAt.isNull())).get();
    final folders = await (_db.select(_db.folders)..where((f) => f.deletedAt.isNull())).get();
    final tags = await (_db.select(_db.tags)..where((t) => t.deletedAt.isNull())).get();
    final comps = await (_db.select(_db.taskCompletions)..where((c) => c.deletedAt.isNull())).get();
    final atts = await (_db.select(_db.attachments)..where((a) => a.deletedAt.isNull())).get();

    final data = {
      'folders': [
        for (final f in folders)
          {
            'id': f.id,
            'name': f.name,
            'color': f.color,
            'icon': f.icon,
            'kind': f.kind,
            'sortOrder': f.sortOrder,
            'createdAt': _ts(f.createdAt),
            'updatedAt': _ts(f.updatedAt),
          },
      ],
      'tags': [
        for (final t in tags)
          {'id': t.id, 'name': t.name, 'color': t.color, 'createdAt': _ts(t.createdAt), 'updatedAt': _ts(t.updatedAt)},
      ],
      'notes': [
        for (final n in notes)
          {
            'id': n.id,
            'title': n.title,
            'body': n.body,
            'plainText': n.plainText,
            'folderId': n.folderId,
            'tagIds': jsonDecode(n.tagIds),
            'tint': n.tint,
            'isPinned': n.isPinned,
            'isFavorite': n.isFavorite,
            'isArchived': n.isArchived,
            'source': n.source,
            'trashedAt': n.trashedAt == null ? null : _ts(n.trashedAt),
            'createdAt': _ts(n.createdAt),
            'updatedAt': _ts(n.updatedAt),
          },
      ],
      'tasks': [
        for (final t in tasks)
          {
            'id': t.id,
            'title': t.title,
            'notes': t.notes,
            'priority': t.priority,
            'dueDate': t.dueDate,
            'dueMinute': t.dueMinute,
            'reminderMinutesBefore': t.reminderMinutesBefore,
            'isDone': t.isDone,
            'completedAt': t.completedAt == null ? null : _ts(t.completedAt),
            'folderId': t.folderId,
            'tagIds': jsonDecode(t.tagIds),
            'parentId': t.parentId,
            'sortOrder': t.sortOrder,
            'recurrence': t.recurrence == null ? null : jsonDecode(t.recurrence!),
            'plannedFor': t.plannedFor,
            'trashedAt': t.trashedAt == null ? null : _ts(t.trashedAt),
            'createdAt': _ts(t.createdAt),
            'updatedAt': _ts(t.updatedAt),
          },
      ],
      'completions': [
        for (final c in comps)
          {'id': c.id, 'taskId': c.taskId, 'date': c.occurrenceDate, 'completedAt': _ts(c.completedAt)},
      ],
      'attachments': [
        for (final a in atts)
          {
            'id': a.id,
            'fileName': a.fileName,
            'mimeType': a.mimeType,
            'sizeBytes': a.sizeBytes,
            'sha256': a.sha256,
            'ownerType': a.ownerType,
            'ownerId': a.ownerId,
            'createdAt': _ts(a.createdAt),
            'path': 'files/${a.relativePath}',
          },
      ],
    };
    final manifest = {
      'format': format,
      'version': formatVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'app': {'name': 'Note It!', 'version': appVersion},
      'counts': {for (final e in data.entries) e.key: (e.value as List).length},
    };

    final enc = ZipFileEncoder()..create(path);
    enc.addArchiveFile(ArchiveFile.string('manifest.json', const JsonEncoder.withIndent('  ').convert(manifest)));
    enc.addArchiveFile(ArchiveFile.string('data.json', jsonEncode(data)));
    final base = (await _files.attachmentsDir()).path;
    for (final a in atts) {
      final f = File(FileStorage.resolveInside(base, a.relativePath));
      if (await f.exists()) await enc.addFile(f, 'files/${a.relativePath}');
    }
    await enc.close();
    return File(path);
  }

  Future<RestoreResult> restore(String path) async {
    final input = InputFileStream(path);
    try {
      final archive = ZipDecoder().decodeStream(input);
      if (archive.length > _maxEntries) throw const BackupError('too_many_entries');
      var total = 0;
      for (final f in archive) {
        total += f.size;
        if (total > _maxTotalBytes) throw const BackupError('too_large');
        _checkEntryName(f.name);
      }
      final manifestFile = archive.findFile('manifest.json');
      final dataFile = archive.findFile('data.json');
      if (manifestFile == null || dataFile == null || dataFile.size > _maxDataJson) throw const BackupError('invalid');
      final manifest = jsonDecode(utf8.decode(manifestFile.readBytes()!));
      if (manifest is! Map || manifest['format'] != format || (manifest['version'] as num? ?? 99) > formatVersion) {
        throw const BackupError('invalid');
      }
      final data = jsonDecode(utf8.decode(dataFile.readBytes()!));
      if (data is! Map) throw const BackupError('invalid');

      var notesCount = 0, tasksCount = 0, filesCount = 0;
      await _db.transaction(() async {
        for (final f in _list(data['folders'])) {
          final id = _uuid(f['id']);
          final name = _str(f['name'], 80);
          if (id == null || name.isEmpty) continue;
          if (!await _incomingNewer(_db.folders, id, f)) continue;
          await _db
              .into(_db.folders)
              .insertOnConflictUpdate(
                FoldersCompanion.insert(
                  id: id,
                  name: name,
                  color: _int(f['color']) ?? 0xFF6E5BF5,
                  createdAt: _date(f['createdAt']),
                  updatedAt: _date(f['updatedAt']),
                  icon: Value(_str(f['icon'], 40).isEmpty ? 'folder' : _str(f['icon'], 40)),
                  kind: Value((_int(f['kind']) ?? 2).clamp(0, 2)),
                  sortOrder: Value(_int(f['sortOrder']) ?? 0),
                ),
              );
          await _tracker.track(SyncEntity.folders, id);
        }
        for (final t in _list(data['tags'])) {
          final id = _uuid(t['id']);
          final name = _str(t['name'], 40);
          if (id == null || name.isEmpty) continue;
          if (!await _incomingNewer(_db.tags, id, t)) continue;
          await _db
              .into(_db.tags)
              .insertOnConflictUpdate(
                TagsCompanion.insert(
                  id: id,
                  name: name,
                  color: _int(t['color']) ?? 0xFF6E5BF5,
                  createdAt: _date(t['createdAt']),
                  updatedAt: _date(t['updatedAt']),
                ),
              );
          await _tracker.track(SyncEntity.tags, id);
        }
        for (final n in _list(data['notes'])) {
          final id = _uuid(n['id']);
          if (id == null || !await _incomingNewer(_db.notes, id, n)) continue;
          final title = _str(n['title'], 2000);
          final plain = _str(n['plainText'], 2000000);
          await _db
              .into(_db.notes)
              .insertOnConflictUpdate(
                NotesCompanion.insert(
                  id: id,
                  createdAt: _date(n['createdAt']),
                  updatedAt: _date(n['updatedAt']),
                  title: Value(title),
                  body: Value(_str(n['body'], 4000000)),
                  plainText: Value(plain),
                  folderId: Value(_uuid(n['folderId'])),
                  tagIds: Value(_ids(n['tagIds'])),
                  tint: Value((_int(n['tint']) ?? 0).clamp(0, 7)),
                  isPinned: Value(n['isPinned'] == true),
                  isFavorite: Value(n['isFavorite'] == true),
                  isArchived: Value(n['isArchived'] == true),
                  source: Value((_int(n['source']) ?? 0).clamp(0, NoteSource.values.length - 1)),
                  trashedAt: Value(_dateOrNull(n['trashedAt'])),
                ),
              );
          await _db.upsertSearch(
            entityId: id,
            entityType: 'note',
            title: TextNormalizer.normalize(title),
            body: TextNormalizer.normalize(plain),
          );
          await _tracker.track(SyncEntity.notes, id);
          notesCount++;
        }
        for (final t in _list(data['tasks'])) {
          final id = _uuid(t['id']);
          final title = _str(t['title'], 2000);
          if (id == null || title.isEmpty || !await _incomingNewer(_db.tasks, id, t)) continue;
          final rec = t['recurrence'] == null ? null : RecurrenceRule.tryDecode(jsonEncode(t['recurrence']));
          final notes = _str(t['notes'], 200000);
          await _db
              .into(_db.tasks)
              .insertOnConflictUpdate(
                TasksCompanion.insert(
                  id: id,
                  title: title,
                  createdAt: _date(t['createdAt']),
                  updatedAt: _date(t['updatedAt']),
                  notes: Value(notes),
                  priority: Value((_int(t['priority']) ?? 0).clamp(0, 3)),
                  dueDate: Value(LocalDate.tryParse(t['dueDate'] as String?)?.key),
                  dueMinute: Value(_minute(t['dueMinute'])),
                  reminderMinutesBefore: Value(_int(t['reminderMinutesBefore'])),
                  isDone: Value(t['isDone'] == true),
                  completedAt: Value(_dateOrNull(t['completedAt'])),
                  folderId: Value(_uuid(t['folderId'])),
                  tagIds: Value(_ids(t['tagIds'])),
                  parentId: Value(_uuid(t['parentId'])),
                  sortOrder: Value(_int(t['sortOrder']) ?? 0),
                  recurrence: Value(rec?.encode()),
                  plannedFor: Value(LocalDate.tryParse(t['plannedFor'] as String?)?.key),
                  trashedAt: Value(_dateOrNull(t['trashedAt'])),
                ),
              );
          await _db.upsertSearch(
            entityId: id,
            entityType: 'task',
            title: TextNormalizer.normalize(title),
            body: TextNormalizer.normalize(notes),
          );
          await _tracker.track(SyncEntity.tasks, id);
          tasksCount++;
        }
        for (final c in _list(data['completions'])) {
          final id = _uuid(c['id']);
          final taskId = _uuid(c['taskId']);
          final date = LocalDate.tryParse(c['date'] as String?);
          if (id == null || taskId == null || date == null) continue;
          final now = DateTime.now().toUtc();
          await _db
              .into(_db.taskCompletions)
              .insert(
                TaskCompletionsCompanion.insert(
                  id: id,
                  taskId: taskId,
                  occurrenceDate: date.key,
                  completedAt: _dateOrNull(c['completedAt']) ?? now,
                  createdAt: now,
                  updatedAt: now,
                ),
                mode: InsertMode.insertOrIgnore,
              );
          await _tracker.track(SyncEntity.completions, id);
        }
      });

      // Files: extract into private storage, verifying size and hash.
      final base = (await _files.attachmentsDir()).path;
      for (final a in _list(data['attachments'])) {
        final id = _uuid(a['id']);
        final fileName = _str(a['fileName'], 255);
        final entry = a['path'] is String ? archive.findFile(a['path'] as String) : null;
        if (id == null || fileName.isEmpty || entry == null) continue;
        final exists = await (_db.select(_db.attachments)..where((x) => x.id.equals(id))).getSingleOrNull();
        if (exists != null) continue;
        final relative = p.join(id, FileStorage.sanitizeFileName(fileName));
        final dest = File(FileStorage.resolveInside(base, relative));
        await dest.parent.create(recursive: true);
        final out = OutputFileStream(dest.path);
        entry.writeContent(out);
        await out.close();
        final hash = await FileStorage.sha256Of(dest);
        if (a['sha256'] is String && a['sha256'] != hash) {
          await dest.parent.delete(recursive: true);
          continue;
        }
        final now = DateTime.now().toUtc();
        await _db
            .into(_db.attachments)
            .insert(
              AttachmentsCompanion.insert(
                id: id,
                fileName: fileName,
                mimeType: _str(a['mimeType'], 120).isEmpty ? 'application/octet-stream' : _str(a['mimeType'], 120),
                sizeBytes: await dest.length(),
                sha256: hash,
                relativePath: relative,
                createdAt: _dateOrNull(a['createdAt']) ?? now,
                updatedAt: now,
                ownerType: Value((_int(a['ownerType']) ?? 2).clamp(0, 2)),
                ownerId: Value(_uuid(a['ownerId'])),
              ),
            );
        filesCount++;
      }
      return RestoreResult(notes: notesCount, tasks: tasksCount, files: filesCount);
    } on FormatException {
      throw const BackupError('invalid');
    } finally {
      await input.close();
    }
  }

  static void _checkEntryName(String name) {
    final n = name.replaceAll('\\', '/');
    if (n.startsWith('/') || n.split('/').contains('..') || n.contains('\u0000')) {
      throw const BackupError('unsafe_path');
    }
  }

  Future<bool> _incomingNewer(TableInfo table, String id, Map m) async {
    final row = await _db
        .customSelect(
          'SELECT updated_at FROM ${table.actualTableName} WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .getSingleOrNull();
    if (row == null) return true;
    final local = DateTime.fromMillisecondsSinceEpoch(row.read<int>('updated_at') * 1000, isUtc: true);
    return _date(m['updatedAt']).isAfter(local);
  }

  static final _uuidRe = RegExp(r'^[0-9a-fA-F-]{36}$');
  static String? _uuid(Object? v) => v is String && _uuidRe.hasMatch(v) ? v : null;
  static String _str(Object? v, int max) => v is String ? (v.length > max ? v.substring(0, max) : v) : '';
  static int? _int(Object? v) => v is num ? v.toInt() : null;
  static int? _minute(Object? v) {
    final m = _int(v);
    return m != null && m >= 0 && m < 1440 ? m : null;
  }

  static DateTime _date(Object? v) => _dateOrNull(v) ?? DateTime.now().toUtc();
  static DateTime? _dateOrNull(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toUtc() : null;
  static List<Map> _list(Object? v) => v is List ? v.whereType<Map>().toList() : const [];
  static String _ids(Object? v) =>
      jsonEncode(v is List ? v.whereType<String>().where(_uuidRe.hasMatch).toSet().toList() : const <String>[]);

  // ------------------------------------------------------------- exports

  Future<File> exportNotesMarkdown() async {
    final out = await _files.exportsDir();
    final path = p.join(out.path, 'NoteIt-notes-${DateTime.now().millisecondsSinceEpoch}.zip');
    final notes = await (_db.select(_db.notes)..where((n) => n.deletedAt.isNull() & n.trashedAt.isNull())).get();
    final enc = ZipFileEncoder()..create(path);
    final used = <String>{};
    for (final n in notes) {
      var name = FileStorage.sanitizeFileName(n.title.trim().isEmpty ? 'note-${n.id.substring(0, 8)}' : n.title.trim());
      if (name.length > 80) name = name.substring(0, 80);
      var unique = name;
      for (var i = 2; !used.add(unique.toLowerCase()); i++) {
        unique = '$name ($i)';
      }
      final md = StringBuffer()
        ..writeln('---')
        ..writeln('created: ${_ts(n.createdAt)}')
        ..writeln('updated: ${_ts(n.updatedAt)}')
        ..writeln('---')
        ..writeln()
        ..writeln('# ${n.title}')
        ..writeln()
        ..writeln(n.plainText);
      enc.addArchiveFile(ArchiveFile.string('$unique.md', md.toString()));
    }
    await enc.close();
    return File(path);
  }

  Future<File> exportTasksCsv() async {
    final out = await _files.exportsDir();
    final path = p.join(out.path, 'NoteIt-tasks-${DateTime.now().millisecondsSinceEpoch}.csv');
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
  /// code notes with their content kept exactly (only CRLF → LF); .txt / .md
  /// become rich notes (first heading or line = title).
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
      final body = text.replaceFirst(RegExp(r'^---\n[\s\S]*?\n---\n'), '').trim();
      final lines = body.split('\n');
      final first = lines.isEmpty ? '' : lines.first.replaceFirst(RegExp(r'^#+\s*'), '').trim();
      final title = first.isEmpty ? p.basenameWithoutExtension(name) : first;
      final rest = lines.skip(1).join('\n').trim();
      final id = const Uuid().v4();
      await _db
          .into(_db.notes)
          .insert(
            NotesCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              title: Value(title.length > 300 ? title.substring(0, 300) : title),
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
