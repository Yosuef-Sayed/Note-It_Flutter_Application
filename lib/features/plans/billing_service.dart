import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/app_translations.dart';
import '../../core/widgets/common.dart';
import '../synchronization/cloud_api.dart';
import '../synchronization/sync_service.dart';
import 'account_state.dart';
import 'plan.dart';
import 'plan_service.dart';

/// What the store asks for a plan, paid by the month or by the year.
class StoreOffer {
  const StoreOffer({required this.price, required this.amount, this.product});

  /// As the store writes it, in the currency the person pays in.
  final String price;
  final double amount;
  final ProductDetails? product;
}

/// Sells the paid plans through Google Play.
///
/// Nothing here grants anything. Each purchase goes to the server, which
/// asks Google about it and writes down the plan; the app then reads its
/// plan like on any other device. Until the server has confirmed, a purchase
/// stays unacknowledged, and Google refunds it by itself after three days.
class BillingService extends GetxService {
  /// Buying on iPhone is prepared but switched off: it needs an Apple
  /// developer account and products in App Store Connect.
  static const _appleReady = bool.fromEnvironment('APPLE_PURCHASES');

  /// On Google Play a plan is one subscription that can be paid in two ways;
  /// the App Store has a product for each way.
  static Plan? planOf(String product) =>
      Plan.values.firstWhereOrNull((p) => p != Plan.basic && product.split('_').skip(1).firstOrNull == p.name);

  /// The normal price of each paid plan, by the month and by the year.
  final offers = <(Plan, Period), StoreOffer>{}.obs;

  /// The plan a purchase is under way for.
  final buying = Rxn<Plan>();

  /// Waiting for a payment that is made outside the app, e.g. cash at a shop.
  final awaitingPayment = false.obs;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  StreamSubscription<String?>? _userSub;
  Timer? _settle;

  SyncService get _sync => Get.find<SyncService>();
  static bool get onGooglePlay => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<BillingService> init() async {
    if (!_sync.configured || !(onGooglePlay || _appleReady)) return this;
    // Listening from the start: purchases finished while the app was closed
    // arrive here.
    _sub = InAppPurchase.instance.purchaseStream.listen(_onPurchases, onError: (_) => buying.value = null);
    _userSub = _sync.userEmail.listen((email) => email == null ? null : settle());
    await load();
    await settle();
    return this;
  }

  Future<void> load() async {
    if (_sub == null || offers.isNotEmpty) return;
    if (!await InAppPurchase.instance.isAvailable()) return;
    final r = await InAppPurchase.instance.queryProductDetails({
      for (final p in Plan.values.skip(1)) ...['nauta_${p.name}', if (!onGooglePlay) 'nauta_${p.name}_yearly'],
    });
    offers.assignAll({
      for (final d in r.productDetails)
        if ((planOf(d.id), _periodOf(d)) case (final p?, final period?))
          (p, period): StoreOffer(price: d.price, amount: d.rawPrice, product: d),
    });
  }

  /// Null for something that isn't a normal price, such as a special offer.
  static Period? _periodOf(ProductDetails d) {
    if (d is! GooglePlayProductDetails) return d.id.endsWith('_yearly') ? Period.year : Period.month;
    final o = _offerOf(d);
    return o == null || o.offerId != null ? null : Period.values.firstWhereOrNull((p) => p.basePlan == o.basePlanId);
  }

  static SubscriptionOfferDetailsWrapper? _offerOf(ProductDetails d) =>
      d is GooglePlayProductDetails && d.subscriptionIndex != null
      ? d.productDetails.subscriptionOfferDetails![d.subscriptionIndex!]
      : null;

  /// How much of 12 monthly payments one yearly payment saves, in percent.
  /// Worked out from the two prices the store asks, or null when it can't be.
  int? savingOf(Plan p) {
    final month = offers[(p, Period.month)]?.amount, year = offers[(p, Period.year)]?.amount;
    if (month == null || year == null || month <= 0 || year <= 0) return null;
    final saved = ((1 - year / (12 * month)) * 100).floor();
    return saved > 0 ? saved : null;
  }

  /// What happens to the time already paid for when a plan is changed.
  static ReplacementMode changeFrom(AccountState now, Plan plan, Period period) {
    if (plan == now.plan) {
      // To yearly: paid now, and what is left of the month comes on top.
      // To monthly: the paid year is used up first.
      return period == Period.year ? ReplacementMode.chargeFullPrice : ReplacementMode.withoutProration;
    }
    // Smaller: the bigger plan stays until the time paid for is over.
    if (plan.index < now.plan.index) return ReplacementMode.deferred;
    // Bigger: only the difference, which Google can work out when both are
    // paid equally often. Otherwise the full price, and the rest comes on top.
    return period == now.period ? ReplacementMode.chargeProratedPrice : ReplacementMode.chargeFullPrice;
  }

  Future<void> buy(Plan plan, Period period) async {
    final product = offers[(plan, period)]?.product, user = _sync.api.user;
    if (product == null || user == null) return Toast.show('plans_not_on_sale'.tr);
    buying.value = plan;
    var asked = false;
    try {
      final PurchaseParam param;
      if (onGooglePlay) {
        final now = await _current();
        if (now != null) {
          // Google knows what was bought but not how it is paid; the server
          // does. This also finds what was paid for on a phone that was reset.
          if (await _check(now) case final problem?) return _explain(problem);
          final s = PlanService.to.state.value;
          if (s.plan == plan && s.period == period) return;
        }
        param = GooglePlayPurchaseParam(
          productDetails: product,
          // Ties the purchase to the account; the server insists on it.
          applicationUserName: user.id,
          offerToken: _offerOf(product)?.offerIdToken,
          changeSubscriptionParam: now == null
              ? null
              : ChangeSubscriptionParam(
                  oldPurchaseDetails: now,
                  replacementMode: changeFrom(PlanService.to.state.value, plan, period),
                ),
        );
      } else {
        param = PurchaseParam(productDetails: product, applicationUserName: user.id);
      }
      asked = await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    } catch (_) {
      Toast.show('plans_buy_failed'.tr);
    } finally {
      // Otherwise the answer comes through [_onPurchases].
      if (!asked) buying.value = null;
    }
  }

