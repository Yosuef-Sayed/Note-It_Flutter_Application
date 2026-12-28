import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

import '../../core/utils/errand.dart';
import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/widgets/common.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../data_portability/backup_service.dart';
import '../../domain/repositories/repositories.dart';
import 'code/code_languages.dart';
import 'export/note_package.dart';

/// Imports text, Markdown and source-code files as notes (code files become
/// code notes with the matching language; content is kept exactly).
abstract final class NoteImport {
  static List<String> get extensions => {
    'zip', // a note exported with its attachments
    'txt',
    'md',
    'markdown',
    for (final l in codeLanguages) l.extension,
    'h',
    'hpp',
    'cc',
    'jsx',
    'tsx',
    'htm',
    'yml',
  }.toList();

  static Future<int> pickAndImport() async {
    // Android can't filter by uncommon extensions (.dart, .kt…) - pick any
    // file and check the extension here instead.
    final picked = await Errand.run(() => FilePicker.pickFiles(dialogTitle: 'import_note_files'.tr));
    try {
      return await _import(picked);
    } finally {
      for (final f in picked) {
        if (f.path case final path?) await sl<FileStorage>().dropPickedCopy(path);
      }
    }
  }

  static Future<int> _import(List<PlatformFile> picked) async {
    if (picked.isEmpty) return 0;
    final ok = extensions.toSet();
    final files = picked.where((f) => ok.contains(p.extension(f.name).replaceFirst('.', '').toLowerCase())).toList();
    if (files.length < picked.length)
      Toast.show('import_skipped_types'.trWith({'count': picked.length - files.length}));
    if (files.isEmpty) return 0;
    final tmp = await sl<FileStorage>().tempDir();
    final local = <File>[];
    final names = <String>[];
    for (final f in files) {
      var path = f.path;
      if (path == null || !await File(path).exists()) {
        // Content URIs: stream into a private temp file first.
        path = p.join(tmp.path, '${DateTime.now().microsecondsSinceEpoch}_${FileStorage.sanitizeFileName(f.name)}');
        await f.xFile.saveTo(path);
      }
      local.add(File(path));
      names.add(f.name);
    }
    var n = 0;
    final texts = <int>[];
    for (var i = 0; i < local.length; i++) {
      if (p.extension(names[i]).toLowerCase() != '.zip') {
        texts.add(i);
        continue;
      }
      final note = await NotePackage.read(
        local[i],
        notes: sl<NoteRepository>(),
        attachments: sl<AttachmentRepository>(),
        storage: sl<FileStorage>(),
      );
      if (note != null) n++;
    }
    if (texts.isNotEmpty) {
      n += await BackupService(
        sl<AppDatabase>(),
        sl<FileStorage>(),
        sl<ChangeTracker>(),
      ).importTextFiles([for (final i in texts) local[i]], names: [for (final i in texts) names[i]]);
    }
    if (n == 0) {
      Toast.error('import_nothing'.tr);
      return 0;
    }
    Toast.success('import_done'.trWith({'count': n}));
    return n;
  }
}
