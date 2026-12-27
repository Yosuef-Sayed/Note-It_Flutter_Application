import 'dart:async';
import 'dart:io';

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
import 'plan.dart';
import 'plan_service.dart';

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

  static String productOf(Plan p) => 'noteit_${p.name}';
  static Plan? planOf(String product) =>
      Plan.values.firstWhereOrNull((p) => p != Plan.basic && productOf(p) == product);

  final available = false.obs;

  /// The normal monthly offer of each paid plan, with the store's price.
  final offers = <Plan, ProductDetails>{}.obs;

  /// The plan a purchase is under way for.
  final buying = Rxn<Plan>();

  /// Waiting for a payment that is made outside the app, e.g. cash at a shop.
  final awaitingPayment = false.obs;

  List<ProductDetails> _all = const [];
  StreamSubscription<List<PurchaseDetails>>? _sub;
  StreamSubscription<String?>? _userSub;
  Timer? _settle;

  SyncService get _sync => Get.find<SyncService>();
  static bool get _android => !kIsWeb && Platform.isAndroid;

  Future<BillingService> init() async {
    if (!_sync.configured || !(_android || _appleReady)) return this;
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
    final r = await InAppPurchase.instance.queryProductDetails({productOf(Plan.smart), productOf(Plan.genius)});
    _all = r.productDetails;
    offers.assignAll({
      for (final d in _all)
        if (planOf(d.id) case final p? when _offerOf(d)?.offerId == null) p: d,
    });
    available.value = offers.isNotEmpty;
  }

  static SubscriptionOfferDetailsWrapper? _offerOf(ProductDetails d) =>
      d is GooglePlayProductDetails && d.subscriptionIndex != null
      ? d.productDetails.subscriptionOfferDetails![d.subscriptionIndex!]
      : null;

  /// Google calls each price of a plan an offer; a code unlocks the one with
  /// its tag.
  ProductDetails? discounted(Plan p, String tag) =>
      _all.firstWhereOrNull((d) => planOf(d.id) == p && (_offerOf(d)?.offerTags.contains(tag) ?? false));

  Future<void> buy(Plan plan, {String? offerTag}) async {
    final product = offerTag == null ? offers[plan] : discounted(plan, offerTag);
    final user = _sync.api.user;
    if (product == null || user == null) return Toast.show('plans_not_on_sale'.tr);
    buying.value = plan;
    try {
      final PurchaseParam param;
      if (_android) {
        final now = await _current();
        final before = now == null ? null : planOf(now.productID);
        if (before == plan) {
          // Paid already, e.g. on a phone that was reset: only needs checking.
          await _onPurchases([now!]);
          return;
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
                  // Up: pay the difference now. Down: what was paid for
                  // turns into a longer time on the smaller plan.
                  replacementMode: plan.index > before!.index
                      ? ReplacementMode.chargeProratedPrice
                      : ReplacementMode.withTimeProration,
                ),
        );
      } else {
        param = PurchaseParam(productDetails: product, applicationUserName: user.id);
      }
      if (!await InAppPurchase.instance.buyNonConsumable(purchaseParam: param)) buying.value = null;
    } catch (_) {
      buying.value = null;
      Toast.show('plans_buy_failed'.tr);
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
    buying.value = Plan.smart;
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
      final plan = planOf(p.productID);
      if (plan == null) continue;
      switch (p.status) {
        case PurchaseStatus.pending:
          awaitingPayment.value = true;
          buying.value = null;
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          awaitingPayment.value = false;
          await _confirm(p, plan);
          buying.value = null;
        case PurchaseStatus.error:
          buying.value = null;
          Toast.show('plans_buy_failed'.tr);
        case PurchaseStatus.canceled:
          buying.value = null;
      }
    }
  }

  Future<void> _confirm(PurchaseDetails p, Plan plan, {bool quiet = false}) async {
    if (_sync.api.user == null) return; // Looked at again after signing in.
    try {
      final r = await _sync.api.checkPurchase({
        'platform': _android ? 'android' : 'ios',
        'token': p.verificationData.serverVerificationData,
      });
      if (r['error'] case final String error) {
        // Restoring quietly finds purchases of other accounts too.
        if (!quiet && (p.status == PurchaseStatus.purchased || buying.value != null)) {
          Toast.show(
            (error == 'other_account' ? 'plans_other_account' : 'plans_check_failed').tr,
            kind: ToastKind.error,
          );
        }
        return;
      }
      if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
      final before = PlanService.to.plan.value;
      await _sync.refreshPlan();
      if (PlanService.to.plan.value != before) {
        Toast.show('plans_welcome'.trWith({'plan': 'plan_${plan.name}'.tr}));
        unawaited(_sync.syncNow());
      }
    } catch (_) {
      // Paid, but the server can't be reached. Tried again until it can.
      if (!quiet) Toast.show('plans_check_later'.tr, kind: ToastKind.error);
      _settle?.cancel();
      _settle = Timer(const Duration(minutes: 1), () => _confirm(p, plan, quiet: true));
    }
  }

  /// After signing in: a subscription on this phone the server hasn't heard
  /// of, e.g. because the app was closed right after paying. Says nothing
  /// unless it finds one.
  Future<void> settle() async {
    if (!_android || _sub == null || _sync.api.user == null) return;
    try {
      await _sync.refreshPlan(ifOlderThan: const Duration(minutes: 1));
      if (PlanService.to.plan.value != Plan.basic) return;
      final now = await _current();
      if (now != null) await _confirm(now, planOf(now.productID)!, quiet: true);
    } catch (_) {
      // The store isn't there; the plans screen offers to restore.
    }
  }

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