  /// The subscription this Google account has now.
  Future<GooglePlayPurchaseDetails?> _current() async {
    final play = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final r = await play.queryPastPurchases();
    return r.pastPurchases.firstWhereOrNull((p) => planOf(p.productID) != null && p.status != PurchaseStatus.pending);
  }

  /// Looks for a subscription bought earlier, here or on another phone.
  Future<void> restore() async {
    buying.value = Plan.basic; // None in particular.
    try {
      final before = PlanService.to.plan.value;
      await InAppPurchase.instance.restorePurchases(applicationUserName: _sync.api.user?.id);
      // The store says nothing when there is nothing; the server may still
      // know of a subscription bought elsewhere.
      await Future<void>.delayed(const Duration(seconds: 3));
      await _sync.api.checkPurchase();
      await _sync.refreshPlan();
      final now = PlanService.to.plan.value;
      Toast.show(
        now == Plan.basic ? 'plans_nothing_found'.tr : 'plans_restored'.trWith({'plan': 'plan_${now.name}'.tr}),
      );
      if (now != before) unawaited(_sync.syncNow());
    } catch (e) {
      Toast.show(_sync.api.problem(e) == CloudProblem.offline ? 'sync_offline_now'.tr : 'something_wrong'.tr);
    } finally {
      buying.value = null;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      // Google's answer to a closed payment sheet, and to a change that waits
      // for the next payment, names no product.
      final known = planOf(p.productID) != null;
      if (!known && p.status == PurchaseStatus.purchased) {
        buying.value = null;
        await settle(always: true);
        continue;
      }
      switch (p.status) {
        case PurchaseStatus.pending:
          awaitingPayment.value = true;
          buying.value = null;
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          awaitingPayment.value = false;
          await _confirm(p);
          buying.value = null;
        case PurchaseStatus.error:
          buying.value = null;
          Toast.show('plans_buy_failed'.tr);
        case PurchaseStatus.canceled:
          buying.value = null;
      }
    }
  }

  /// Has the server look at a purchase. Null when it is this account's and
  /// its plan is on, otherwise what is in the way.
  Future<String?> _check(PurchaseDetails p) async {
    try {
      final r = await _sync.api.checkPurchase({
        'platform': onGooglePlay ? 'android' : 'ios',
        'token': p.verificationData.serverVerificationData,
      });
      if (r['error'] case final String error) return error;
      if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
      final before = PlanService.to.plan.value;
      await _sync.refreshPlan();
      final plan = PlanService.to.plan.value;
      if (plan != before) {
        Toast.show('plans_welcome'.trWith({'plan': 'plan_${plan.name}'.tr}));
        unawaited(_sync.syncNow());
      }
      return null;
    } catch (_) {
      return _unreachable;
    }
  }

  static const _unreachable = 'unreachable';

  static void _explain(String problem) => Toast.show(
    switch (problem) {
      'other_account' => 'plans_other_account',
      _unreachable => 'sync_offline_now',
      _ => 'plans_check_failed',
    }.tr,
    kind: ToastKind.error,
  );

  Future<void> _confirm(PurchaseDetails p, {bool quiet = false}) async {
    if (_sync.api.user == null) return; // Looked at again after signing in.
    final problem = await _check(p);
    if (problem == null) return;
    if (problem != _unreachable) {
      // Restoring quietly finds purchases of other accounts too.
      if (!quiet && (p.status == PurchaseStatus.purchased || buying.value != null)) _explain(problem);
      return;
    }
    // Paid, but the server can't be reached. Tried again until it can.
    if (!quiet) Toast.show('plans_check_later'.tr, kind: ToastKind.error);
    _settle?.cancel();
    _settle = Timer(const Duration(minutes: 1), () => _confirm(p, quiet: true));
  }

  /// After signing in and on coming back to the app: a subscription on this
  /// phone the server hasn't heard of, e.g. because the app was closed right
  /// after paying, or a code was used in the Play Store. Says nothing unless
  /// it finds one.
  Future<void> settle({bool always = false}) async {
    if (!onGooglePlay || _sub == null || _sync.api.user == null || buying.value != null) return;
    try {
      if (!always && PlanService.to.plan.value != Plan.basic) return;
      final now = await _current();
      if (now == null) return;
      if (!always) await _sync.refreshPlan(ifOlderThan: const Duration(minutes: 1));
      if (always || PlanService.to.plan.value == Plan.basic) await _confirm(now, quiet: true);
    } catch (_) {
      // The store isn't there; the plans screen offers to restore.
    }
  }

  /// The Play Store's own page for a code. Only knows single-use ones.
  static Future<void> redeemInStore(String code) =>
      launchUrl(Uri.https('play.google.com', '/redeem', {'code': code}), mode: LaunchMode.externalApplication);

  /// Cancelling and paying are Google's own screens.
  static Future<void> manage() => launchUrl(
    Uri.https('play.google.com', '/store/account/subscriptions', {'package': 'com.codejoint.noteit'}),
    mode: LaunchMode.externalApplication,
  );

  @override
  void onClose() {
    _sub?.cancel();
    _userSub?.cancel();
    _settle?.cancel();
    super.onClose();
  }
}
