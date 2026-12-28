import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/security/vault_crypto.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/data/repositories/change_tracker.dart';
import 'package:nauta/data/repositories/note_repository_impl.dart';
import 'package:nauta/data/repositories/other_repositories_impl.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/domain/services/note_sealer.dart';
import 'package:nauta/features/data_portability/backup_service.dart';
import 'package:nauta/features/notes/note_actions.dart';
import 'package:nauta/features/notes/note_router.dart';
import 'package:nauta/features/privacy/private_space_view.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/shell/home_shell.dart';

import '../support/fake_vault.dart';
import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Encryption', () {
    final key = VaultCrypto.random(32);

    test('text comes back exactly, and never encrypts the same way twice', () {
      const text = 'سر صغير 🔐 and a secret\nwith lines';
      final a = VaultCrypto.sealText(key, text), b = VaultCrypto.sealText(key, text);
      expect(a, isNot(b));
      expect(a, isNot(contains('secret')));
      expect(VaultCrypto.openText(key, a), text);
      expect(VaultCrypto.openText(key, VaultCrypto.sealText(key, '')), '');
    });

    test('another key or a changed byte is noticed', () {
      final a = VaultCrypto.encrypt(key, [1, 2, 3]);
      expect(() => VaultCrypto.decrypt(VaultCrypto.random(32), a), throwsA(isA<VaultDamaged>()));
      for (var i = 0; i < a.length; i++) {
        final bad = Uint8List.fromList(a)..[i] ^= 1;
        expect(() => VaultCrypto.decrypt(key, bad), throwsA(isA<VaultDamaged>()), reason: 'byte $i');
      }
    });

    test('Argon2id matches the published test vector', () async {
      // From the reference implementation (phc-winner-argon2 test.c, v=0x13).
      final k = await VaultCrypto.stretch('password', utf8.encode('somesalt'), memoryKb: 256, rounds: 2);
      expect(
        [for (final b in k) b.toRadixString(16).padLeft(2, '0')].join(),
        '9dfeb910e80bad0311fee20f9c0e2b12c17987b4cac90c2ef54d5b3021c68bfe',
      );
    });

    test('files of any size survive, and damaged ones are refused', () async {
      final d = await Directory.systemTemp.createTemp('vault_files');
      addTearDown(() => d.delete(recursive: true));
      const mb = 1024 * 1024;
      for (final size in [0, 1, mb - 1, mb, mb + 1, 2 * mb + 77]) {
        final src = File('${d.path}/a')..writeAsBytesSync(List.generate(size, (i) => (i * 31 + i ~/ 977) & 255));
        await VaultCrypto.sealFile(key, src.path, '${d.path}/b');
        await VaultCrypto.openFile(key, '${d.path}/b', '${d.path}/c');
        expect(sha256.convert(File('${d.path}/c').readAsBytesSync()), sha256.convert(src.readAsBytesSync()));
        File('${d.path}/c').deleteSync();
        final sealed = File('${d.path}/b').readAsBytesSync();
        for (final bad in [
          if (size > mb) sealed.sublist(0, 12 + mb + 16), // the end cut off
          Uint8List.fromList(sealed)..[sealed.length - 1] ^= 1,
          Uint8List.fromList(sealed)..[0] ^= 1,
        ]) {
          File('${d.path}/b').writeAsBytesSync(bad);
          await expectLater(VaultCrypto.openFile(key, '${d.path}/b', '${d.path}/c'), throwsA(isA<VaultDamaged>()));
          expect(File('${d.path}/c').existsSync(), isFalse, reason: 'no half file is left');
        }
      }
    });

    test('recovery codes forgive how they are typed', () {
      final code = VaultCrypto.newRecoveryCode();
      expect(code, matches(r'^([0-9A-HJKMNP-TV-Z]{5}-){4}[0-9A-HJKMNP-TV-Z]{5}$'));
      expect(VaultCrypto.readRecoveryCode(' ${code.toLowerCase().replaceAll('-', ' ')} '), code);
      expect(VaultCrypto.readRecoveryCode(code.replaceAll('0', 'o').replaceAll('1', 'l')), code);
      expect(VaultCrypto.readRecoveryCode(code.substring(1)), isNull);
    });
  });

  group('Private notes', () {
    late Directory dir;
    late AppDatabase db;
    late FakeKeys keys;
    late VaultService vault;
    var now = DateTime(2026, 12, 27, 12);
    NoteRepository notes() => sl<NoteRepository>();
    AttachmentRepository files() => sl<AttachmentRepository>();
    Future<List<Note>> list([NoteQuery q = const NoteQuery()]) => notes().watchNotes(q).first;

    /// Everything on disk, to look for words that should not be there.
    String disk() =>
        [for (final f in dir.listSync(recursive: true).whereType<File>()) latin1.decode(f.readAsBytesSync())]
            .join('\n');

    setUp(() async {
      Get.testMode = true;
      dir = await Directory.systemTemp.createTemp('vault_test');
      db = AppDatabase(NativeDatabase(File('${dir.path}/notes.sqlite')));
      keys = FakeKeys();
      now = DateTime(2026, 12, 27, 12);
      final storage = FileStorage(root: dir);
      await configureDependencies(
        database: db,
        files: storage,
        vault: VaultService(db, storage, keys: keys, stretch: quick, clock: () => now),
      );
      vault = Get.find();
    });

    tearDown(() async {
      await db.close();
      await sl.reset();
      Get.reset();
      await dir.delete(recursive: true);
    });

    test('locking removes every trace of the text from the database', () async {
      await vault.create(VaultMethod.pin, '482913');
      final n = await notes().create(
        title: 'Zebracode',
        plainText: 'xylophone secret',
        body: '[{"insert":"xylophone secret\\n"}]',
      );
      await notes().snapshot(n.id);
      await notes().save(
        n.copyWith(title: 'Zebracode', plainText: 'xylophone two', body: '[{"insert":"xylophone two\\n"}]'),
      );
      expect(disk(), contains('ylophone'));

      await notes().setLock(n.id, LockLevel.locked);
      final d = disk().toLowerCase();
      expect(d, isNot(contains('xylophone')));
      expect(d, isNot(contains('zebracode')));

      final open = (await notes().getNote(n.id))!;
      expect((open.title, open.plainText, open.isSealed), ('Zebracode', 'xylophone two', false));
      expect((await notes().revisions(n.id)).map((r) => r.plainText), contains('xylophone secret'));

      await vault.close();
      final shut = (await notes().getNote(n.id))!;
      expect((shut.title, shut.body, shut.plainText, shut.isSealed), ('', '', '', true));
      expect(await notes().revisions(n.id), isEmpty);
    });

    test('hidden notes appear nowhere; locked ones show no text', () async {
      await vault.create(VaultMethod.pin, '482913');
      final a = await notes().create(title: 'Passport', plainText: 'number');
      final b = await notes().create(title: 'Diary', plainText: 'dear diary');
      await notes().setLock(a.id, LockLevel.locked);
      await notes().setLock(b.id, LockLevel.hidden);
      final shown = await list();
      expect(shown.map((n) => (n.id, n.title, n.plainText, n.isSealed)), [(a.id, '', '', true)]);
      expect(await notes().watchCount().first, 1);
      expect(await db.searchIds('"passport"'), isEmpty);
      expect(await db.searchIds('"diary"'), isEmpty);
      final private = await list(const NoteQuery(private: true));
      expect(private.map((n) => n.title), unorderedEquals(['Passport', 'Diary']));
      await vault.close();
      expect((await list(const NoteQuery(private: true))).map((n) => n.title), ['', '']);
    });

    test('a closed note can be pinned or coloured without losing its text', () async {
      await vault.create(VaultMethod.pin, '482913');
      final n = await notes().create(title: 'Keep', plainText: 'all of this', body: 'b');
      await notes().setLock(n.id, LockLevel.locked);
      await vault.close();
      await notes().save((await notes().getNote(n.id))!.copyWith(tint: 3));
      await notes().save((await list()).single.copyWith(isPinned: true));
      await vault.unlock('482913');
      final back = (await notes().getNote(n.id))!;
      expect(
        (back.title, back.plainText, back.body, back.tint, back.lock),
        ('Keep', 'all of this', 'b', 3, LockLevel.locked),
      );
      await notes().setLock(n.id, LockLevel.open);
      expect((await list()).single.title, 'Keep');
      expect(await db.searchIds('"keep"'), hasLength(1));
    });

    test('nothing can be locked while the space is closed', () async {
      await vault.create(VaultMethod.pin, '482913');
      final n = await notes().create(title: 'Plain');
      await vault.close();
      await expectLater(notes().setLock(n.id, LockLevel.locked), throwsA(isA<PrivateSpaceClosed>()));
      expect((await notes().getNote(n.id))!.title, 'Plain');
    });

    test('a locked folder locks what is in it and what is added', () async {
      await vault.create(VaultMethod.pin, '482913');
      final folder = await sl<OrganizationRepository>().createFolder('Health', 1);
      final inside = await notes().create(title: 'Before', folderId: folder.id);
      final outside = await notes().create(title: 'Moved');
      await notes().setFolderLock(folder.id, LockLevel.hidden);
      final added = await notes().create(title: 'After', folderId: folder.id);
      await notes().save(outside.copyWith(folderId: folder.id));
      expect(await list(), isEmpty);
      for (final id in [inside.id, outside.id, added.id]) {
        expect((await notes().getNote(id))!.lock, LockLevel.hidden);
      }
      await notes().setLock(added.id, LockLevel.open);
      expect((await notes().getNote(added.id))!.lock, LockLevel.hidden, reason: 'the folder decides');
      await notes().setFolderLock(folder.id, LockLevel.open);
      expect((await list()).map((n) => n.title), unorderedEquals(['Before', 'After', 'Moved']));
    });

    test('attachments are encrypted with their note and come back whole', () async {
      await vault.create(VaultMethod.pin, '482913');
      final n = await notes().create(title: 'Scan');
      final src = File('${dir.path}/source.txt')..writeAsStringSync('visible contents');
      final a = await files().importFile(
        src.path,
        fileName: 'Lab result.txt',
        owner: AttachmentOwner.note,
        ownerId: n.id,
      );
      src.deleteSync();
      await notes().setLock(n.id, LockLevel.locked);
      final late = File('${dir.path}/late.txt')..writeAsStringSync('added afterwards');
      await files().importFile(late.path, fileName: 'late.txt', owner: AttachmentOwner.note, ownerId: n.id);
      late.deleteSync();
      expect(disk(), isNot(contains('visible contents')));
      expect(disk(), isNot(contains('added afterwards')));
      expect(disk(), isNot(contains('Lab result')));
      expect(await files().watchAll().first, isEmpty, reason: 'the files page must not list them');

      final mine = await files().watchFor(AttachmentOwner.note, n.id).first;
      expect(mine.map((x) => x.fileName), ['Lab result.txt', 'late.txt']);
      final path = await files().absolutePath(mine.first);
      expect(File(path).readAsStringSync(), 'visible contents');
      await vault.close();
      expect(File(path).existsSync(), isFalse, reason: 'the readable copy goes when the space closes');
      final shut = (await files().watchFor(AttachmentOwner.note, n.id).first).first;
      expect(shut.fileName, '');
      await expectLater(files().absolutePath(shut), throwsA(isA<PrivateSpaceClosed>()));

      await vault.unlock('482913');
      await notes().setLock(n.id, LockLevel.open);
      final again = (await files().watchFor(AttachmentOwner.note, n.id).first).first;
      expect((again.id, again.fileName, again.isEncrypted), (a.id, 'Lab result.txt', false));
      expect(File(await files().absolutePath(again)).readAsStringSync(), 'visible contents');
    });

    test('only the right secret opens it, and guessing gets slower', () async {
      await vault.create(VaultMethod.pin, '482913');
      await vault.close();
      for (var i = 0; i < VaultService.freeAttempts; i++) {
        expect(await vault.unlock('00000$i'), UnlockResult.wrong);
      }
      expect(vault.mustWait, isTrue);
      expect(await vault.unlock('482913'), UnlockResult.unavailable, reason: 'even the right one has to wait');
      // Restarting the app doesn't help.
      final again = VaultService(
        db,
        FileStorage(root: dir),
        keys: keys,
        stretch: quick,
        clock: () => now,
      )..apply(await db.allKv());
      expect(again.mustWait, isTrue);
      now = now.add(const Duration(seconds: 31));
      expect(await vault.unlock('482913'), UnlockResult.opened);
      expect(vault.retryAt.value, isNull);
    });

    test('a copied database is useless without the phone', () async {
      await vault.create(VaultMethod.pin, '4829');
      final elsewhere = VaultService(
        db,
        FileStorage(root: dir),
        keys: FakeKeys(),
        stretch: quick,
      )..apply(await db.allKv());
      expect(await elsewhere.unlock('4829'), UnlockResult.wrong);
    });

    test('the recovery code opens it anywhere; a new one replaces it', () async {
      final code = await vault.create(VaultMethod.pattern, '0-1-2-5');
      final n = await notes().create(title: 'Safe');
      await notes().setLock(n.id, LockLevel.locked);
      final stored = jsonEncode(await db.allKv());
      expect(stored, isNot(contains(code)));
      expect(stored, isNot(contains('0-1-2-5')));
      final elsewhere = VaultService(
        db,
        FileStorage(root: dir),
        keys: FakeKeys(),
        stretch: quick,
      )..apply(await db.allKv());
      expect(await elsewhere.unlockWithRecovery(code.toLowerCase()), UnlockResult.opened);
      final fresh = await vault.newRecoveryCode();
      await vault.close();
      expect(await vault.unlockWithRecovery(code), UnlockResult.wrong);
      expect(await vault.unlockWithRecovery(fresh), UnlockResult.opened);
      expect((await notes().getNote(n.id))!.title, 'Safe');
    });

    test('changing the lock keeps the notes and retires the old secret', () async {
      await vault.create(VaultMethod.device, '');
      final n = await notes().create(title: 'Same');
      await notes().setLock(n.id, LockLevel.locked);
      await vault.close();
      keys.refuse = PlatformException(code: 'Exception', message: 'User canceled');
      expect(await vault.unlockWithDevice('t'), UnlockResult.cancelled);
      keys.refuse = null;
      expect(await vault.unlockWithDevice('t'), UnlockResult.opened);
      await vault.changeMethod(VaultMethod.password, 'long enough');
      expect(keys.locked, isEmpty);
      await vault.close();
      expect(await vault.unlock('nope'), UnlockResult.wrong);
      expect(await vault.unlock('long enough'), UnlockResult.opened);
      expect((await notes().getNote(n.id))!.title, 'Same');
    });

    test('leaving the app closes it, after editors have saved', () async {
      await vault.create(VaultMethod.pin, '482913');
      final n = await notes().create(title: 'Draft');
      await notes().setLock(n.id, LockLevel.locked);
      vault.beforeLock.add(() async => notes().save((await notes().getNote(n.id))!.copyWith(title: 'Draft, finished')));
      vault.didChangeAppLifecycleState(AppLifecycleState.paused);
      now = now.add(const Duration(seconds: 20));
      vault.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(vault.isOpen, isTrue, reason: 'a quick look elsewhere is fine');
      vault.didChangeAppLifecycleState(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 2));
      vault.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(vault.isOpen, isFalse);
      await vault.unlock('482913');
      expect((await notes().getNote(n.id))!.title, 'Draft, finished');
    });

    test('a fingerprint opens it too, and the PIN still does', () async {
      await vault.create(VaultMethod.pin, '482913');
      await vault.setQuick(true);
      await vault.close();
      keys.refuse = PlatformException(code: 'Exception', message: 'Biometric hardware unavailable');
      expect(await vault.unlockWithDevice('t'), UnlockResult.unavailable);
      expect(await vault.unlock('482913'), UnlockResult.opened, reason: 'the way in when a finger is not enough');
      await vault.close();
      keys.refuse = null;
      expect(await vault.unlockWithDevice('t'), UnlockResult.opened);

      // It outlives a new PIN and a restart, and leaves nothing when removed.
      await vault.changeMethod(VaultMethod.password, 'long enough');
      final again = VaultService(
        db,
        FileStorage(root: dir),
        keys: keys,
        stretch: quick,
      )..apply(await db.allKv());
      expect(again.quick.value, isTrue);
      expect(await again.unlockWithDevice('t'), UnlockResult.opened);
      await vault.setQuick(false);
      expect(keys.locked, isEmpty);
      await vault.close();
      expect(await vault.unlockWithDevice('t'), UnlockResult.unavailable);
      expect(await vault.unlock('long enough'), UnlockResult.opened);
    });

    test('leaving the private screens closes it, and so does doing nothing', () {
      fakeAsync((time) {
        vault.create(VaultMethod.pin, '482913');
        time.flushMicrotasks();
        time.elapse(const Duration(milliseconds: 10));
        expect(vault.isOpen, isTrue);

        // On screen and in use: it stays open.
        vault.entered();
        for (var i = 0; i < 6; i++) {
          time.elapse(const Duration(seconds: 40));
          vault.used();
        }
        expect(vault.isOpen, isTrue);
        // Untouched for the chosen minute.
        time.elapse(const Duration(seconds: 70));
        expect(vault.isOpen, isFalse);
        vault.left();

        // "At once" closes it with the last private screen.
        vault.setAutoLock(0);
        vault.unlock('482913');
        time.elapse(const Duration(milliseconds: 10));
        expect(vault.isOpen, isTrue);
        vault
          ..entered() // the list
          ..entered() // a note
          ..left();
        time.elapse(const Duration(seconds: 1));
        expect(vault.isOpen, isTrue);
        vault.left();
        time.elapse(const Duration(seconds: 1));
        expect(vault.isOpen, isFalse);
      });
    });

    group('in a backup', () {
      late BackupService here;
      setUp(() => here = BackupService(db, FileStorage(root: dir), sl<ChangeTracker>(), vault: vault));

      Future<(AppDatabase, VaultService, BackupService, NoteRepository, AttachmentRepository)> otherPhone() async {
        final d = await Directory.systemTemp.createTemp('vault_other');
        final db2 = AppDatabase(NativeDatabase.memory());
        addTearDown(() async {
          await db2.close();
          await d.delete(recursive: true);
        });
        final store = FileStorage(root: d), tracker = ChangeTracker(db2);
        final v2 = VaultService(db2, store, keys: FakeKeys(), stretch: quick);
        final files2 = AttachmentRepositoryImpl(db2, ChangeTracker(db2), store, sealer: () => v2);
        return (
          db2,
          v2,
          BackupService(db2, store, tracker, vault: v2),
          NoteRepositoryImpl(db2, tracker, sealer: () => v2, attachments: () => files2),
          files2,
        );
      }

      Future<(String, String, File)> backup() async {
        final code = await vault.create(VaultMethod.pin, '482913');
        final n = await notes().create(title: 'Zebracode', plainText: 'xylophone');
        final src = File('${dir.path}/s.txt')..writeAsStringSync('visible contents');
        final long = '${'اسم ملف طويل ' * 9}.txt';
        await files().importFile(src.path, fileName: long, owner: AttachmentOwner.note, ownerId: n.id);
        await notes().snapshot(n.id);
        await notes().setLock(n.id, LockLevel.hidden);
        await notes().create(title: 'Ordinary');
        return (code, n.id, await here.createBackup());
      }

      Future<void> check(String id, NoteRepository n2, AttachmentRepository f2) async {
        final n = (await n2.getNote(id))!;
        expect((n.title, n.plainText, n.lock), ('Zebracode', 'xylophone', LockLevel.hidden));
        expect((await n2.revisions(id)).single.plainText, 'xylophone');
        final f = (await f2.watchFor(AttachmentOwner.note, id).first).single;
        expect(f.fileName, endsWith('طويل .txt'));
        expect(File(await f2.absolutePath(f)).readAsStringSync(), 'visible contents');
      }

      test('private notes stay encrypted, and open elsewhere with the recovery code', () async {
        final (code, id, file) = await backup();
        final zip = ZipDecoder().decodeBytes(file.readAsBytesSync());
        final all = [for (final f in zip) latin1.decode(f.readBytes()!)].join();
        for (final word in ['Zebracode', 'xylophone', 'visible contents', code]) {
          expect(all, isNot(contains(word)));
        }
        final (_, v2, b2, n2, f2) = await otherPhone();
        expect((await b2.restore(file.path)).lockedOut, 0);
        expect(v2.needsRecovery, isTrue);
        expect((await n2.getNote(id))!.isSealed, isTrue);
        expect(await v2.unlock('482913'), UnlockResult.unavailable);
        expect(await v2.unlockWithRecovery(code), UnlockResult.opened);
        await check(id, n2, f2);
        await v2.changeMethod(VaultMethod.pin, '7391');
        await v2.close();
        expect(await v2.unlock('7391'), UnlockResult.opened);
      });

      test('they join a private space that already exists, given the code', () async {
        final (code, id, file) = await backup();
        final (_, v2, b2, n2, f2) = await otherPhone();
        await v2.create(VaultMethod.pin, '7391');
        final r = await b2.restore(file.path, foreignKey: (v) async => VaultService.keyOf(v, code));
        expect(r.lockedOut, 0);
        await check(id, n2, f2);
      });

      test('without the code they are left out, and said to be', () async {
        final (_, id, file) = await backup();
        final (_, v2, b2, n2, _) = await otherPhone();
        await v2.create(VaultMethod.pin, '7391');
        final r = await b2.restore(file.path, foreignKey: (_) async => null);
        expect((r.notes, r.lockedOut), (1, 1));
        expect(await n2.getNote(id), isNull);
      });

      test('exported text files leave locked notes out', () async {
        await backup();
        final zip = ZipDecoder().decodeBytes((await here.exportNotes()).readAsBytesSync());
        expect(zip.map((f) => f.name), ['Ordinary.md']);
      });
    });
  });

  group('Screens', () {
    Future<void> type(WidgetTester tester, String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.text(d));
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    appTest('lock a note from its menu, set up, leave, and get back in', (tester) async {
      await tester.runAsync(() => sl<NoteRepository>().create(title: 'Bank details', plainText: 'account 12'));
      await Harness.pump(tester, const HomeShell());
      Get.find<ShellController>().go(1);
      await Harness.settle(tester);
      final note = (await tester.runAsync(() => sl<NoteRepository>().watchNotes(const NoteQuery()).first))!.single;
      unawaited(NoteActions.setLock(note, LockLevel.locked));
      await Harness.settle(tester);
      await tester.tap(find.text('PIN'));
      await Harness.settle(tester);
      await type(tester, '1234');
      await tester.tap(find.byIcon(Icons.check_rounded));
      await Harness.settle(tester);
      expect(find.textContaining('first anyone would try'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await type(tester, '4829');
        await tester.tap(find.byIcon(Icons.check_rounded));
        await Harness.settle(tester);
      }
      // The recovery code must be confirmed before moving on.
      final groups = tester.widgetList<Text>(find.descendant(of: find.byType(Wrap), matching: find.byType(Text)));
      final last = groups.map((t) => t.data!).where((s) => s.length == 5).last;
      await tester.enterText(find.byType(TextField), 'ZZZZ0');
      await tester.tap(find.text('Done'));
      await Harness.settle(tester);
      expect(find.textContaining("isn't the last group"), findsOneWidget);
      await tester.enterText(find.byType(TextField), last.toLowerCase());
      await tester.tap(find.text('Done'));
      await Harness.settle(tester);
      // It won't be among the tools, so its owner is told the way.
      expect(find.textContaining('Press and hold Notes'), findsWidgets);
      await tester.tap(find.text('Done'));
      await Harness.settle(tester, 20);
      expect(find.text('Bank details'), findsNothing);
      expect(find.text('Locked note'), findsOneWidget);

      await tester.runAsync(VaultService.to.close);
      await Harness.settle(tester);
      await tester.tap(find.text('Locked note'));
      await Harness.settle(tester);
      await type(tester, '1111');
      await Harness.settle(tester);
      expect(find.text("That PIN isn't right."), findsOneWidget);
      await type(tester, '4829');
      await Harness.settle(tester, 24);
      expect(find.text('Bank details'), findsOneWidget, reason: 'the note opened');
      // Closing the space takes the note off the screen at once.
      await tester.runAsync(VaultService.to.close);
      await Harness.settle(tester, 20);
      expect(find.text('Bank details'), findsNothing);
      expect(find.byType(NoteRouter), findsNothing);
    });

    for (final (lang, m) in [('en', VaultMethod.pattern), ('ar', VaultMethod.password), ('ar', VaultMethod.pin)]) {
      appTest('unlocking fits a small phone with large text ($lang, ${m.name})', (tester) async {
        final secret = switch (m) {
          VaultMethod.pattern => '0-1-2-5',
          VaultMethod.pin => '4829',
          _ => 'long enough',
        };
        await tester.runAsync(() async {
          await VaultService.to.create(m, secret);
          await VaultService.to.close();
        });
        await Harness.pump(
          tester,
          const PrivateSpaceView(),
          locale: Locale(lang),
          size: const Size(360, 640),
          textScale: 1.3,
        );
        if (m == VaultMethod.pattern) {
          final box = tester.getRect(
            find.byWidgetPredicate((w) => w is CustomPaint && w.size == const Size.square(264)),
          );
          final g = await tester.startGesture(box.topLeft + const Offset(44, 44));
          for (final o in const [Offset(132, 44), Offset(220, 44), Offset(220, 132)]) {
            await g.moveTo(box.topLeft + o);
            await tester.pump(const Duration(milliseconds: 30));
          }
          await g.up();
        } else if (m == VaultMethod.password) {
          await tester.enterText(find.byType(TextField), secret);
          await tester.testTextInput.receiveAction(TextInputAction.done);
        } else {
          await type(tester, secret);
        }
        await Harness.settle(tester, 20);
        expect(VaultService.to.isOpen, isTrue);
      });
    }
  });
}
