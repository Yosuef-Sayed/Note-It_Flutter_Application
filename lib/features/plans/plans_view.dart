import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;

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
            if (signedIn) ...[const UsageCard(link: false), const SizedBox(height: Gap.xl)],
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

  static List<String> _points(Plan p) => [
    if (p == Plan.basic) 'plan_basic_1'.tr,
    p.textBytes == null ? 'plan_text_unlimited'.tr : 'plan_text_space'.trWith({'size': Fmt.bytes(p.textBytes!)}),
    'plan_file_space'.trWith({'size': Fmt.bytes(p.mediaBytes)}),
    for (final n in [2, 3]) 'plan_${p.name}_$n'.tr,
  ];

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
        Text('plan_intro_price'.tr, style: context.text.bodySmall),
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

/// Asked when a code works for more than one plan. It can only be used once.
class _WhichPlan extends StatelessWidget {
  const _WhichPlan({required this.plans, required this.days});
  final List<Plan> plans;
  final int? days;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('code_promo_which'.tr, style: context.text.titleLarge),
        const SizedBox(height: Gap.sm),
        Text(
          days == null ? 'code_promo_once'.tr : 'code_promo_which_body'.trCount(days!),
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        for (final p in plans)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: MarginCard(
              onTap: () => Get.back(result: p),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('plan_${p.name}'.tr, style: context.text.titleMedium),
                  Text(
                    [
                      p.textBytes == null
                          ? 'plan_text_unlimited'.tr
                          : 'plan_text_space'.trWith({'size': Fmt.bytes(p.textBytes!)}),
                      'plan_file_space'.trWith({'size': Fmt.bytes(p.mediaBytes)}),
                    ].join('\n'),
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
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
      var r = await sync.api.redeem(code);
      if (r['kind'] == 'choose') {
        final wanted = await Dialogs.sheet<Plan>(
          _WhichPlan(plans: [for (final p in r['plans'] as List) Plan.parse(p)], days: (r['days'] as num?)?.toInt()),
        );
        if (wanted == null) return;
        r = await sync.api.redeem(code, plan: wanted.name);
      }
      final plan = Plan.parse(r['plan']);
      final name = 'plan_${plan.name}'.tr;
      if (r['error'] case final String e) {
        _error = 'code_promo_$e'.tr;
      } else if (r['balance_cents'] == 0) {
        // Nothing to pay, so nothing to do with the store: the server has
        // given the plan already.
        await sync.refreshPlan();
        _text.clear();
        final until = DateTime.tryParse('${r['until']}')?.toLocal() ?? DateTime.now();
        await Dialogs.confirm(
          title: 'code_promo_free'.trWith({'plan': name}),
          message: 'code_promo_free_body'.trWith({
            'plan': name,
            'date': DateFormat.yMMMMd(Get.locale?.languageCode).format(until),
          }),
          confirmLabel: 'done'.tr,
          cancel: false,
        );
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
