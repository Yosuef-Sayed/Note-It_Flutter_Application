import 'dart:io';

import 'package:drift/native.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/data/repositories/change_tracker.dart';
import 'package:nauta/data/repositories/counter_repository.dart';
import 'package:nauta/data/repositories/flashcard_repository.dart';
import 'package:nauta/data/repositories/note_repository_impl.dart';
import 'package:nauta/data/repositories/other_repositories_impl.dart';
import 'package:nauta/data/repositories/task_repository_impl.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/plans/plan.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/synchronization/file_sync.dart';
import 'package:nauta/features/synchronization/sync_engine.dart';

import '../support/fake_vault.dart';
import 'local_cloud.dart';

/// A phone with its own database and files, signed in to the local cloud.
class Device {
  Device._(this.name, this.db, this.files, this.vault, this.api);
  final String name;
  final AppDatabase db;
  final FileStorage files;
  final VaultService vault;
  final LocalApi api;

  late final tracker = ChangeTracker(db);
  late final fileSync = FileSync(db, tracker, files, api);
  late final attachments = AttachmentRepositoryImpl(db, tracker, files, sealer: () => vault, fetch: fileSync.fetch);
  late final notes = NoteRepositoryImpl(db, tracker, sealer: () => vault, attachments: () => attachments);
  late final tasks = TaskRepositoryImpl(db, tracker, attachments: () => attachments);
  late final folders = OrganizationRepositoryImpl(db, tracker);
  late final cards = FlashcardRepository(db, tracker, attachments: () => attachments);
  late final counters = CounterRepository(db, tracker);
  late final engine = SyncEngine(db, tracker, api, vault: vault, conflictSuffix: () => '(copy)');

  static Future<Device> make(String name, LocalCloud cloud, String user) async {
    final db = AppDatabase(NativeDatabase.memory());
    final files = FileStorage(root: await Directory.systemTemp.createTemp('noteit_$name'));
    final vault = VaultService(db, files, keys: FakeKeys(), stretch: quick)..apply(const {});
    final d = Device._(name, db, files, vault, LocalApi(cloud, user));
    await d.tracker.setEnabled(true);
    return d;
  }

  Future<void> dispose() async {
    await db.close();
    await (await files.root()).delete(recursive: true);
  }

  Future<SyncReport> sync() async {
    final r = await engine.run();
    await fileSync.clean(here: r.staleFiles);
    return r;
  }

  /// With files, the way the app does it: rows, files, and the rows again.
  Future<void> syncAll({bool upload = true}) async {
    engine.withFiles = upload;
    await sync();
    await attachments.matchLocks();
    await fileSync.run(mayUpload: upload, maxFileBytes: Plan.maxFileBytes);
  }

  Future<List<Note>> allNotes() => notes.watchNotes(const NoteQuery()).first;
  Future<int> waiting() async => (await db.select(db.syncOutbox).get()).length;

  /// Every synced row, without what only means something on this device.
  Future<Map<String, Map<String, Map<String, Object?>>>> contents() async => {
    for (final t in SyncEntity.all)
      t: {
        for (final r in await db.customSelect('SELECT * FROM $t').get())
          r.data['id'] as String: {
            for (final e in r.data.entries)
              if (e.key != 'relative_path') e.key: e.value,
          },
      },
  };
}
