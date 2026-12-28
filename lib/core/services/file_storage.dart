import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Owns the app-private directory layout. Every path handed out is
/// guaranteed to stay inside the app sandbox.
class FileStorage {
  FileStorage({Directory? root, List<Directory> handover = const []}) : _rootOverride = root, _handover = handover;
  final Directory? _rootOverride;
  final List<Directory> _handover;
  Directory? _root;

  Future<Directory> root() async {
    if (_root != null) return _root!;
    _root = _rootOverride ?? await getApplicationSupportDirectory();
    return _root!;
  }

  Future<Directory> dir(String name) async {
    final d = Directory(p.join((await root()).path, name));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<Directory> attachmentsDir() => dir('attachments');
  Future<Directory> recordingsDir() => dir('recordings');
  Future<Directory> modelsDir() => dir('models');
  Future<Directory> exportsDir() => dir('exports');
  Future<Directory> tempDir() => dir('tmp');

  /// Copies the app made by itself before replacing something; see
  /// SyncService.useAccountOnly.
  Future<Directory> copiesDir() => dir('copies');

  /// Backups and exports are only needed until they have been shared.
  Future<void> clearOldExports({Duration olderThan = const Duration(days: 1)}) async {
    final before = DateTime.now().subtract(olderThan);
    await for (final f in (await exportsDir()).list()) {
      if ((await f.stat()).modified.isBefore(before)) await f.delete(recursive: true);
    }
    for (final d in await _handoverDirs()) {
      if (!await d.exists()) continue;
      await for (final f in d.list()) {
        if (!_leftover.hasMatch(p.basename(f.path)) || !(await f.stat()).modified.isBefore(before)) continue;
        await f.delete(recursive: true);
      }
    }
  }

  /// What the pickers for files and photos and the share sheet call the copies
  /// they make, which none of them removes by itself.
  static final _leftover = RegExp(
    r'^(file_picker|flutter_file_picker|share_plus|scaled_.+|image_picker_.+|[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}(\.\w+)?)$',
    caseSensitive: false,
  );

  /// The system's temporary folders of this app.
  Future<List<Directory>> _handoverDirs() async =>
      _rootOverride != null ? _handover : [await getTemporaryDirectory(), Directory.systemTemp];

  /// Whether [path] is a copy a picker made for this app, and not a file of
  /// the person's own.
  Future<bool> isPickedCopy(String path) async => await _handoverOf(path) != null;

  Future<String?> _handoverOf(String path) async {
    try {
      final real = await File(path).resolveSymbolicLinks();
      for (final d in [await tempDir(), ...await _handoverDirs()]) {
        if (!await d.exists()) continue;
        final within = await d.resolveSymbolicLinks();
        if (p.isWithin(within, real)) return within;
      }
    } on FileSystemException {
      // Gone, or not readable: nothing to take care of.
    }
    return null;
  }

  /// Runs [use] with a picked file and deletes the copy the picker made. A
  /// locked note keeps its files encrypted, so a readable one can't stay.
  Future<T> usePicked<T>(String path, Future<T> Function(String path) use) async {
    try {
      return await use(path);
    } finally {
      await dropPickedCopy(path);
    }
  }

  /// Leaves [path] alone when it is the person's own file.
  Future<void> dropPickedCopy(String path) async {
    final within = await _handoverOf(path);
    if (within == null) return;
    try {
      final f = File(await File(path).resolveSymbolicLinks());
      await f.delete();
      final parent = f.parent;
      if (p.isWithin(within, parent.path) && await parent.list().isEmpty) await parent.delete();
    } on FileSystemException {
      // Cleared with the other leftovers at a later start.
    }
  }

  /// Resolves [relative] under [base] and refuses anything that escapes it
  /// (`..`, absolute paths, symlink-style tricks in names).
  static String resolveInside(String base, String relative) {
    if (relative.isEmpty || p.isAbsolute(relative)) {
      throw const FileSystemException('Unsafe path');
    }
    final full = p.normalize(p.join(base, relative));
    if (!p.isWithin(p.normalize(base), full)) {
      throw FileSystemException('Path escapes sandbox', relative);
    }
    return full;
  }

  /// Makes a user/remote-supplied file name safe to store while keeping it
  /// recognizable. The original name is preserved separately in the DB.
  static String sanitizeFileName(String name) {
    var base = p.basename(name.replaceAll('\\', '/'));
    base = base.replaceAll(RegExp(r'[\x00-\x1F\x7F<>:"/\\|?*]'), '_').trim();
    while (base.startsWith('.')) {
      base = base.substring(1);
    }
    if (base.isEmpty) base = 'file';
    if (base.length > 120) {
      final ext = p.extension(base);
      final keep = ext.length < 16 ? ext : '';
      base = base.substring(0, 120 - keep.length) + keep;
    }
    return base;
  }

  static Future<String> sha256Of(File f) async {
    final digest = await sha256.bind(f.openRead()).first;
    return digest.toString();
  }

  Future<int> directorySize(Directory d) async {
    if (!await d.exists()) return 0;
    var total = 0;
    await for (final e in d.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }
}
