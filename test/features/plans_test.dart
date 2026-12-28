import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:nauta/features/plans/account_state.dart';
import 'package:nauta/features/plans/billing_service.dart';
import 'package:nauta/features/plans/plan.dart';
import 'package:nauta/features/plans/plan_service.dart';
import 'package:nauta/features/plans/plans_view.dart';
import 'package:nauta/features/synchronization/sync_service.dart';

import '../support/fake_cloud.dart';
import '../support/harness.dart';

final _end = DateTime.utc(2099, 3, 14, 12);

Map<String, dynamic> _paid(
  String plan,
  String period, {
  bool renews = true,
  bool trial = false,
  String? next,
  String status = 'active',
}) => {
  'plan': plan,
  'text_used': 1 << 20,
  'text_limit': plan == 'genius' ? null : 125 << 20,
  'media_used': 3 << 20,
  'media_limit': 250 << 20,
  'max_file': 50 << 20,
  'entitlement': {
    'plan': plan,
    'period': period,
    'trial': trial,
    'next_plan': next,
    'source': 'google_play',
    'status': status,
    'auto_renews': renews,
    'expires_at': _end.toIso8601String(),
  },
};

const _prices = {
  (Plan.smart, Period.month): StoreOffer(price: r'$4.00', amount: 4),
  (Plan.smart, Period.year): StoreOffer(price: r'$30.00', amount: 30),
  (Plan.genius, Period.month): StoreOffer(price: r'$6.00', amount: 6),
  (Plan.genius, Period.year): StoreOffer(price: r'$50.00', amount: 50),
};

