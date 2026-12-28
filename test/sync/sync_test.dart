@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/synchronization/sync_engine.dart';

import 'device.dart';
import 'local_cloud.dart';

/// Two phones and the real database rules. Every expectation is about what
/// people would see on their other device.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalCloud cloud;
  late String user;
  late Device a, b;
  final others = <Device>[];

  if (!LocalCloud.available) {
    test('needs the Postgres programs', () {}, skip: 'psql, initdb and pg_ctl are not installed');
    return;
  }
  setUpAll(() async => cloud = await LocalCloud.start());
  tearDownAll(() => cloud.stop());
  setUp(() async {
    SyncEngine.openNotes.clear();
    user = await cloud.newUser();
    a = await Device.make('a', cloud, user);
    b = await Device.make('b', cloud, user);
  });
  tearDown(() async {
    for (final d in [a, b, ...others]) {
      await d.dispose();
    }
    others.clear();
  });

  Future<Device> third(String owner) async {
    final d = await Device.make('c', cloud, owner);
    others.add(d);
    return d;
  }

  Future<List<String>> texts(Device d) async =>
      [for (final n in await d.allNotes()) '${n.title}|${n.plainText}']..sort();

  /// Both have the same, nothing is waiting, and the cloud agrees.
  Future<void> settled(List<Device> all) async {
    for (var i = 0; i < 3; i++) {
      for (final d in all) {
        await d.sync();
      }
    }
    final first = await all.first.contents();
    for (final d in all) {
      expect(await d.waiting(), 0, reason: '${d.name} has nothing left to send');
      expect(await d.contents(), first, reason: '${d.name} has the same as ${all.first.name}');
    }
    for (final MapEntry(key: table, value: rows) in first.entries) {
      final n = await cloud.sql('select count(*) from public.$table where deleted_at is null', as: a.api.userId);
      expect('${rows.length}', n, reason: '$table in the cloud');
    }
  }

  group('notes', () {
    test('written on one phone, changed on the other, deleted on the first', () async {
      final n = await a.notes.create(title: 'قائمة', body: '[{"insert":"خبز و milk\\n"}]', plainText: 'خبز و milk');
      expect((await a.sync()).changed, isFalse);
      await b.sync();
      expect(await texts(b), ['قائمة|خبز و milk']);
      final there = (await b.notes.getNote(n.id))!;
      expect(there.body, n.body);

      await b.notes.save(there.copyWith(title: 'قائمة ٢'));
      await b.sync();
      expect((await a.sync()).changed, isTrue);
      expect((await a.notes.getNote(n.id))!.title, 'قائمة ٢');

      await a.notes.deleteForever(n.id);
      await a.sync();
      await b.sync();
      expect(await b.allNotes(), isEmpty);
      await settled([a, b]);
      final left = await cloud.sql("select title || body || plain_text from public.notes where id = '${n.id}'");
      expect(left, '', reason: 'a deleted note keeps no words in the cloud');
    });

    test('found by search on the other phone', () async {
      await a.notes.create(title: 'Holiday', plainText: 'رحلة إلى أسوان');
      await a.sync();
      await b.sync();
      expect(await b.db.searchIds('اسوان'), hasLength(1));
    });

    test('changed on both: both versions are kept, on both phones', () async {
      final n = await a.notes.create(title: 'Plan', plainText: 'start');
      await settled([a, b]);
      await a.notes.save((await a.notes.getNote(n.id))!.copyWith(plainText: 'from a', body: ''));
      await b.notes.save((await b.notes.getNote(n.id))!.copyWith(plainText: 'from b', body: ''));
      await settled([a, b]);
      expect(await texts(a), ['Plan (copy)|from b', 'Plan|from a']);
    });

    test('a different colour on each is no reason for a copy', () async {
      final n = await a.notes.create(title: 'Plan', plainText: 'start');
      await settled([a, b]);
      await a.notes.setPinned(n.id, true);
      await b.notes.setFavorite(n.id, true);
      await settled([a, b]);
      expect(await a.allNotes(), hasLength(1));
    });

    test('edited here while deleted there: the edit wins', () async {
      final n = await a.notes.create(title: 'Keep', plainText: 'one');
      await settled([a, b]);
      await a.notes.deleteForever(n.id);
      await b.notes.save((await b.notes.getNote(n.id))!.copyWith(plainText: 'two', body: ''));
      await a.sync();
      await settled([b, a]);
      expect(await texts(a), ['Keep|two']);
    });

    test('and also when the edit arrives first', () async {
      final n = await a.notes.create(title: 'Keep', plainText: 'one');
      await settled([a, b]);
      await a.notes.deleteForever(n.id);
      await b.notes.save((await b.notes.getNote(n.id))!.copyWith(plainText: 'two', body: ''));
      await b.sync();
      await settled([a, b]);
      expect(await texts(a), ['Keep|two']);
    });

    test('typing while the note is being sent loses nothing', () async {
      final n = await a.notes.create(title: 'Draft', plainText: 'first');
      a.api.during = null;
      // The next answer from the server is held up by another edit.
      await a.sync();
      await a.notes.save((await a.notes.getNote(n.id))!.copyWith(plainText: 'second', body: ''));
      a.api.during = null;
      final before = a.api.calls;
      a.api.during = () async {
        // vault() is asked first; wait for the push itself.
        a.api.during = () async => a.notes.save((await a.notes.getNote(n.id))!.copyWith(plainText: 'third', body: ''));
      };
      await a.sync();
      expect(a.api.calls, greaterThan(before));
      await settled([a, b]);
      expect(await texts(b), ['Draft|third']);
    });

    test('offline: everything stays queued and goes later', () async {
      a.api.offline = true;
      await a.notes.create(title: 'On the plane', plainText: '…');
      await expectLater(a.sync(), throwsA(isA<SocketException>()));
      expect(await a.waiting(), 1);
      a.api.offline = false;
      await settled([a, b]);
      expect(await texts(b), ['On the plane|…']);
    });

    test('a note that is open is not replaced while someone types in it', () async {
      final n = await a.notes.create(title: 'Open', plainText: 'one');
      await settled([a, b]);
      SyncEngine.openNotes.add(n.id);
      await a.notes.save((await a.notes.getNote(n.id))!.copyWith(plainText: 'from a', body: ''));
      await a.sync();
      await b.sync();
      expect(await texts(b), ['Open|one'], reason: 'still what the editor shows');
      // Without a change of one's own the other version comes in on closing.
      SyncEngine.openNotes.clear();
      await b.sync();
      expect(await texts(b), ['Open|from a']);
    });

    test('an open note that was changed on both keeps what is on screen', () async {
      final n = await a.notes.create(title: 'Open', plainText: 'one');
      await settled([a, b]);
      await a.notes.save((await a.notes.getNote(n.id))!.copyWith(plainText: 'from a', body: ''));
      await a.sync();
      SyncEngine.openNotes.add(n.id);
      await b.notes.save((await b.notes.getNote(n.id))!.copyWith(plainText: 'from b', body: ''));
      await b.sync();
      expect((await b.notes.getNote(n.id))!.plainText, 'from b');
      SyncEngine.openNotes.clear();
      await settled([a, b]);
      expect(await texts(a), ['Open (copy)|from a', 'Open|from b']);
    });
  });

  test('tasks, folders, tags, cards, answers and counters arrive as they were', () async {
    final folder = await a.folders.createFolder('Work', 0xFF112233);
    final tag = await a.folders.createTag('مهم', 0xFF445566);
    await a.notes.create(title: 'In a folder', folderId: folder.id, tagIds: [tag.id]);
    final task = await a.tasks.create(
      title: 'Water the plants',
      dueDate: const LocalDate(2027, 1, 4),
      dueMinute: 9 * 60,
      recurrence: const RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        start: LocalDate(2027, 1, 4),
        weekdays: {1, 4},
      ),
      tagIds: [tag.id],
    );
    await a.tasks.setOccurrenceDone(task.id, const LocalDate(2027, 1, 4), true);
    final deck = await a.cards.createDeck(name: 'Español', color: 1);
    final card = await a.cards.createCard(deckId: deck.id, front: 'hola', back: 'أهلًا');
    await a.cards.review(card, fsrs.Rating.good);
    await a.counters.create(name: 'أذكار', color: 2, target: 33);
    await settled([a, b]);

    final there = (await b.tasks.getTask(task.id))!;
    expect(there.recurrence?.weekdays, {1, 4});
    expect((there.dueDate, there.dueMinute), (const LocalDate(2027, 1, 4), 540));
    expect(await b.tasks.watchCompletions(taskId: task.id).first, hasLength(1));
    expect((await b.allNotes()).single.tagIds, [tag.id]);

    // Undone there, deleted here.
    await b.tasks.setOccurrenceDone(task.id, const LocalDate(2027, 1, 4), false);
    await a.cards.deleteDeck(deck.id);
    await a.folders.deleteFolder(folder.id);
    await settled([a, b]);
    expect(await a.tasks.watchCompletions(taskId: task.id).first, isEmpty);
    expect((await b.allNotes()).single.folderId, isNull);
  });

  test('the same day ticked off on both phones counts once', () async {
    final t = await a.tasks.create(
      title: 'Walk',
      dueDate: const LocalDate(2027, 1, 4),
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily, start: LocalDate(2027, 1, 4)),
    );
    await settled([a, b]);
    await a.tasks.setOccurrenceDone(t.id, const LocalDate(2027, 1, 5), true);
    await b.tasks.setOccurrenceDone(t.id, const LocalDate(2027, 1, 5), true);
    await settled([a, b]);
    expect(await a.tasks.watchCompletions(taskId: t.id).first, hasLength(1));
  });

  group('private notes', () {
    const secret = 'the combination is 4711';

    test('travel encrypted and open with the recovery code', () async {
      final n = await a.notes.create(title: 'Safe', plainText: secret);
      await settled([a, b]);
      final code = await a.vault.create(VaultMethod.pin, '2580');
      await a.notes.setLock(n.id, LockLevel.locked);
      await settled([a, b]);

      final dump = await cloud.sql('select json_agg(n) from public.notes n');
      expect(dump, isNot(contains('4711')));
      expect(dump, isNot(contains('Safe')));
      expect((await b.notes.getNote(n.id))!.isSealed, isTrue);
      expect(await b.db.searchIds('combination'), isEmpty);
      expect(b.vault.needsRecovery, isTrue);
      expect(await b.vault.unlockWithRecovery(code), UnlockResult.opened);
      expect((await b.notes.getNote(n.id))!.plainText, secret);

      // Unlocked for good over there.
      await b.notes.setLock(n.id, LockLevel.open);
      await settled([b, a]);
      expect((await a.notes.getNote(n.id))!.plainText, secret);
    });

    test('a new recovery code reaches the other phone', () async {
      final old = await a.vault.create(VaultMethod.pin, '2580');
      await settled([a, b]);
      expect(await b.vault.unlockWithRecovery(old), UnlockResult.opened);
      final fresh = await b.vault.newRecoveryCode();
      await settled([b, a]);
      await a.vault.close();
      expect(await a.vault.unlockWithRecovery(old), UnlockResult.wrong);
      expect(await a.vault.unlockWithRecovery(fresh), UnlockResult.opened);
    });

    test('two private spaces are only joined with the code of the first', () async {
      final code = await a.vault.create(VaultMethod.pin, '2580');
      final mine = await a.notes.create(title: 'A', plainText: 'on a');
      await a.notes.setLock(mine.id, LockLevel.locked);
      await b.vault.create(VaultMethod.pin, '1379');
      final theirs = await b.notes.create(title: 'B', plainText: secret);
      await b.notes.setLock(theirs.id, LockLevel.locked);
      await a.sync();

      expect((await b.sync()).otherVault, isTrue);
      expect(await cloud.sql("select count(*) from public.notes where id = '${theirs.id}'"), '0');
      expect((await b.notes.getNote(theirs.id))!.plainText, secret, reason: 'still there');

      final v = (await b.api.vault())!;
      final portable = {...v, 'recoverySalt': v['recovery_salt']};
      expect(await b.vault.join(portable, 'AAAA-BBBB'), isFalse);
      expect(await b.vault.join(portable, code), isTrue);
      await b.engine.retryRefused();
      await settled([b, a]);
      expect((await a.notes.getNote(theirs.id))!.plainText, secret);
      expect((await b.notes.getNote(mine.id))!.plainText, 'on a');
    });
  });

  test('a full account keeps the rest waiting, and sends it once there is room', () async {
    await cloud.sql("update public.plans set text_bytes = 3000 where id = 'basic'");
    addTearDown(() => cloud.sql("update public.plans set text_bytes = 25 * 1024 * 1024 where id = 'basic'"));
    await a.notes.create(title: 'Small', plainText: 'fits');
    await a.notes.create(title: 'Large', plainText: 'x' * 4000);
    final r = await a.sync();
    expect(r.full, isTrue);
    expect(await a.waiting(), 1);
    expect(await a.allNotes(), hasLength(2), reason: 'nothing is lost here');
    await b.sync();
    expect(await texts(b), ['Small|fits']);

    await cloud.givePlan(user, 'smart');
    await a.engine.retryRefused();
    expect((await a.sync()).full, isFalse);
    await settled([a, b]);
    expect(await b.allNotes(), hasLength(2));
  });

  test('another account gets a full copy and never sees the first one', () async {
    await a.notes.create(title: 'Mine', plainText: 'one');
    final gone = await a.notes.create(title: 'Deleted', plainText: 'two');
    await settled([a, b]);
    await a.notes.deleteForever(gone.id);

    final other = await cloud.newUser();
    a.api.userId = other;
    await a.engine.forgetServer();
    await a.tracker.enqueueEverything();
    await a.sync();
    final c = await third(other);
    await c.sync();
    expect(await texts(c), ['Mine|one']);
    await b.sync();
    expect(await texts(b), ['Deleted|two', 'Mine|one'], reason: 'the first account is as it was');
  });

  group('files', () {
    Future<Attachment> attach(Device d, String noteId, List<int> bytes, [String name = 'photo.jpg']) async {
      final f = File('${(await d.files.tempDir()).path}/in')..writeAsBytesSync(bytes);
      return d.attachments.importFile(f.path, fileName: name, owner: AttachmentOwner.note, ownerId: noteId);
    }

    Future<List<Attachment>> filesOf(Device d, String noteId) =>
        d.attachments.watchFor(AttachmentOwner.note, noteId).first;
    Future<String> objects() => cloud.sql("select count(*) from storage.objects where name like '$user/%'");

    test('travel on the free plan too, until its space is full', () async {
      await cloud.sql("update public.plans set media_bytes = 1000 where id = 'basic'");
      addTearDown(() => cloud.sql("update public.plans set media_bytes = 50 * 1024 * 1024 where id = 'basic'"));
      final n = await a.notes.create(title: 'Trip');
      await attach(a, n.id, List.filled(600, 1), 'fits.bin');
      final big = await attach(a, n.id, List.filled(700, 2), 'waits.bin');
      await a.syncAll();
      expect(a.fileSync.hold.value.name, 'full');
      expect(await objects(), '1');
      expect((await filesOf(a, n.id)).every((f) => f.isHere), isTrue, reason: 'nothing is lost here');
      await b.syncAll();
      expect({for (final f in await filesOf(b, n.id)) f.fileName: f.isHere}, {'fits.bin': true, 'waits.bin': false});

      // Making room is enough; so would be a bigger plan.
      await a.attachments.delete((await filesOf(a, n.id)).firstWhere((f) => f.id != big.id).id);
      await a.syncAll();
      await a.syncAll();
      expect(await cloud.sql("select name from storage.objects where name like '$user/%'"), contains(big.id));
      await b.syncAll();
      expect((await filesOf(b, n.id)).single.isHere, isTrue);
    });

    test('reach the other phone unchanged, and leave with the note', () async {
      await cloud.givePlan(user, 'smart');
      final n = await a.notes.create(title: 'Trip');
      final bytes = List.generate(5000, (i) => i * 7 % 256);
      final f = await attach(a, n.id, bytes, 'صورة 1.jpg');
      await a.attachments.setLayout(f.id, x: 1, y: 2, w: 3, h: 2);
      await a.syncAll();
      await b.syncAll();
      final got = (await filesOf(b, n.id)).single;
      expect((got.fileName, got.gridX, got.gridW), ('صورة 1.jpg', 1, 3));
      expect(await File(await b.attachments.absolutePath(got)).readAsBytes(), bytes);

      await b.notes.deleteForever(n.id);
      await b.syncAll();
      await a.syncAll();
      expect(await filesOf(a, n.id), isEmpty);
      expect(await objects(), '0');
      final left = Directory('${(await a.files.attachmentsDir()).path}/${f.id}');
      expect(left.existsSync() ? left.listSync() : const [], isEmpty);
    });

    test('of a note locked later arrive encrypted, the open copy goes', () async {
      await cloud.givePlan(user, 'smart');
      final n = await a.notes.create(title: 'Scan');
      final bytes = utf8.encode('passport number 1234567 ' * 40);
      final f = await attach(a, n.id, bytes, 'passport.txt');
      await a.syncAll();
      await b.syncAll();
      final code = await a.vault.create(VaultMethod.pin, '2580');
      await a.notes.setLock(n.id, LockLevel.locked);
      await a.syncAll();
      await b.syncAll();
      await a.syncAll();
      await b.syncAll();

      expect(await objects(), '1', reason: 'the open copy was removed from the cloud');
      final key = await cloud.sql("select object_key from public.attachments where id = '${f.id}'");
      expect(latin1.decode(await cloud.object(key).readAsBytes()), isNot(contains('passport')));
      expect(
        await cloud.sql("select file_name from public.attachments where id = '${f.id}'"),
        isNot(contains('passport')),
      );
      final onB = Directory('${(await b.files.attachmentsDir()).path}/${f.id}').listSync();
      expect(onB, hasLength(1));
      expect(latin1.decode(await File(onB.single.path).readAsBytes()), isNot(contains('passport')));

      await b.vault.unlockWithRecovery(code);
      final got = (await filesOf(b, n.id)).single;
      expect(got.fileName, 'passport.txt');
      expect(await File(await b.attachments.absolutePath(got)).readAsBytes(), bytes);
    });

    test('of a locked note, once locked, are never put back in the open', () async {
      await cloud.givePlan(user, 'smart');
      final n = await a.notes.create(title: 'Scan');
      final f = await attach(a, n.id, utf8.encode('passport number 1234567'), 'passport.txt');
      await a.syncAll();
      await b.syncAll();
      await a.vault.create(VaultMethod.pin, '2580');
      await a.notes.setLock(n.id, LockLevel.locked);
      // The plan has ended, so the encrypted file can't be sent. The open one
      // still has to go. Meanwhile the other phone moves it, a moment later.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await b.attachments.setLayout(f.id, x: 2, y: 0, w: 1, h: 1);
      await a.syncAll(upload: false);
      expect(await objects(), '0');
      await b.syncAll(upload: false);
      await a.syncAll(upload: false);
      await b.syncAll(upload: false);
      expect(await cloud.sql("select is_encrypted from public.attachments where id = '${f.id}'"), 't');
      expect((await filesOf(a, n.id)).single.isEncrypted, isTrue);
    });

    test('a damaged download is not accepted', () async {
      await cloud.givePlan(user, 'smart');
      final n = await a.notes.create(title: 'Trip');
      final f = await attach(a, n.id, [1, 2, 3, 4]);
      await a.syncAll();
      final key = await cloud.sql("select object_key from public.attachments where id = '${f.id}'");
      await cloud.object(key).writeAsBytes([9, 9, 9, 9]);
      await b.syncAll();
      expect((await filesOf(b, n.id)).single.isHere, isFalse);
      expect(b.fileSync.hold.value.name, 'failed');
    });

    test('over the limit are reported, not dropped', () async {
      await cloud.givePlan(user, 'smart');
      final n = await a.notes.create(title: 'Film');
      await attach(a, n.id, List.filled(300, 1));
      a.engine.withFiles = true;
      await a.sync();
      await a.fileSync.run(mayUpload: true, maxFileBytes: 200);
      expect(a.fileSync.hold.value.name, 'tooBig');
      expect((await filesOf(a, n.id)).single.isHere, isTrue);
    });
  });

  test('two thousand notes', () async {
    await a.db.transaction(() async {
      for (var i = 0; i < 2000; i++) {
        await a.notes.create(title: 'Note $i', plainText: 'نص رقم $i ' * 20);
      }
    });
    final w = Stopwatch()..start();
    await a.sync();
    final sent = w.elapsedMilliseconds;
    await b.sync();
    printOnFailure('sent in $sent ms, fetched in ${w.elapsedMilliseconds - sent} ms, ${a.api.calls} requests');
    expect((await b.db.customSelect('select count(*) n from notes').getSingle()).data['n'], 2000);
    expect(w.elapsed, lessThan(const Duration(seconds: 40)));
  });

  // Whatever people do on three phones, in whatever order they come online:
  // afterwards all have the same, and no text anyone wrote last is gone.
  for (final seed in [1, 2, 3, 4, 5, 6]) {
    test('three phones, anything goes (seed $seed)', () async {
      final c = await third(user), random = Random(seed), all = [a, b, c];
      final written = <String>{}, dropped = <String>{};
      var k = 0;
      for (var step = 0; step < 60; step++) {
        final d = all[random.nextInt(3)];
        final notes = await d.allNotes();
        final n = notes.isEmpty ? null : await d.notes.getNote(notes[random.nextInt(notes.length)].id);
        switch (random.nextInt(9)) {
          case 0 || 1:
            final text = 'text ${k++}';
            await d.notes.create(title: 'n$k', plainText: text);
            written.add(text);
          case 2 || 3 when n != null:
            final text = 'text ${k++}';
            await d.notes.save(n.copyWith(plainText: text, body: ''));
            written.add(text);
            dropped.add(n.plainText); // replaced on purpose
          case 4 when n != null:
            await d.notes.deleteForever(n.id);
            dropped.add(n.plainText);
          case 5 when n != null:
            await d.notes.setPinned(n.id, random.nextBool());
          case 6:
            final t = await d.tasks.create(title: 't$step', dueDate: const LocalDate(2027, 1, 1));
            if (random.nextBool()) await d.tasks.setDone(t.id, true);
          default:
            await d.sync();
        }
      }
      await settled(all);
      final here = {for (final n in await a.allNotes()) n.plainText};
      expect(here, containsAll(written.difference(dropped)));
    });
  }
}
