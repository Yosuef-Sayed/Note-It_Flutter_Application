import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import 'account_state.dart';
import 'billing_service.dart';
import 'plan.dart';
import 'plan_service.dart';

/// The plan of the account, how full it is, and what to do when something
/// about it needs attention.
class UsageCard extends StatelessWidget {
  const UsageCard({super.key, this.link = true});

  /// Whether tapping leads to the plans.
  final bool link;

  @override
  Widget build(BuildContext context) => Obx(() {
    final s = PlanService.to.state.value, t = context.tokens;
    final note = _note(s);
    return MarginCard(
      railColor: s.inGrace || s.lapsed ? t.warning : t.accent,
      onTap: link ? () => Get.toNamed(Routes.purchase) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('plan_${s.plan.name}'.tr, style: context.text.titleLarge)),
              if (link) Text('see_plans'.tr, style: context.text.labelLarge?.copyWith(color: t.accent)),
            ],
          ),
          if (note != null) ...[const SizedBox(height: Gap.xs), Text(note, style: context.text.bodySmall)],
          if (s.isKnown) ...[
            const SizedBox(height: Gap.md),
            _Meter(label: 'usage_text'.tr, used: s.textUsed, limit: s.textLimit),
            const SizedBox(height: Gap.md),
            _Meter(label: 'usage_files'.tr, used: s.mediaUsed, limit: s.mediaLimit),
            const SizedBox(height: Gap.sm),
            Text(
              (s.mediaUsed > s.mediaLimit || _over(s.textUsed, s.textLimit)
                      ? 'usage_over'
                      : s.mediaUsed > s.mediaLimit * 0.9 || _over(s.textUsed, s.textLimit, 0.9)
                      ? 'usage_nearly'
                      : 'usage_cloud_only')
                  .tr,
              style: context.text.bodySmall,
            ),
          ],
          if (s.inGrace)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: BillingService.manage, child: Text('plan_fix_payment'.tr)),
            ),
        ],
      ),
    );
  });

  static bool _over(int used, int? limit, [double share = 1]) => limit != null && used > limit * share;

  static String? _note(AccountState s) {
    final end = s.expiresAt;
    if (end == null) return null;
    final date = DateFormat.yMMMMd(Get.locale?.languageCode).format(end.toLocal());
    final key = s.lapsed
        ? (s.status == 'on_hold' ? 'plan_on_hold' : 'plan_ended')
        : s.inGrace
        ? 'plan_grace'
        : s.trial
        ? (s.autoRenews ? 'plan_trial_renews' : 'plan_trial_until')
        : s.nextPlan != null && s.nextPlan != s.plan
        ? 'plan_next'
        : !s.autoRenews
        ? 'plan_until'
        : s.period == null
        ? 'plan_renews'
        : 'plan_renews_${s.period!.name}';
    return key.trWith({
      'date': date,
      'plan': 'plan_${(s.lapsed ? s.lastPlan : s.plan)?.name ?? Plan.basic.name}'.tr,
      'next': 'plan_${(s.nextPlan ?? Plan.basic).name}'.tr,
    });
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.used, required this.limit});
  final String label;
  final int used;

  /// Null when there is none.
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, limit = this.limit;
    final share = limit == null ? 0.0 : (limit <= 0 ? 1.0 : (used / limit).clamp(0.0, 1.0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Gap.sm,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(label, style: context.text.bodyMedium),
            Text(
              limit == null
                  ? 'usage_unlimited'.trWith({'used': Fmt.bytes(used)})
                  : 'usage_of'.trWith({'used': Fmt.bytes(used), 'limit': Fmt.bytes(limit)}),
              style: context.text.bodySmall,
            ),
          ],
        ),
        if (limit != null) ...[
          const SizedBox(height: Gap.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 6,
              color: share > 0.9 ? t.warning : t.accent,
              backgroundColor: t.sunken,
            ),
          ),
        ],
      ],
    );
  }
}
