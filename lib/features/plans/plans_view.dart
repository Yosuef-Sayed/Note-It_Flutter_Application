import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show ReplacementMode;
import 'package:intl/intl.dart' show DateFormat;

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../routes/app_routes.dart';
import '../synchronization/sync_service.dart';
import 'account_state.dart';
import 'billing_service.dart';
import 'plan.dart';
import 'plan_service.dart';
import 'usage_card.dart';

/// The three plans, what each adds and costs by the month or the year, and a
/// place for a promo code.
class PlansView extends StatefulWidget {
  const PlansView({super.key});
  @override
  State<PlansView> createState() => _PlansViewState();
}

class _PlansViewState extends State<PlansView> {
  final _billing = Get.find<BillingService>(), _sync = Get.find<SyncService>();

  /// Chosen here. Until then it follows how the plan is paid now.
  Period? _chosen;

  @override
  void initState() {
    super.initState();
    unawaited(_billing.load().catchError((Object _) {}));
    if (_sync.signedIn) unawaited(_sync.refreshPlan().catchError((Object _) {}));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('plans'.tr)),
      body: Obx(() {
        final s = PlanService.to.state.value, signedIn = _sync.signedIn, onSale = _billing.offers.isNotEmpty;
        final period = _chosen ?? s.period ?? Period.month;
        final saving = [for (final p in Plan.values) ?_billing.savingOf(p)];
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.xxxl),
          children: [
            HighlightTitle('plans_title'.tr),
            const SizedBox(height: Gap.sm),
            Text('plans_body'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
            const SizedBox(height: Gap.xl),
            if (signedIn) ...[const UsageCard(link: false), const SizedBox(height: Gap.xl)],
            InkSegmented<Period>(
              value: period,
              options: [for (final p in Period.values) Option(p, 'pay_${p.name}'.tr)],
              onChanged: (p) => setState(() => _chosen = p),
            ),
            const SizedBox(height: Gap.sm),
            Text(
              saving.isEmpty
                  ? 'pay_same_plan'.tr
                  : 'pay_year_saves'.trWith({'percent': Fmt.number(saving.reduce(math.max))}),
              style: context.text.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Gap.lg),
            for (final p in Plan.values) ...[
              _PlanCard(plan: p, period: period, state: s, signedIn: signedIn),
              const SizedBox(height: Gap.md),
            ],
            if (_billing.awaitingPayment.value)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Text('plans_awaiting'.tr, style: context.text.bodyMedium),
              ),
            if (_sync.configured && BillingService.onGooglePlay) ...[
              const SizedBox(height: Gap.md),
              const _PromoCard(),
              const SizedBox(height: Gap.md),
            ],
            if (signedIn && onSale)
              TextButton(
                onPressed: _billing.buying.value != null ? null : _billing.restore,
                child: Text('plans_restore'.tr),
              ),
            if (onSale) ...[
              const SizedBox(height: Gap.sm),
              Text('plans_terms_${period.name}'.tr, style: context.text.bodySmall, textAlign: TextAlign.center),
            ],
          ],
        );
      }),
    );
  }
}

String _dateOf(DateTime? d) => d == null ? '' : DateFormat.yMMMMd(Get.locale?.languageCode).format(d.toLocal());

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.period, required this.state, required this.signedIn});
  final Plan plan;
  final Period period;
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
    final offer = billing.offers[(plan, period)];
    final mine = signedIn && state.plan == plan, paid = signedIn && state.isPaid && state.source == 'google_play';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (offer != null) _Price(offer: offer, period: period, saving: billing.savingOf(plan)),
        if (mine && (offer == null || state.period == null || state.period == period)) ...[
          if (paid) OutlinedButton(onPressed: BillingService.manage, child: Text('plan_manage'.tr)),
        ] else if (offer == null)
          Text(
            (BillingService.onGooglePlay && billing.offers.isEmpty ? 'plans_no_price' : 'plans_not_on_sale').tr,
            style: context.text.bodySmall,
          )
        else if (!signedIn)
          FilledButton(
            onPressed: () => Get.toNamed(Routes.account, arguments: 'signup'),
            child: Text('plans_sign_in_first'.tr),
          )
        else if (state.nextPlan == plan && state.nextPlan != state.plan)
          Text('plan_starts'.trWith({'date': _dateOf(state.expiresAt)}), style: context.text.bodyMedium)
        else ...[
          if (paid) ...[Text(_change(), style: context.text.bodySmall), const SizedBox(height: Gap.sm)],
          FilledButton(
            onPressed: billing.buying.value != null ? null : () => billing.buy(plan, period),
            child: billing.buying.value == plan
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(
                    mine
                        ? 'pay_switch_${period.name}'.tr
                        : (paid ? 'plan_switch' : 'plan_choose').trWith({'plan': 'plan_${plan.name}'.tr}),
                  ),
          ),
        ],
      ],
    );
  }

  /// What a change means for the time already paid for, before Google asks.
  String _change() => switch (BillingService.changeFrom(state, plan, period)) {
    ReplacementMode.chargeProratedPrice => 'change_difference',
    ReplacementMode.deferred => 'change_later',
    ReplacementMode.withoutProration => 'change_after_year',
    _ => 'change_full',
  }.trWith({'plan': 'plan_${state.plan.name}'.tr, 'date': _dateOf(state.expiresAt)});
}

