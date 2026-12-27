@Timeout(Duration(minutes: 2))
library;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/notifications/notification_service.dart';
import 'package:note_it/features/plans/plan.dart';
import 'package:note_it/features/plans/plan_service.dart';
import 'package:note_it/features/synchronization/sync_engine.dart';
import 'package:note_it/features/synchronization/sync_service.dart';

import '../support/harness.dart';
import 'device.dart';
import 'local_cloud.dart';

/// The app itself (its services, wired as at start) next to a second phone,
/// both talking to the real database rules.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  if (!LocalCloud.available) {
    test('needs the Postgres programs', () {}, skip: 'psql, initdb and pg_ctl are not installed');
    return;
  }

  late LocalCloud cloud;
  late LocalApi api;
  late String user;
  late SyncService sync;
  final phones = <Device>[];

  setUpAll(() async => cloud = await LocalCloud.start());
  tearDownAll(() => cloud.stop());
  setUp(() async {
    SyncEngine.openNotes.clear();
    user = await cloud.newUser();
    api = LocalApi(cloud, null);
    await Harness.setUp(cloud: api);
    // Reminders are the system's business, which isn't there.
    await Get.delete<NotificationService>(force: true);
    sync = Get.find<SyncService>();
    await sync.init();
  });
  tearDown(() async {
    await sync.finished();
    for (final d in phones) {
      await d.dispose();
    }
    phones.clear();
    await Harness.tearDown();
  });

  Future<Device> phone(String owner) async {
    final d = await Device.make('other', cloud, owner);
    phones.add(d);
    return d;
  }

  Future<void> until(bool Function() ready, String what) async {
    for (var i = 0; i < 400 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(ready(), isTrue, reason: what);
  }

  Future<void> signIn(String id, {SyncStatus to = SyncStatus.idle}) async {
    api.signIn(id);
    await until(() => sync.status.value == to, 'status $to, is ${sync.status.value}');
  }

  Future<List<String>> titles() async =>
      [for (final n in await sl<NoteRepository>().watchNotes(const NoteQuery()).first) n.title]..sort();
  Future<List<String>> titlesOn(Device d) async => [for (final n in await d.allNotes()) n.title]..sort();
  Future<Note> write(String title) => sl<NoteRepository>().create(title: title, plainText: 'text');

  test('without an account nothing is asked of the server, and nothing is lost', () async {
    await write('before');
    expect(sync.status.value, SyncStatus.off);
    expect(api.calls, 0);
    await sync.syncNow();
    expect(api.calls, 0);
  });

  test('the first sign-in sends what is already there, and fetches the rest', () async {
    await write('here');
    final other = await phone(user);
    await other.notes.create(title: 'there', plainText: 'text');
    await other.sync();
    await signIn(user);
    expect(await titles(), ['here', 'there']);
    await other.sync();
    expect(await titlesOn(other), ['here', 'there']);
    expect(sync.pending.value, 0);
    expect(sync.lastSynced.value, isNotNull);
    expect(PlanService.to.plan.value, Plan.basic);
  });

  test('a change is sent by itself a moment later', () async {
    await signIn(user);
    await write('quick');
    await until(() => sync.pending.value == 1, 'the change is waiting');
    await until(() => sync.pending.value == 0 && sync.status.value == SyncStatus.idle, 'the change is sent');
    final other = await phone(user);
    await other.sync();
    expect(await titlesOn(other), ['quick']);
  });

  test('changes made after signing out go once the same person is back', () async {
    await signIn(user);
    await sync.signOut();
    expect(sync.status.value, SyncStatus.off);
    expect(sync.userEmail.value, isNull);
    await write('while away');
    await signIn(user);
    final other = await phone(user);
    await other.sync();
    expect(await titlesOn(other), ['while away']);
  });

  test("notes of one account never reach another one without a yes", () async {
    await write('mine');
    await signIn(user);
    await sync.signOut();
    final second = await cloud.newUser();
    await signIn(second, to: SyncStatus.asking);
    await sync.syncNow();
    await write('still waiting');
    await Future<void>.delayed(const Duration(seconds: 4));
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$second'"), '0');

    await sync.addNotesHere();
    expect(sync.status.value, SyncStatus.idle);
    final other = await phone(second), old = await phone(user);
    await other.sync();
    await old.sync();
    expect(await titlesOn(other), ['mine', 'still waiting']);
    expect(await titlesOn(old), ['mine']);
  });

  test('signing out instead leaves everything as it was', () async {
    await write('mine');
    await signIn(user);
    await sync.signOut();
    await signIn(await cloud.newUser(), to: SyncStatus.asking);
    await sync.signOut();
    await signIn(user);
    expect(await titles(), ['mine']);
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$user'"), '1');
  });

  test('deleting the account keeps the notes on this phone', () async {
    final n = await write('kept');
    await signIn(user);
    await sync.deleteAccount();
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$user'"), '0');
    expect(await titles(), ['kept']);
    expect(sync.status.value, SyncStatus.off);
    expect(sync.pending.value, 0);
    // And they can go to a new account without being asked about.
    await sl<NoteRepository>().setPinned(n.id, true);
    final again = await cloud.newUser();
    await signIn(again);
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$again'"), '1');
  });

  test('a failed deletion changes nothing', () async {
    await write('kept');
    await signIn(user);
    api.offline = true;
    await expectLater(sync.deleteAccount(), throwsA(anything));
    api.offline = false;
    expect(sync.signedIn, isTrue);
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$user'"), '1');
    await sync.syncNow();
    expect(sync.status.value, SyncStatus.idle);
  });

  test('without a connection writing goes on, and it is sent later', () async {
    await signIn(user);
    api.offline = true;
    await write('offline');
    await sync.syncNow();
    expect(sync.status.value, SyncStatus.offline);
    expect(await titles(), ['offline']);
    api.offline = false;
    await sync.syncNow();
    expect(sync.status.value, SyncStatus.idle);
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$user'"), '1');
  });

  test('a full plan says so, and a bigger one sends the rest', () async {
    await signIn(user);
    await cloud.sql(
      "insert into private.accounts (user_id, text_bytes) values ('$user', 25 * 1024 * 1024 - 10) "
      'on conflict (user_id) do update set text_bytes = excluded.text_bytes',
    );
    await write('no room');
    await sync.syncNow();
    expect(sync.status.value, SyncStatus.full);
    expect(await titles(), ['no room']);

    await cloud.givePlan(user, 'smart');
    await sync.refreshPlan();
    expect(PlanService.to.plan.value, Plan.smart);
    await sync.syncNow();
    expect(sync.status.value, SyncStatus.idle);
    expect(await cloud.sql("select count(*) from public.notes where user_id = '$user'"), '1');
  });

  test('when a plan ends its extras go and everything written stays', () async {
    await cloud.givePlan(user, 'genius');
    await write('kept');
    await signIn(user);
    expect(PlanService.to.can(Perk.animatedStyles), isTrue);
    await cloud.sql(
      "select public.srv_apply_purchase('google_play', 'token-$user-genius', '$user', 'noteit_genius', 'expired', "
      "false, now() - interval '31 days', now() - interval '1 minute', null, null, null, false)",
    );
    await sync.refreshPlan();
    expect(PlanService.to.plan.value, Plan.basic);
    expect(PlanService.to.state.value.lapsed, isTrue);
    expect(PlanService.to.state.value.lastPlan, Plan.genius);
    expect(PlanService.to.can(Perk.customColor), isFalse);
    await sync.syncNow();
    expect(sync.status.value, SyncStatus.idle);
    expect(await titles(), ['kept']);
  });

  test('the plan is known at the next start, and ends by the clock', () async {
    await cloud.givePlan(user, 'smart');
    await signIn(user);
    final kv = {for (final r in await sl<AppDatabase>().select(sl<AppDatabase>().keyValues).get()) r.key: r.value};
    PlanService at(Duration later) => PlanService(clock: () => DateTime.now().add(later))..apply(kv);
    final soon = at(Duration.zero), late = at(const Duration(days: 40));
    expect(soon.plan.value, Plan.smart);
    expect(late.plan.value, Plan.basic);
    soon.onClose();
    // Signing out takes it away.
    await sync.signOut();
    expect(PlanService.to.plan.value, Plan.basic);
  });

  test('a note being written is left alone until it is closed', () async {
    final n = await write('draft');
    await signIn(user);
    final other = await phone(user);
    await other.sync();
    sync.noteOpened(n.id);
    final theirs = (await other.notes.getNote(n.id))!;
    await other.notes.save(theirs.copyWith(title: 'from the other phone'));
    await other.sync();
    await sync.syncNow();
    expect(await titles(), ['draft']);
    sync.noteClosed(n.id);
    await until(() => sync.status.value == SyncStatus.syncing, 'closing starts a sync');
    await until(() => sync.status.value == SyncStatus.idle, 'and it ends');
    expect(await titles(), ['from the other phone']);
  });
}
