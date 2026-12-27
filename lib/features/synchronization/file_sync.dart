import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:get/get.dart' hide Value;
import 'package:path/path.dart' as p;

import '../../core/services/file_storage.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import 'cloud_api.dart';

/// Why files are waiting.
enum FileSyncHold { none, wifi, full, tooBig, failed }

/// Sends attached files to the account and fetches those of other devices.
/// The server decides whether the plan allows it; see begin_upload().
///
/// A file is identified by its SHA-256. What arrives is checked against it
/// before it takes its place, and private files travel encrypted.
class FileSync extends GetxService {
  FileSync(this._db, this._tracker, this._files, this._api);
  final AppDatabase _db;
  final ChangeTracker _tracker;
  final FileStorage _files;
  final CloudApi _api;

  /// How far the current round is.
  final done = 0.obs, total = 0.obs;
  final hold = FileSyncHold.none.obs;

  /// Attachments being fetched right now.
  final fetching = <String>{}.obs;
  final _fetches = <String, Future<bool>>{};
  bool _busy = false;

  static const _missing = "deleted_at IS NULL AND relative_path = '' AND remote_key IS NOT NULL";
  static const _unsent = "deleted_at IS NULL AND relative_path <> '' AND remote_key IS NULL";

  Future<List<AttachmentRow>> _where(String condition) => _db
      .customSelect('SELECT * FROM attachments WHERE $condition ORDER BY size_bytes', readsFrom: {_db.attachments})
      .map((r) => _db.attachments.map(r.data))
      .get();

  /// One round: first what only exists here, then what only exists there.
  Future<void> run({required bool mayUpload, required int maxFileBytes, bool mayUseNetwork = true}) async {
    if (_busy) return;
    _busy = true;
    try {
      final up = mayUpload ? await _where(_unsent) : const <AttachmentRow>[], down = await _where(_missing);
      hold.value = FileSyncHold.none;
      if (up.isEmpty && down.isEmpty) return;
      if (!mayUseNetwork) {
        hold.value = FileSyncHold.wifi;
        return;
      }
      done.value = 0;
      total.value = up.length + down.length;
      for (final a in up) {
        if (await _length(a) > maxFileBytes) {
          hold.value = FileSyncHold.tooBig;
        } else {
          final h = await _send(a);
          if (h != FileSyncHold.none) hold.value = h;
          if (h == FileSyncHold.full) break;
        }
        done.value++;
      }
      for (final a in down) {
        if (!await fetch(a.id)) hold.value = FileSyncHold.failed;
        done.value++;
      }
    } finally {
      _busy = false;
      total.value = 0;
    }
  }

  Future<File> _file(String relative) async =>
      File(FileStorage.resolveInside((await _files.attachmentsDir()).path, relative));

  Future<int> _length(AttachmentRow a) async {
    final f = await _file(a.relativePath);
    return await f.exists() ? await f.length() : 0;
  }

  Future<FileSyncHold> _send(AttachmentRow a) async {
    final file = await _file(a.relativePath);
    if (!await file.exists()) return FileSyncHold.none;
    try {
      final start = await _api.beginUpload(a.id, a.sha256, await file.length());
      switch (start['error']) {
        case null:
          break;
        case 'full' || 'plan':
          return FileSyncHold.full;
        case 'too_big':
          return FileSyncHold.tooBig;
        default:
          return FileSyncHold.none; // Its row hasn't been sent yet.
      }
      final key = start['key'] as String;
      if (start['stored'] != true) {
        await _api.upload(key, file, a.isEncrypted ? 'application/octet-stream' : a.mimeType);
      }
      final end = await _api.finishUpload(key);
      if (end['ok'] != true) {
        // Not what was announced: take it back.
        if (end['error'] == 'size') await _api.remove([key]);
        return FileSyncHold.failed;
      }
      // Only if the file is still the one that was sent.
      await (_db.update(_db.attachments)..where((x) => x.id.equals(a.id) & x.sha256.equals(a.sha256))).write(
        AttachmentsCompanion(remoteKey: Value(key)),
      );
      // The server numbered its row anew. That number is this device's too,
      // unless the row had been changed elsewhere in between.
      if ((end['from'], end['rev']) case (final num from, final num rev)) {
        await _db.customStatement('UPDATE attachments SET rev = ? WHERE id = ? AND rev = ?', [
          rev.toInt(),
          a.id,
          from.toInt(),
        ]);
      }
      if (end['replaces'] case final String old) await _quietly(() => _api.remove([old]));
      return FileSyncHold.none;
    } catch (_) {
      return FileSyncHold.failed;
    }
  }

  /// Brings one file here, now. False when that didn't work.
  Future<bool> fetch(String id) => _fetches[id] ??= _fetch(id).whenComplete(() {
    // Not as an arrow: returning the removed future would wait for itself.
    _fetches.remove(id);
  });

  Future<bool> _fetch(String id) async {
    fetching.add(id);
    File? part;
    try {
      final a = await (_db.select(_db.attachments)..where((x) => x.id.equals(id))).getSingleOrNull();
      if (a == null || a.remoteKey == null) return false;
      if (a.relativePath.isNotEmpty) return true;
      final relative = p.join(a.id, a.isEncrypted ? 'sealed' : FileStorage.sanitizeFileName(a.fileName));
      final dest = await _file(relative);
      await dest.parent.create(recursive: true);
      part = File('${dest.path}.part');
      await _api.download(a.remoteKey!, part);
      if (await FileStorage.sha256Of(part) != a.sha256) return false;
      await part.rename(dest.path);
      await (_db.update(_db.attachments)..where((x) => x.id.equals(id) & x.sha256.equals(a.sha256))).write(
        AttachmentsCompanion(relativePath: Value(relative)),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      fetching.remove(id);
      if (part != null && await part.exists()) await part.delete();
    }
  }

  /// Clears away what a round of syncing left over: files [here] that were
  /// replaced, and copies in the cloud that were given up.
  Future<void> clean({List<String> here = const []}) async {
    final cloud = await _tracker.discarded();
    for (final relative in here) {
      await _quietly(() async {
        final f = await _file(relative);
        if (await f.exists()) await f.delete();
      });
    }
    if (cloud.isEmpty) return;
    await _quietly(() async {
      await _api.remove([...cloud]);
      final since = (await _tracker.discarded()).difference(cloud);
      await _db.setKv(ChangeTracker.discardedKey, jsonEncode([...since]));
    });
  }

  static Future<void> _quietly(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {
      // The server sweeps files nothing refers to; here they only take space.
    }
  }

  /// How many files are only in the cloud.
  Stream<int> watchMissing() => _db
      .customSelect('SELECT COUNT(*) AS n FROM attachments WHERE $_missing', readsFrom: {_db.attachments})
      .map((r) => r.read<int>('n'))
      .watchSingle();

  static const entity = SyncEntity.attachments;
}
