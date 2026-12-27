import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../synchronization/cloud_api.dart';
import '../synchronization/sync_service.dart';
import 'account_state.dart';
import 'billing_service.dart';
import 'plan.dart';
import 'plan_service.dart';
import 'usage_card.dart';

/// The three plans side by side, what each adds, and a place for a code.
class PlansView extends StatefulWidget {
  const PlansView({super.key});
  @override
  State<PlansView> createState() => _PlansViewState();
}

class _PlansViewState extends State<PlansView> {
  final _billing = Get.find<BillingService>(), _sync = Get.find<SyncService>();

  @override
  void initState() {
    super.initState();
    unawaited(_billing.load());
    if (_sync.signedIn) unawaited(_sync.refreshPlan().catchError((Object _) {}));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('plans'.tr)),
      body: Obx(() {
        final s = PlanService.to.state.value, signedIn = _sync.signedIn;
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.xxxl),
          children: [
            HighlightTitle('plans_title'.tr),
            const SizedBox(height: Gap.sm),
            Text('plans_body'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
            const SizedBox(height: Gap.xl),
            if (signedIn && (s.isPaid || s.lapsed)) ...[const UsageCard(link: false), const SizedBox(height: Gap.xl)],
            for (final p in Plan.values) ...[
              _PlanCard(plan: p, state: s, signedIn: signedIn),
              const SizedBox(height: Gap.md),
            ],
            if (_billing.awaitingPayment.value)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Text('plans_awaiting'.tr, style: context.text.bodyMedium),
              ),
            if (_sync.configured) ...[
              const SizedBox(height: Gap.md),
              if (signedIn) const _CodeField(),
              if (signedIn && _billing.available.value)
                TextButton(
                  onPressed: _billing.buying.value != null ? null : _billing.restore,
                  child: Text('plans_restore'.tr),
                ),
            ],
            if (_billing.available.value) ...[
              const SizedBox(height: Gap.sm),
              Text('plans_terms'.tr, style: context.text.bodySmall, textAlign: TextAlign.center),
            ],
          ],
        );
      }),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.state, required this.signedIn});
  final Plan plan;
  final AccountState state;
  final bool signedIn;

  static List<String> _points(Plan p) => switch (p) {
    Plan.basic => [
      'plan_basic_1'.tr,
      'plan_text_space'.trWith({'size': Fmt.bytes(p.textBytes)}),
      'plan_basic_2'.tr,
      'plan_basic_3'.tr,
    ],
    Plan.smart => [
      'plan_smart_1'.trWith({'size': Fmt.bytes(p.mediaBytes), 'file': Fmt.bytes(p.maxFileBytes)}),
      'plan_text_space'.trWith({'size': Fmt.bytes(p.textBytes)}),
      'plan_smart_2'.tr,
      'plan_smart_3'.tr,
    ],
    Plan.genius => [
      'plan_genius_1'.trWith({'size': Fmt.bytes(p.mediaBytes), 'file': Fmt.bytes(p.maxFileBytes)}),
      'plan_text_space'.trWith({'size': Fmt.bytes(p.textBytes)}),
      'plan_genius_2'.tr,
      'plan_genius_3'.tr,
    ],
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, billing = Get.find<BillingService>();
    final mine = signedIn && state.plan == plan, best = plan == Plan.genius;
    return AnimatedContainer(
      duration: Motion.medium,
      padding: const EdgeInsets.all(Gap.xl),
      decoration: BoxDecoration(
        color: best ? t.accentSoft : t.raised,
        borderRadius: Radii.card,
        border: Border.all(color: mine ? t.accent : t.line, width: mine ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('plan_${plan.name}'.tr, style: context.text.titleLarge)),
              if (mine)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
                  decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(Radii.pill)),
                  child: Text(
                    'plan_current'.tr,
                    style: context.text.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onPrimary),
                  ),
                ),
            ],
          ),
          Text('plan_${plan.name}_line'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
          const SizedBox(height: Gap.md),
          for (final p in _points(plan))
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_rounded, size: 18, color: t.accent),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: Text(p, style: context.text.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: Gap.sm),
          _action(context, billing),
        ],
      ),
    );
  }

  Widget _action(BuildContext context, BillingService billing) {
    if (plan == Plan.basic) return Text('plan_free'.tr, style: context.text.titleMedium);
    if (signedIn && state.plan == plan) {
      return state.source == 'google_play'
          ? OutlinedButton(onPressed: BillingService.manage, child: Text('plan_manage'.tr))
          : const SizedBox.shrink();
    }
    final offer = billing.offers[plan];
    final price = offer?.price ?? '\u2066\$${plan.monthlyUsd}\u2069';
    final busy = billing.buying.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('plan_monthly'.trWith({'price': price}), style: context.text.titleMedium),
        const SizedBox(height: Gap.sm),
        if (offer == null)
          Text('plans_not_on_sale'.tr, style: context.text.bodySmall)
        else if (!signedIn)
          FilledButton(
            onPressed: () => Get.toNamed(Routes.account, arguments: 'signup'),
            child: Text('plans_sign_in_first'.tr),
          )
        else
          FilledButton(
            onPressed: busy != null ? null : () => billing.buy(plan),
            child: busy == plan
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(
                    (state.source == 'google_play' && state.isPaid ? 'plan_switch' : 'plan_choose').trWith({
                      'plan': 'plan_${plan.name}'.tr,
                    }),
                  ),
          ),
      ],
    );
  }
}

/// Free time or a discount. The server decides what a code is worth.
class _CodeField extends StatefulWidget {
  const _CodeField();
  @override
  State<_CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<_CodeField> {
  final _text = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    final code = _text.text.trim();
    if (code.isEmpty) return setState(() => _error = 'code_promo_required'.tr);
    setState(() {
      _busy = true;
      _error = null;
    });
    final sync = Get.find<SyncService>(), billing = Get.find<BillingService>();
    try {
      final r = await sync.api.redeem(code);
      final plan = Plan.parse(r['plan']);
      final name = 'plan_${plan.name}'.tr;
      if (r['error'] case final String e) {
        _error = 'code_promo_$e'.tr;
      } else if (r['kind'] == 'free') {
        await sync.refreshPlan();
        _text.clear();
        Toast.success('code_promo_free'.trWith({'plan': name}));
        unawaited(sync.syncNow());
      } else if (billing.discounted(plan, '${r['offer_tag']}') == null) {
        _error = 'code_promo_not_here'.tr;
      } else if (await Dialogs.confirm(
        title: 'code_promo_discount'.tr,
        message: 'code_promo_discount_body'.trWith({
          'plan': name,
          'price': billing.discounted(plan, '${r['offer_tag']}')!.price,
        }),
        confirmLabel: 'continue'.tr,
      )) {
        await billing.buy(plan, offerTag: '${r['offer_tag']}');
      }
    } catch (e) {
      _error = (sync.api.problem(e) == CloudProblem.offline ? 'sync_offline_now' : 'something_wrong').tr;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: TextField(
          controller: _text,
          textCapitalization: TextCapitalization.characters,
          textDirection: TextDirection.ltr,
          autocorrect: false,
          maxLength: 40,
          decoration: InputDecoration(labelText: 'code_promo'.tr, counterText: '', errorText: _error, errorMaxLines: 3),
          onSubmitted: (_) => _redeem(),
        ),
      ),
      const SizedBox(width: Gap.sm),
      Padding(
        padding: const EdgeInsets.only(top: Gap.xs),
        child: FilledButton.tonal(onPressed: _busy ? null : _redeem, child: Text('code_promo_use'.tr)),
      ),
    ],
  );
}
