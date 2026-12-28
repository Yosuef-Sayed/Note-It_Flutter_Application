import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Owns the app-private directory layout. Every path handed out is
/// guaranteed to stay inside the app sandbox.
class FileStorage {
  FileStorage({Directory? root}) : _rootOverride = root;
  final Directory? _rootOverride;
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
    // On Android the share sheet hands out copies, which it only removes when
    // something else is shared.
    if (_rootOverride != null || !Platform.isAndroid) return;
    final shared = Directory(p.join((await getTemporaryDirectory()).path, 'share_plus'));
    if (await shared.exists() && (await shared.stat()).modified.isBefore(before)) await shared.delete(recursive: true);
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
