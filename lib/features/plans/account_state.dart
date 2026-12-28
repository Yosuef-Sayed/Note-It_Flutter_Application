import 'plan.dart';

/// What the server says about an account: its plan and how much of it is
/// used. Kept on the device so the app knows it offline.
class AccountState {
  const AccountState({
    this.plan = Plan.basic,
    this.textUsed = 0,
    this.textLimit = _unknown,
    this.mediaUsed = 0,
    this.mediaLimit = 0,
    this.maxFile = 0,
    this.source,
    this.status,
    this.autoRenews = false,
    this.expiresAt,
    this.lastPlan,
    this.period,
    this.trial = false,
    this.nextPlan,
  });

  final Plan plan;
  final int textUsed, mediaUsed, mediaLimit, maxFile;

  /// Null when the plan has no limit.
  final int? textLimit;
  static const _unknown = 0;

  /// Of the subscription that decides the plan, or of the last one there was.
  final String? source, status;
  final bool autoRenews;
  final DateTime? expiresAt;
  final Plan? lastPlan;

  /// How it is paid; null when the store hasn't said.
  final Period? period;

  /// Free for now, because of a promo code.
  final bool trial;

  /// The smaller plan that was chosen to follow this one.
  final Plan? nextPlan;

  bool get isPaid => plan != Plan.basic;

  /// The server has said how much room there is.
  bool get isKnown => textLimit != _unknown;

  /// Whether this has more room than [other].
  bool roomierThan(AccountState other) =>
      mediaLimit > other.mediaLimit ||
      (other.textLimit != null && (textLimit == null || textLimit! > other.textLimit!));

  /// A payment didn't go through; the plan goes on for now.
  bool get inGrace => isPaid && status == 'grace';

  /// Payment failed for good or was paused, or the plan has run out.
  bool get lapsed => !isPaid && lastPlan != null && lastPlan != Plan.basic;

  static const empty = AccountState();

  factory AccountState.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    final e = j['entitlement'] is Map ? j['entitlement'] as Map : const {};
    return AccountState(
      plan: Plan.parse(j['plan']),
      textUsed: n('text_used'),
      textLimit: j.containsKey('text_limit') ? (j['text_limit'] as num?)?.toInt() : _unknown,
      mediaUsed: n('media_used'),
      mediaLimit: n('media_limit'),
      maxFile: n('max_file'),
      source: e['source'] as String?,
      status: e['status'] as String?,
      autoRenews: e['auto_renews'] == true,
      expiresAt: DateTime.tryParse('${e['expires_at']}')?.toUtc(),
      lastPlan: e['plan'] == null ? null : Plan.parse(e['plan']),
      period: Period.parse(e['period']),
      trial: e['trial'] == true,
      nextPlan: e['next_plan'] == null ? null : Plan.parse(e['next_plan']),
    );
  }

  /// The plan at [now] when the server can't be asked. A subscription that
  /// renews gets a few days, in case it did and this phone hasn't heard.
  Plan planAt(DateTime now) {
    final end = expiresAt;
    if (!isPaid || end == null) return plan;
    return now.isBefore(autoRenews ? end.add(const Duration(days: 3)) : end) ? plan : Plan.basic;
  }
}
