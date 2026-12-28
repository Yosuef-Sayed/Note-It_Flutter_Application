import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/file_storage.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/repositories/repositories.dart';
import '../../data_portability/backup_service.dart';
import 'export_files.dart';

/// A note and its attachments in one zip.
///
/// ```
/// Trip plan.md             the note in the chosen format
/// attachments/map.jpg      the original files, under their own names
/// note.json                lets the app rebuild the note exactly
/// ```
///
/// Only an export meant to come back into the app has `note.json`.
abstract final class NotePackage {
  static const _manifest = 'note.json';
  static const _format = 'nauta-note';

  /// Packages written while the app was Note It!.
  static const _earlierFormat = 'noteit-note';
  static const _version = 1;

  static Future<File> write(
    File out, {
    required Note note,
    required String documentName,
    required List<int> document,
    required List<ExportFile> files,
    required bool importable,
  }) async {
    final path = out.path;
    final about = importable ? manifest(note, files) : null;
    final originals = [
      for (final f in files) (path: f.file.path, name: 'attachments/${f.name}', packed: _packed(f.attachment.mimeType)),
    ];
    // Videos and recordings can be large: the screen keeps moving meanwhile.
    await Isolate.run(() => _zip(path, documentName, document, originals, about));
    return out;
  }

  /// Already compressed: trying again takes long and gains nothing.
  static bool _packed(String mime) =>
      (mime.startsWith('image/') && !mime.contains('svg') && !mime.contains('bmp')) ||
      mime.startsWith('video/') ||
      (mime.startsWith('audio/') && !mime.contains('wav')) ||
      mime.contains('zip') ||
      mime.contains('openxmlformats') ||
      mime == 'application/pdf';

  static Future<void> _zip(
    String out,
    String documentName,
    List<int> document,
    List<({String path, String name, bool packed})> files,
    String? manifest,
  ) async {
    final zip = ZipFileEncoder()..create(out);
    try {
      zip.addArchiveFile(ArchiveFile.bytes(documentName, document));
      for (final f in files) {
        await zip.addFile(File(f.path), f.name, f.packed ? ZipFileEncoder.store : null);
      }
      if (manifest != null) zip.addArchiveFile(ArchiveFile.string(_manifest, manifest));
    } finally {
      await zip.close();
    }
  }

  static String manifest(Note note, List<ExportFile> files) => const JsonEncoder.withIndent('  ').convert({
    'format': _format,
    'version': _version,
    'title': note.title,
    'body': note.body,
    'plainText': note.plainText,
    'kind': note.kind.name,
    'codeLanguage': note.codeLanguage,
    'attachments': [
      for (final f in files)
        {
          'id': f.attachment.id,
          'file': 'attachments/${f.name}',
          'fileName': f.attachment.fileName,
          'sha256': f.attachment.sha256,
          'x': f.attachment.gridX,
          'y': f.attachment.gridY,
          'w': f.attachment.gridW,
          'h': f.attachment.gridH,
        },
    ],
  });

  /// Rebuilds a note from a package. Returns null when the zip isn't one.
  ///
  /// The note and its files get new ids, so importing a copy never touches
  /// the note it was exported from; places inside the text follow along.
  static Future<Note?> read(
    File zip, {
    required NoteRepository notes,
    required AttachmentRepository attachments,
    required FileStorage storage,
  }) async {
    final input = InputFileStream(zip.path);
    final created = <Attachment>[];
    try {
      final archive = ZipDecoder().decodeStream(input);
      BackupService.checkArchive(archive);
      final entry = archive.findFile(_manifest);
      if (entry == null || entry.size > 32 * 1024 * 1024) return null;
      final m = jsonDecode(utf8.decode(entry.readBytes()!));
      if (m is! Map || (m['format'] != _format && m['format'] != _earlierFormat) || m['version'] is! num) return null;
      if ((m['version'] as num) > _version) throw const BackupError('newer_version');

      final tmp = await storage.tempDir();
      final layout = <String, ({int x, int y, int w, int h})>{};
      var body = m['body'] is String ? m['body'] as String : '';
      for (final a in m['attachments'] is List ? (m['attachments'] as List).whereType<Map>() : const <Map>[]) {
        final file = a['file'] is String ? archive.findFile(a['file'] as String) : null;
        if (file == null) continue;
        final name = a['fileName'] is String ? a['fileName'] as String : p.basename(file.name);
        final path = p.join(tmp.path, 'import_${DateTime.now().microsecondsSinceEpoch}');
        final out = OutputFileStream(path);
        file.writeContent(out);
        await out.close();
        try {
          if (a['sha256'] is String && a['sha256'] != await FileStorage.sha256Of(File(path))) continue;
          final saved = await attachments.importFile(path, fileName: name, owner: AttachmentOwner.note);
          created.add(saved);
          if (a['id'] case final String old when old.length >= 32) body = body.replaceAll('"$old"', '"${saved.id}"');
          if (a case {'x': final int x, 'y': final int y, 'w': final int w, 'h': final int h}) {
            layout[saved.id] = (x: x.clamp(0, 11), y: y.clamp(0, 100000), w: w.clamp(1, 12), h: h.clamp(1, 60));
          }
        } finally {
          await File(path).delete();
        }
      }
      final note = await notes.create(
        title: m['title'] is String ? m['title'] as String : '',
        body: body,
        plainText: m['plainText'] is String ? m['plainText'] as String : '',
        kind: m['kind'] == NoteKind.code.name ? NoteKind.code : NoteKind.rich,
        codeLanguage: m['codeLanguage'] is String ? m['codeLanguage'] as String : null,
        source: NoteSource.import,
      );
      for (final a in created) {
        await attachments.attach(a.id, AttachmentOwner.note, note.id);
      }
      if (layout.isNotEmpty) await attachments.setLayouts(layout);
      return note;
    } on FormatException {
      return null;
    } catch (_) {
      // Half an import is worse than none: don't leave orphaned files behind.
      for (final a in created) {
        await attachments.delete(a.id);
      }
      rethrow;
    } finally {
      await input.close();
    }
  }
}
