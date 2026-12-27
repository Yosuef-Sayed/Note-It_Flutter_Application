import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../../core/security/vault_crypto.dart';
import '../../core/services/file_storage.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/note_sealer.dart';

/// Encrypts everything private with another key. At every moment each piece
/// is complete under one of the two keys, and a second run skips what has
/// already moved.
Future<void> moveToKey(AppDatabase db, FileStorage files, {required Uint8List from, required Uint8List to}) async {
  /// The text under the new key, or null when nothing has to change.
  String? moved(String sealed) {
    if (!isSealedText(sealed)) return null;
    try {
      return VaultCrypto.sealText(to, VaultCrypto.openText(from, sealed));
    } on VaultDamaged {
      return null; // Under the new key already, or lost before this.
    }
  }

  final base = (await files.attachmentsDir()).path;
  for (final a in await (db.select(db.attachments)..where((a) => a.isEncrypted.equals(true))).get()) {
    final name = moved(a.fileName);
    if (name == null) continue;
    var path = a.relativePath, hash = a.sha256;
    File? old;
    if (path.isNotEmpty) {
      final file = File(FileStorage.resolveInside(base, path));
      if (await file.exists()) {
        final clear = '${file.path}.clear';
        path = path.endsWith('.k') ? path.substring(0, path.length - 2) : '$path.k';
        final dest = FileStorage.resolveInside(base, path);
        try {
          await VaultCrypto.openFile(from, file.path, clear);
          await VaultCrypto.sealFile(to, clear, dest);
        } finally {
          if (await File(clear).exists()) await File(clear).delete();
        }
        hash = await FileStorage.sha256Of(File(dest));
        old = file;
      }
    }
    await (db.update(db.attachments)..where((x) => x.id.equals(a.id))).write(
      AttachmentsCompanion(
        fileName: Value(name),
        relativePath: Value(path),
        sha256: Value(hash),
        remoteKey: const Value(null),
      ),
    );
    await old?.delete();
  }

  await db.transaction(() async {
    for (final r in await db.select(db.noteRevisions).get()) {
      final body = moved(r.body);
      if (body == null) continue;
      await (db.update(
        db.noteRevisions,
      )..where((x) => x.id.equals(r.id))).write(NoteRevisionsCompanion(body: Value(body)));
    }
    for (final n in await (db.select(db.notes)..where((n) => n.cipher.isNotNull())).get()) {
      final cipher = moved(n.cipher!);
      if (cipher == null) continue;
      await (db.update(db.notes)..where((x) => x.id.equals(n.id))).write(NotesCompanion(cipher: Value(cipher)));
    }
  });
}
