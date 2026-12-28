import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/authentication/account_view.dart';
import 'package:nauta/features/plans/plan.dart';
import 'package:nauta/features/plans/plan_service.dart';
import 'package:nauta/features/plans/plans_view.dart';
import 'package:nauta/features/synchronization/sync_service.dart';

import '../support/fake_cloud.dart';
import '../support/harness.dart';

void main() {
  late FakeCloud cloud;
  FakeCloud signedOut() => cloud = FakeCloud();
  FakeCloud signedIn() => cloud = FakeCloud(signedInAs: 'mona@example.com');

  Future<void> start(WidgetTester t, Widget screen, {Locale locale = const Locale('en'), double scale = 1}) async {
    await t.runAsync(() => Get.find<SyncService>().init());
    await Harness.pump(t, screen, locale: locale, textScale: scale, size: const Size(360, 640));
  }

  Future<void> press(WidgetTester t, String label) async {
    final f = find.text(label);
    // Long lists only build what is near the screen.
    for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -250), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await Harness.settle(t);
  }

  appTest('signing in takes an address and the code sent to it', (t) async {
    await start(t, const AccountView());
    await press(t, 'Send me a code');
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(cloud.sent, isEmpty);

    await t.enterText(find.byType(TextField), ' Mona@Example.com ');
    await press(t, 'Send me a code');
    expect(cloud.sent, ['mona@example.com']);
    expect(find.text('Check your email'), findsOneWidget);

    await press(t, 'Continue');
    expect(find.text('Enter the code from the email.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '12 34');
    await press(t, 'Continue');
    expect(find.text('That\'s not the whole code. Copy every digit from the email.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '99999999');
    await press(t, 'Continue');
    expect(find.textContaining('wrong or too old'), findsOneWidget);
    // Typed on an Arabic keyboard.
    await t.enterText(find.byType(TextField), '١٢٣٤٥٦٧٨');
    await press(t, 'Continue');
    expect(find.text('mona@example.com'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
  }, cloud: signedOut);

  appTest('another code can be asked for after a minute', (t) async {
    await start(t, const AccountView());
    await t.enterText(find.byType(TextField), 'mona@example.com');
    await press(t, 'Send me a code');
    expect(find.textContaining('New code in'), findsOneWidget);
    await t.pump(const Duration(seconds: 61));
    await t.pump();
    await press(t, 'Send a new code');
    expect(cloud.sent.length, 2);
  }, cloud: signedOut);

  appTest('no connection is said plainly, and the address stays', (t) async {
    await start(t, const AccountView());
    cloud.fail = const SocketException('x');
    await t.enterText(find.byType(TextField), 'mona@example.com');
    await press(t, 'Send me a code');
    expect(find.textContaining('No connection to the cloud'), findsOneWidget);
    expect(find.text('mona@example.com'), findsOneWidget);
  }, cloud: signedOut);

  appTest('email choices are saved with what the emails need to know', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (_) async => {'identifier': 'Africa/Cairo'},
    );
    await start(t, const AccountView());
    await press(t, 'Daily summary');
    expect(cloud.saved.single, containsPair('email_daily', true));
    expect(cloud.saved.single, containsPair('email_overdue', true));
    expect(cloud.saved.single['timezone'], 'Africa/Cairo');
    expect(cloud.saved.single['locale'], 'en');
  }, cloud: signedIn);

  appTest('a code for free time turns the plan on', (t) async {
    await start(t, const PlansView());
    await press(t, 'Use');
    expect(find.text('Enter a code first.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'nope');
    await press(t, 'Use');
    expect(find.textContaining("don't know this code"), findsOneWidget);
    // Works for either plan, so it asks. Closing the question uses nothing up.
    cloud
      ..answer = {
        'ok': true,
        'kind': 'choose',
        'days': 30,
        'plans': ['smart', 'genius'],
      }
      ..answerFor = {
        'ok': true,
        'kind': 'free',
        'plan': 'genius',
        'days': 30,
        'balance_cents': 0,
        'until': DateTime.now().toUtc().add(const Duration(days: 30)).toIso8601String(),
      }
      ..state = {
        'plan': 'genius',
        'text_limit': null,
        'media_limit': 1 << 30,
        'entitlement': {
          'plan': 'genius',
          'source': 'promo',
          'status': 'active',
          'expires_at': DateTime.now().toUtc().add(const Duration(days: 30)).toIso8601String(),
        },
      };
    await t.enterText(find.byType(TextField), 'WELCOME2027NOTEIT');
    await press(t, 'Use');
    expect(find.text('Which plan would you like?'), findsOneWidget);
    expect(find.textContaining('30 days'), findsOneWidget);
    Get.back<void>();
    await Harness.settle(t);
    expect(cloud.redeemed, ['nope', 'WELCOME2027NOTEIT']);
    expect(PlanService.to.plan.value, Plan.basic);

    await press(t, 'Use');
    await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Genius')));
    await Harness.settle(t);
    expect(cloud.redeemed.last, 'WELCOME2027NOTEIT for genius');
    expect(find.text('Genius is yours. Enjoy!'), findsOneWidget);
    expect(find.textContaining('Nothing to pay'), findsOneWidget);
    await t.tap(find.text('Done'));
    await Harness.settle(t);
    expect(PlanService.to.plan.value, Plan.genius);
  }, cloud: signedIn);

  appTest('the first connection explains both choices and does nothing by itself', (t) async {
    await t.runAsync(() => sl<NoteRepository>().create(title: 'Mine', plainText: 'x'));
    cloud.contents = {'notes': 3, 'tasks': 1, 'cards': 0, 'others': 0, 'changed_at': '2026-12-01T10:00:00Z'};
    await start(t, const AccountView());
    expect(Get.find<SyncService>().status.value, SyncStatus.asking);
    expect(find.text('What should happen to the notes on this phone?'), findsOneWidget);
    expect(find.text('1 note'), findsOneWidget);
    expect(find.text('3 notes · 1 task'), findsOneWidget);
    expect(find.text('Sync now'), findsNothing);

    await press(t, "Replace them with what's in my account");
    expect(find.textContaining('This removes from this phone: 1 note.'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await Harness.settle(t);
    expect(Get.find<SyncService>().status.value, SyncStatus.asking);

    await press(t, 'Keep them and sync them with my account');
    await t.runAsync(() => Get.find<SyncService>().finished());
    await Harness.settle(t);
    expect(Get.find<SyncService>().status.value, SyncStatus.idle);
    await t.drag(find.byType(ListView).first, const Offset(0, 2000), warnIfMissed: false);
    await Harness.settle(t);
    expect(find.text('Sync now'), findsOneWidget);
  }, cloud: signedIn);

  appTest('an empty account offers nothing to replace the notes with', (t) async {
    await t.runAsync(() => sl<NoteRepository>().create(title: 'Mine', plainText: 'x'));
    await start(t, const AccountView());
    expect(find.textContaining('Your account is still empty'), findsOneWidget);
    await press(t, "Replace them with what's in my account");
    expect(find.byType(AlertDialog), findsNothing);
  }, cloud: signedIn);

  appTest('syncing by itself can be slowed down or turned off', (t) async {
    await start(t, const AccountView());
    final sync = Get.find<SyncService>();
    await press(t, 'Every hour');
    expect(sync.pace.value, SyncPace.hour);
    await press(t, 'Sync by itself');
    expect(sync.automatic.value, isFalse);
    expect(find.text('Every hour'), findsNothing);
    expect(find.textContaining('Only when you tap Sync now'), findsOneWidget);
  }, cloud: signedIn);

  for (final lang in ['en', 'ar']) {
    appTest('the choice fits a small phone with large text ($lang)', (t) async {
      await t.runAsync(() => sl<NoteRepository>().create(title: 'Mine', plainText: 'x'));
      cloud.contents = {'notes': 1234, 'tasks': 567, 'cards': 89, 'others': 12, 'changed_at': '2026-12-01T10:00:00Z'};
      await start(t, const AccountView(), locale: Locale(lang), scale: 1.3);
      for (var i = 0; i < 5; i++) {
        expect(t.takeException(), isNull);
        await t.drag(find.byType(ListView).first, const Offset(0, -300), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 80));
      }
    }, cloud: signedIn);

    for (final (name, state) in [
      ('ended', _state('basic', 'genius', 'expired', renews: false)),
      ('payment failing', _state('smart', 'smart', 'grace', renews: true)),
      ('cancelled', _state('genius', 'genius', 'active', renews: false)),
    ]) {
      appTest('account and plans fit a small phone with large text: $name ($lang)', (t) async {
        for (final screen in const [AccountView(), PlansView()]) {
          await start(t, screen, locale: Locale(lang), scale: 1.3);
          expect(t.takeException(), isNull);
          for (var i = 0; i < 6; i++) {
            await t.drag(find.byType(ListView).first, const Offset(0, -400), warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 80));
            expect(t.takeException(), isNull);
          }
        }
      }, cloud: () => cloud = FakeCloud(signedInAs: 'mona@example.com', state: state));
    }
  }
}

Map<String, dynamic> _state(String plan, String last, String status, {required bool renews}) => {
  'plan': plan,
  'text_used': 24 << 20,
  'text_limit': plan == 'genius' ? null : 25 << 20,
  'media_used': 3 << 30,
  'media_limit': plan == 'basic' ? 50 << 20 : 1 << 30,
  'max_file': 50 << 20,
  'entitlement': {
    'plan': last,
    'source': 'google_play',
    'status': status,
    'auto_renews': renews,
    'expires_at': DateTime.now().toUtc().add(Duration(days: plan == 'basic' ? -2 : 12)).toIso8601String(),
  },
};