void main() {
  AccountState on(String plan, String period) => AccountState.fromJson(_paid(plan, period));

  test('each change of plan treats the time already paid for fairly', () {
    ReplacementMode change(String plan, String period, Plan to, Period by) =>
        BillingService.changeFrom(on(plan, period), to, by);
    expect(change('smart', 'month', Plan.genius, Period.month), ReplacementMode.chargeProratedPrice);
    expect(change('smart', 'year', Plan.genius, Period.year), ReplacementMode.chargeProratedPrice);
    expect(change('smart', 'month', Plan.genius, Period.year), ReplacementMode.chargeFullPrice);
    expect(change('smart', 'year', Plan.genius, Period.month), ReplacementMode.chargeFullPrice);
    // Within one subscription Google allows only these two.
    expect(change('smart', 'month', Plan.smart, Period.year), ReplacementMode.chargeFullPrice);
    expect(change('genius', 'year', Plan.genius, Period.month), ReplacementMode.withoutProration);
    for (final by in Period.values) {
      expect(change('genius', 'year', Plan.smart, by), ReplacementMode.deferred);
    }
  });

  test('products of both stores belong to their plan', () {
    expect(BillingService.planOf('nauta_smart'), Plan.smart);
    expect(BillingService.planOf('nauta_genius_yearly'), Plan.genius);
    for (final other in ['', 'nauta_basic', 'something_else', 'nauta']) {
      expect(BillingService.planOf(other), isNull);
    }
  });

  test('the saving is worked out from what the store asks, never made up', () {
    final b = BillingService()..offers.assignAll(Map.of(_prices));
    expect(b.savingOf(Plan.smart), 37);
    expect(b.savingOf(Plan.genius), 30);
    b.offers.remove((Plan.smart, Period.year));
    expect(b.savingOf(Plan.smart), isNull);
    b.offers[(Plan.genius, Period.year)] = const StoreOffer(price: r'$72.00', amount: 72);
    expect(b.savingOf(Plan.genius), isNull);
  });

  test('an old answer without a period still reads', () {
    final s = AccountState.fromJson({
      ..._paid('smart', 'month'),
      'entitlement': {'plan': 'smart', 'auto_renews': true},
    });
    expect((s.period, s.trial, s.nextPlan), (null, false, null));
  });

  late FakeCloud cloud;
  Future<void> start(WidgetTester t, {Locale locale = const Locale('en'), double scale = 1, bool store = true}) async {
    await t.runAsync(() => Get.find<SyncService>().init());
    if (store) Get.find<BillingService>().offers.assignAll(Map.of(_prices));
    await Harness.pump(t, const PlansView(), locale: locale, textScale: scale, size: const Size(360, 640));
  }

  Future<void> see(WidgetTester t, Finder f) async {
    for (var i = 0; i < 14 && f.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -220), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.ensureVisible(f.first);
    await t.pump();
  }

  Future<void> press(WidgetTester t, Finder f) async {
    await see(t, f);
    await t.tap(f.first);
    await Harness.settle(t);
  }

  Future<void> top(WidgetTester t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, 4000), warnIfMissed: false);
    await Harness.settle(t);
  }

  FakeCloud signedOut() => cloud = FakeCloud();
  FakeCloud signedIn() => cloud = FakeCloud(signedInAs: 'mona@example.com');
  FakeCloud having(Map<String, dynamic> state) => cloud = FakeCloud(signedInAs: 'mona@example.com', state: state);

  appTest('monthly and yearly prices can be compared before signing in', (t) async {
    await start(t);
    expect(find.text('Paying yearly costs up to 37% less than 12 monthly payments.'), findsOneWidget);
    await see(t, find.text(r'$4.00 a month'));
    await see(t, find.text(r'$6.00 a month'));
    expect(find.textContaining('a year'), findsNothing);
    await see(t, find.textContaining('Renews every month'));
    await top(t);
    await press(t, find.text('Yearly'));
    await see(t, find.text(r'$30.00 a year'));
    expect(find.textContaining('37% less than 12 monthly'), findsWidgets);
    await see(t, find.text(r'$50.00 a year'));
    expect(find.textContaining('30% less than 12 monthly'), findsOneWidget);
    expect(find.textContaining('a month'), findsNothing);
    expect(find.text('Create an account to choose it'), findsWidgets);
    await see(t, find.textContaining('Renews every year'));
  }, cloud: signedOut);

  appTest('without the store no price is claimed', (t) async {
    await start(t, store: false);
    await see(t, find.textContaining("Google Play hasn't given a price"));
    for (var i = 0; i < 6; i++) {
      expect(find.textContaining(r'$'), findsNothing);
      await t.drag(find.byType(ListView).first, const Offset(0, -300), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
  }, cloud: signedIn);

  appTest('someone paying yearly opens on yearly and sees what each change means', (t) async {
    await start(t);
    expect(find.textContaining('Paid yearly. Renews on March 14, 2099'), findsOneWidget);
    await see(t, find.text('Manage in Google Play'));
    expect(find.text(r'$30.00 a year'), findsOneWidget);
    await see(t, find.textContaining('You pay only the difference today'));
    await see(t, find.text('Switch to Genius'));
    await top(t);
    await press(t, find.text('Monthly'));
    await see(t, find.text('Pay monthly instead'));
    expect(find.textContaining("The time you've paid for goes on until March 14, 2099"), findsOneWidget);
    await see(t, find.textContaining('You pay the full price today'));
  }, cloud: () => having(_paid('smart', 'year')));

  appTest('a smaller plan that waits is shown with its day', (t) async {
    await start(t);
    expect(find.text('Genius until March 14, 2099, then Smart.'), findsOneWidget);
    await see(t, find.text('Starts on March 14, 2099'));
  }, cloud: () => having(_paid('genius', 'month', next: 'smart')));

  for (final (renews, words) in [(true, 'renews at the normal price'), (false, "you won't be charged")]) {
    appTest('free time from a code says what comes after it (renews: $renews)', (t) async {
      await start(t);
      expect(find.textContaining(words), findsOneWidget);
      expect(find.textContaining('Free until March 14, 2099'), findsOneWidget);
    }, cloud: () => having(_paid('smart', 'month', trial: true, renews: renews)));
  }

  appTest('a promo code can be found without an account', (t) async {
    await start(t);
    await see(t, find.text('Have a promo code?'));
    await press(t, find.text('Use'));
    expect(find.text('Enter a code first.'), findsOneWidget);
  }, cloud: signedOut);

  appTest('a promo code leads to Google Play and gives nothing by itself', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    await start(t);
    await see(t, find.byType(TextField));
    await t.enterText(find.byType(TextField), ' welcome 2027 ');
    await press(t, find.text('Use'));
    expect(copied, 'WELCOME2027');
    expect(find.text('Use your code in Google Play'), findsOneWidget);
    expect(find.textContaining(r'renews at $4.00 a month'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Genius')));
    await Harness.settle(t);
    expect(find.textContaining(r'renews at $6.00 a month'), findsOneWidget);
    expect(PlanService.to.plan.value, Plan.basic);
    expect(cloud.saved, isEmpty);
  }, cloud: signedIn);

  appTest('someone with a plan is told a code is for a first subscription', (t) async {
    await start(t);
    await see(t, find.byType(TextField));
    await t.enterText(find.byType(TextField), 'WELCOME2027');
    await press(t, find.text('Use'));
    expect(find.textContaining('only for a first subscription'), findsOneWidget);
  }, cloud: () => having(_paid('smart', 'month')));

  for (final lang in ['en', 'ar']) {
    for (final (name, state) in [
      ('yearly', _paid('smart', 'year')),
      ('change waiting', _paid('genius', 'year', next: 'smart')),
      ('free time', _paid('genius', 'month', trial: true)),
    ]) {
      appTest('plans and the code steps fit a small phone with large text: $name ($lang)', (t) async {
        await start(t, locale: Locale(lang), scale: 1.3);
        for (var i = 0; i < 9; i++) {
          expect(t.takeException(), isNull);
          await t.drag(find.byType(ListView).first, const Offset(0, -350), warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 80));
        }
      }, cloud: () => having(state));
    }
    appTest('the code steps fit a small phone with large text ($lang)', (t) async {
      await start(t, locale: Locale(lang), scale: 1.3);
      await see(t, find.byType(TextField));
      await t.enterText(find.byType(TextField), 'WELCOME2027');
      await press(t, find.text(lang == 'en' ? 'Use' : 'استخدم'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(t.takeException(), isNull);
    }, cloud: signedIn);
  }
}