/// What is charged, how often, and that it is the price of the launch.
class _Price extends StatelessWidget {
  const _Price({required this.offer, required this.period, required this.saving});
  final StoreOffer offer;
  final Period period;
  final int? saving;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('plan_price_${period.name}'.trWith({'price': offer.price}), style: context.text.titleLarge),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(color: t.accent),
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Text('plan_launch_price'.tr, style: context.text.labelSmall?.copyWith(color: t.accent)),
              ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          Text(
            [
              if (period == Period.month)
                'plan_charged_month'.tr
              else if (saving == null)
                'plan_charged_year'.tr
              else
                'plan_charged_year_saves'.trWith({'percent': Fmt.number(saving!)}),
              'plan_launch_note'.tr,
            ].join(' '),
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Google keeps the promo codes and checks them, in its own payment sheet.
/// This leads there with the code ready to paste.
class _PromoCard extends StatefulWidget {
  const _PromoCard();
  @override
  State<_PromoCard> createState() => _PromoCardState();
}

class _PromoCardState extends State<_PromoCard> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    final code = _text.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
    final billing = Get.find<BillingService>();
    if (code.isEmpty) return setState(() => _error = 'code_promo_required'.tr);
    if (!Get.find<SyncService>().signedIn) {
      setState(() => _error = 'code_promo_sign_in'.tr);
      await Get.toNamed(Routes.account, arguments: 'signup');
      return;
    }
    if (PlanService.to.state.value.isPaid) return setState(() => _error = 'code_promo_have_plan'.tr);
    if (billing.offers.isEmpty) return setState(() => _error = 'plans_no_price'.tr);
    setState(() => _error = null);
    await Clipboard.setData(ClipboardData(text: code));
    final plan = await Dialogs.sheet<Plan>(_PromoSteps(code: code));
    if (plan != null) await billing.buy(plan, Period.month);
  }

  @override
  Widget build(BuildContext context) => MarginCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('code_promo'.tr, style: context.text.titleMedium),
        const SizedBox(height: Gap.xs),
        Text('code_promo_desc'.tr, style: context.text.bodySmall),
        const SizedBox(height: Gap.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                textCapitalization: TextCapitalization.characters,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: 'code_promo_label'.tr,
                  counterText: '',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onSubmitted: (_) => _use(),
              ),
            ),
            const SizedBox(width: Gap.sm),
            Padding(
              padding: const EdgeInsets.only(top: Gap.xs),
              child: FilledButton.tonal(onPressed: _use, child: Text('code_promo_use'.tr)),
            ),
          ],
        ),
      ],
    ),
  );
}

/// How a code is used, before Google's sheet covers the app.
class _PromoSteps extends StatefulWidget {
  const _PromoSteps({required this.code});
  final String code;
  @override
  State<_PromoSteps> createState() => _PromoStepsState();
}

class _PromoStepsState extends State<_PromoSteps> {
  Plan _plan = Plan.smart;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final price = Get.find<BillingService>().offers[(_plan, Period.month)]?.price;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('code_promo_steps'.tr, style: context.text.titleLarge),
          const SizedBox(height: Gap.md),
          Container(
            padding: const EdgeInsets.all(Gap.md),
            decoration: BoxDecoration(color: t.sunken, borderRadius: Radii.card),
            child: Row(
              children: [
                Expanded(
                  child: Text(widget.code, textDirection: TextDirection.ltr, style: context.text.titleMedium),
                ),
                const SizedBox(width: Gap.sm),
                Icon(Icons.check_rounded, size: 18, color: t.accent),
                const SizedBox(width: Gap.xs),
                Text('copied'.tr, style: context.text.labelMedium),
              ],
            ),
          ),
          const SizedBox(height: Gap.lg),
          Text('code_promo_which'.tr, style: context.text.titleSmall),
          const SizedBox(height: Gap.sm),
          InkSegmented<Plan>(
            value: _plan,
            options: [for (final p in Plan.values.skip(1)) Option(p, 'plan_${p.name}'.tr)],
            onChanged: (p) => setState(() => _plan = p),
          ),
          const SizedBox(height: Gap.lg),
          for (final n in [1, 2, 3])
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: t.accentSoft,
                    child: Text(Fmt.number(n), style: context.text.labelMedium?.copyWith(color: t.accent)),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(child: Text('code_promo_step_$n'.tr, style: context.text.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: Gap.sm),
          Text(
            [
              if (price != null) 'code_promo_after'.trWith({'price': price}),
              'code_promo_who'.tr,
            ].join(' '),
            style: context.text.bodySmall,
          ),
          const SizedBox(height: Gap.lg),
          FilledButton(
            onPressed: price == null ? null : () => Get.back(result: _plan),
            child: Text('code_promo_open'.tr),
          ),
          TextButton(
            onPressed: () {
              Get.back<void>();
              BillingService.redeemInStore(widget.code);
            },
            child: Text('code_promo_single'.tr),
          ),
        ],
      ),
    );
  }
}
