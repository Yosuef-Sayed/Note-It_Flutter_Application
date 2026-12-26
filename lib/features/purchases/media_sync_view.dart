import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../synchronization/sync_service.dart';

/// One-time, non-consumable "Media Sync" entitlement.
///
/// The client never decides it owns the entitlement: every purchase is sent
/// to the `verify-purchase` Edge Function, which validates it with Google
/// Play / the App Store and writes `public.entitlements` with the service
/// role. Storage policies check that table before any media upload or
/// download. The product id is build configuration; without it the screen
/// truthfully reports that the add-on is not on sale.
class EntitlementService extends GetxService {
  static const productId = String.fromEnvironment('MEDIA_SYNC_PRODUCT_ID');
  bool get productConfigured => productId.isNotEmpty;

  final owned = false.obs;
  final pending = false.obs;
  final product = Rxn<ProductDetails>();
  final storeAvailable = false.obs;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  Future<EntitlementService> init() async {
    if (!productConfigured) return this;
    storeAvailable.value = await InAppPurchase.instance.isAvailable();
    _sub = InAppPurchase.instance.purchaseStream.listen(_onPurchases, onError: (_) => pending.value = false);
    if (storeAvailable.value) {
      final r = await InAppPurchase.instance.queryProductDetails({productId});
      if (r.productDetails.isNotEmpty) product.value = r.productDetails.first;
    }
    await refreshFromServer();
    return this;
  }

  /// Source of truth: the server-side entitlement row (RLS: own row only).
  Future<void> refreshFromServer() async {
    final sync = Get.find<SyncService>();
    if (!sync.configured || Supabase.instance.client.auth.currentUser == null) {
      owned.value = false;
      return;
    }
    try {
      final rows = await Supabase.instance.client
          .from('entitlements')
          .select('product, active')
          .eq('product', 'media_sync')
          .eq('active', true)
          .limit(1);
      owned.value = rows.isNotEmpty;
    } catch (_) {
      // Keep the previous value when offline.
    }
  }

  Future<void> buy() async {
    final p = product.value;
    if (p == null) return;
    pending.value = true;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    await InAppPurchase.instance.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: p, applicationUserName: uid),
    );
  }

  Future<void> restore() async {
    pending.value = true;
    await InAppPurchase.instance.restorePurchases(applicationUserName: Supabase.instance.client.auth.currentUser?.id);
    // restorePurchases may emit nothing when there is nothing to restore.
    Future.delayed(const Duration(seconds: 8), () => pending.value = false);
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.productID != productId) continue;
      switch (p.status) {
        case PurchaseStatus.pending:
          pending.value = true;
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          final ok = await _verify(p);
          if (ok && p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
          if (!ok) Toast.show('media_sync_verify_failed'.tr);
          pending.value = false;
        case PurchaseStatus.error || PurchaseStatus.canceled:
          pending.value = false;
          if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
      }
    }
  }

  Future<bool> _verify(PurchaseDetails p) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'verify-purchase',
        body: {
          'platform': GetPlatform.isIOS ? 'ios' : 'android',
          'productId': p.productID,
          'verificationData': p.verificationData.serverVerificationData,
          'source': p.verificationData.source,
        },
      );
      await refreshFromServer();
      return res.status == 200 && owned.value;
    } catch (_) {
      return false;
    }
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }
}

class MediaSyncView extends StatelessWidget {
  const MediaSyncView({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Get.find<EntitlementService>();
    final sync = Get.find<SyncService>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('media_sync'.tr)),
      body: Obx(() {
        final email = sync.userEmail.value;
        Widget body;
        if (!e.productConfigured) {
          body = Text('media_sync_not_configured'.tr, textAlign: TextAlign.center);
        } else if (email == null) {
          body = Text('media_sync_needs_account'.tr, textAlign: TextAlign.center);
        } else if (e.owned.value) {
          body = MarginCard(
            railColor: t.success,
            child: Row(
              children: [
                Icon(Icons.verified_rounded, color: t.success),
                const SizedBox(width: Gap.md),
                Text('media_sync_owned'.tr),
              ],
            ),
          );
        } else if (!e.storeAvailable.value || e.product.value == null) {
          body = Text('media_sync_unavailable'.tr, textAlign: TextAlign.center);
        } else {
          body = Column(
            children: [
              FilledButton(
                onPressed: e.pending.value ? null : e.buy,
                child: e.pending.value
                    ? Text('media_sync_pending'.tr)
                    : Text('${'media_sync_buy'.tr} · ${e.product.value!.price}'),
              ),
              TextButton(onPressed: e.pending.value ? null : e.restore, child: Text('media_sync_restore'.tr)),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.all(Gap.xxl),
          children: [
            const Center(child: IllustrationView(Illustration.files, size: 140)),
            const SizedBox(height: Gap.lg),
            Text('media_sync'.tr, style: context.text.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: Gap.sm),
            Text(
              'media_sync_desc'.tr,
              style: context.text.bodyMedium?.copyWith(color: t.inkSoft),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Gap.xxl),
            body,
          ],
        );
      }),
    );
  }
}
