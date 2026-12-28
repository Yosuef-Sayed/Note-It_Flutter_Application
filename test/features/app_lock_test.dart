import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/utils/errand.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/privacy/private_space_view.dart';
import 'package:nauta/features/privacy/unlock_panel.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/security/app_lock.dart';
import 'package:nauta/features/security/app_lock_gate.dart';
import 'package:nauta/features/security/device_lock.dart';
import 'package:nauta/features/security/security_view.dart';
import 'package:nauta/features/settings/settings_view.dart';
import 'package:nauta/routes/app_routes.dart';

import '../support/fake_vault.dart';
import '../support/harness.dart';

void main() {
  group('When it locks', () {
    late FakeLock phone;
    late AppLock lock;
    late DateTime now;

    AppLock make([Map<String, String> kv = const {}]) =>
        AppLock(sl<AppDatabase>(), device: phone, clock: () => now)..apply(kv);

    void leave(Duration away) {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        lock.didChangeAppLifecycleState(s);
      }
      now = now.add(away);
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        lock.didChangeAppLifecycleState(s);
      }
    }

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await Harness.setUp();
      phone = FakeLock();
      now = DateTime(2026, 12, 28, 12);
      lock = make();
    });
    tearDown(Harness.tearDown);

    test('off by default, and then never in the way', () {
      expect(lock.enabled.value, isFalse);
      leave(const Duration(days: 1));
      lock.lock();
      expect(lock.locked.value, isFalse);
    });

    test('turning it on and off takes the phone\'s lock', () async {
      phone.answer = LockAnswer.cancelled;
      expect(await lock.setEnabled(true), LockAnswer.cancelled);
      expect(lock.enabled.value, isFalse);
      phone.answer = LockAnswer.ok;
      expect(await lock.setEnabled(true), LockAnswer.ok);
      expect((lock.enabled.value, lock.locked.value, phone.preview), (true, false, true));
      phone.answer = LockAnswer.failed;
      expect(await lock.setEnabled(false), LockAnswer.failed);
      expect(lock.enabled.value, isTrue, reason: 'nobody else can turn it off');
      phone.answer = LockAnswer.ok;
      expect(await lock.setEnabled(false), LockAnswer.ok);
      expect((lock.enabled.value, phone.preview), (false, false));
    });

    test('a phone without a lock can\'t turn it on', () async {
      phone.phone = const DeviceLockInfo();
      expect(await lock.setEnabled(true), LockAnswer.none);
      expect(lock.enabled.value, isFalse);
    });

    test('after a restart it is locked, with the choices kept', () async {
      await lock.setEnabled(true);
      await lock.setAfter(900);
      await lock.setBiometrics(false);
      final again = make(await sl<AppDatabase>().allKv());
      expect((again.enabled.value, again.locked.value), (true, true));
      expect((again.after.value, again.biometrics.value), (900, false));
      expect(await again.unlock(), LockAnswer.ok);
      expect(phone.asked.last.biometrics, isFalse);
      expect(again.locked.value, isFalse);
    });

    for (final s in AppLock.choices) {
      test('away for $s seconds', () async {
        await lock.setEnabled(true);
        await lock.setAfter(s);
        if (s > 0) {
          leave(Duration(seconds: s - 1));
          expect(lock.locked.value, isFalse, reason: 'not yet');
        }
        leave(Duration(seconds: s));
        expect(lock.locked.value, isTrue);
      });
    }

    test('a dialog or a call on top is not leaving', () async {
      await lock.setEnabled(true);
      await lock.setAfter(0);
      lock.didChangeAppLifecycleState(AppLifecycleState.inactive);
      lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(lock.locked.value, isFalse);
    });

    test('a clock turned back doesn\'t keep it open', () async {
      await lock.setEnabled(true);
      leave(const Duration(hours: -3));
      expect(lock.locked.value, isTrue);
    });

    test('the system\'s own page for a PIN doesn\'t lock it again', () async {
      await lock.setEnabled(true);
      await lock.setAfter(0);
      leave(Duration.zero);
      expect(lock.locked.value, isTrue);
      phone.meanwhile = () => leave(const Duration(minutes: 3));
      expect(await lock.unlock(), LockAnswer.ok);
      expect(lock.locked.value, isFalse);
    });

    test('cancelling leaves it locked', () async {
      await lock.setEnabled(true);
      lock.lock();
      for (final a in [LockAnswer.cancelled, LockAnswer.lockedOut, LockAnswer.failed]) {
        phone.answer = a;
        expect(await lock.unlock(), a);
        expect(lock.locked.value, isTrue);
      }
    });

    test('choosing a file is not leaving, for two minutes', () async {
      await lock.setEnabled(true);
      await lock.setAfter(0);
      await Errand.run(() async => leave(const Duration(seconds: 100)));
      expect(lock.locked.value, isFalse);
      await Errand.run(() async => leave(const Duration(seconds: 121)));
      expect(lock.locked.value, isTrue);
    });

    test('what was asked for from outside waits for the lock', () async {
      await lock.setEnabled(true);
      lock.lock();
      var done = 0;
      lock.whenOpen(() => done++);
      expect(done, 0);
      await lock.unlock();
      expect(done, 1);
      lock.whenOpen(() => done++);
      expect(done, 2);
    });

    test('untouched it locks, but not during a recording', () {
      fakeAsync((time) {
        var recording = true;
        lock.busy.add(() => recording);
        lock.setEnabled(true);
        time.flushMicrotasks();
        time.elapse(const Duration(minutes: 30));
        expect(lock.locked.value, isFalse);
        recording = false;
        time.elapse(const Duration(minutes: 5));
        expect(lock.locked.value, isTrue);
      });
    });

    test('if the phone\'s lock is removed, its owner gets back in', () async {
      await lock.setEnabled(true);
      lock.lock();
      await lock.giveUp();
      expect(lock.locked.value, isTrue, reason: 'the phone still has one');
      phone.phone = const DeviceLockInfo();
      expect(await lock.unlock(), LockAnswer.none);
      await lock.giveUp();
      expect((lock.locked.value, lock.enabled.value), (false, false));
    });
  });

  group('What is seen', () {
    FakeLock phone() => AppLock.to.device as FakeLock;

    Future<void> pump(WidgetTester tester, Widget child, {Locale locale = const Locale('en')}) => Harness.pump(
      tester,
      child,
      locale: locale,
      wrap: (c) => AppLockGate(child: c),
    );

    for (final locale in const [Locale('en'), Locale('ar')]) {
      appTest('locked, nothing behind it shows and back closes nothing (${locale.languageCode})', (tester) async {
        final field = TextEditingController(text: 'half a sentence');
        addTearDown(field.dispose);
        await pump(tester, const Scaffold(body: Text('Dentist at 5')), locale: locale);
        Get.to<void>(() => Scaffold(body: TextField(controller: field)));
        await Harness.settle(tester);
        await tester.runAsync(() => AppLock.to.setEnabled(true));
        phone().answer = LockAnswer.cancelled;
        AppLock.to.lock();
        await Harness.settle(tester);
        expect(find.text('app_locked'.tr), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Dentist at 5'), findsNothing);
        expect(find.bySemanticsLabel(RegExp('half a')), findsNothing);
        expect(tester.takeException(), isNull);

        final left = <String>[];
        final platform = tester.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (c) async {
            left.add(c.method);
            return null;
          });
        await tester.binding.handlePopRoute();
        platform.setMockMethodCallHandler(SystemChannels.platform, null);
        await Harness.settle(tester);
        expect(left, contains('SystemNavigator.pop'), reason: 'back leaves the app');
        expect(find.text('app_locked'.tr), findsOneWidget);
        phone().answer = LockAnswer.ok;
        await tester.tap(find.text('unlock'.tr));
        await Harness.settle(tester);
        expect(find.text('half a sentence'), findsOneWidget, reason: 'everything is where it was');
      });
    }

    appTest('it asks by itself once, then waits for the button', (tester) async {
      await pump(tester, const Scaffold());
      await tester.runAsync(() => AppLock.to.setEnabled(true));
      phone()
        ..asked.clear()
        ..answer = LockAnswer.cancelled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      AppLock.to.lock();
      await Harness.settle(tester);
      expect(phone().asked, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await Harness.settle(tester);
      expect(phone().asked, hasLength(1), reason: 'no endless prompts');
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await Harness.settle(tester);
      expect(phone().asked, hasLength(2), reason: 'the app was opened again');
    });

    for (final (locale, dark) in const [
      (Locale('en'), false),
      (Locale('en'), true),
      (Locale('ar'), false),
      (Locale('ar'), true),
    ]) {
      appTest('the Security page (${locale.languageCode}, ${dark ? 'dark' : 'light'})', (tester) async {
        await Harness.pump(
          tester,
          const SecurityView(),
          locale: locale,
          brightness: dark ? Brightness.dark : Brightness.light,
          textScale: 1.3,
        );
        expect(find.text('app_lock_after'.tr), findsNothing);
        await tester.tap(find.text('lock_entire_app'.tr));
        await Harness.settle(tester);
        expect(AppLock.to.enabled.value, isTrue);
        expect(find.text('app_lock_after'.tr), findsOneWidget);
        await tester.tap(find.text('app_lock_after'.tr));
        await Harness.settle(tester);
        await tester.tap(find.text('lock_at_once'.tr).last);
        await Harness.settle(tester);
        expect(AppLock.to.after.value, 0);
        await tester.scrollUntilVisible(find.text('lock_on_close'.tr), 200, scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text('lock_on_close'.tr));
        await Harness.settle(tester);
        expect(VaultService.to.lockOnClose.value, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    appTest('a phone without a lock or fingerprint is told why', (tester) async {
      phone().phone = const DeviceLockInfo(fingerprint: true, biometric: BiometricState.notSetUp);
      await Harness.pump(tester, const SecurityView());
      expect(find.text('no_phone_lock'.tr), findsOneWidget);
      await tester.tap(find.text('lock_entire_app'.tr));
      await Harness.settle(tester);
      expect(AppLock.to.enabled.value, isFalse);
      await tester.tap(find.text('open_settings'.tr));
      expect(phone().settings, 1);
      expect(find.text('not_set_up'.tr), findsNWidgets(2));
    });

    appTest('Settings leads to Security and to the plans', (tester) async {
      await Harness.pump(tester, const SettingsView());
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('security_title'.tr), 250, scrollable: list);
      await tester.tap(find.text('security_title'.tr));
      await Harness.settle(tester);
      expect(Get.currentRoute, Routes.security);
      Get.back<void>();
      await Harness.settle(tester);
      await tester.scrollUntilVisible(find.text('plans_pricing_desc'.tr), 250, scrollable: list);
      expect(find.text('Basic'), findsOneWidget, reason: 'the current plan');
      await tester.tap(find.text('plans_pricing_desc'.tr));
      await Harness.settle(tester);
      expect(Get.currentRoute, Routes.purchase);
    });
  });

  group('Locked notes', () {
    for (final on in [true, false]) {
      appTest('closing one ${on ? 'locks it again' : 'leaves the space open'}', (tester) async {
        late String id;
        await tester.runAsync(() async {
          await VaultService.to.create(VaultMethod.pin, '482913');
          await VaultService.to.setAutoLock(15);
          await VaultService.to.setLockOnClose(on);
          final n = await sl<NoteRepository>().create(title: 'Bank safe', plainText: '7731', kind: NoteKind.code);
          await sl<NoteRepository>().setLock(n.id, LockLevel.locked);
          id = n.id;
        });
        await Harness.pump(tester, const Scaffold());
        Get.toNamed<void>(Routes.privateSpace);
        await Harness.settle(tester);
        Get.toNamed<void>(Routes.note, arguments: id);
        await Harness.settle(tester);
        expect(find.byType(PrivateScreen), findsOneWidget);
        // Something typed in the last moment is kept.
        await tester.enterText(find.byType(TextField).first, 'Bank safe 2');
        Get.back<void>();
        await Harness.settle(tester, 20);
        expect(VaultService.to.isOpen, !on);
        expect(find.byType(UnlockPanel), on ? findsOneWidget : findsNothing);
        await tester.runAsync(() async {
          if (on) await VaultService.to.unlock('482913');
          expect((await sl<NoteRepository>().getNote(id))!.title, 'Bank safe 2');
          await VaultService.to.close();
        });
      });
    }

    test('leaving the app with one open locks it, whatever the time chosen', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await Harness.setUp();
      final v = VaultService.to;
      await v.create(VaultMethod.pin, '482913');
      await v.setAutoLock(15);
      await v.setLockOnClose(true);
      v.noteOpened();
      v.didChangeAppLifecycleState(AppLifecycleState.hidden);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(v.isOpen, isFalse);
      v.didChangeAppLifecycleState(AppLifecycleState.resumed);

      // Choosing a photo for it is not leaving.
      await v.unlock('482913');
      await Errand.run(() async => v.didChangeAppLifecycleState(AppLifecycleState.hidden));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(v.isOpen, isTrue);
      v.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await v.close();
      await Harness.tearDown();
    });
  });
}
