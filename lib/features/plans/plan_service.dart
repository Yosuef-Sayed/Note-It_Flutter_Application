import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/database/app_database.dart';
import '../../routes/app_routes.dart';
import 'account_state.dart';
import 'plan.dart';

/// The plan the signed-in account is on. The server decides it and enforces
/// what costs money (space, files); the app remembers its answer to know
/// which looks to offer.
class PlanService extends GetxService {
  PlanService({AppDatabase? database, DateTime Function()? clock})
    : _db = database ?? sl<AppDatabase>(),
      _now = clock ?? DateTime.now;

  static PlanService get to => Get.find<PlanService>();
  final AppDatabase _db;
  final DateTime Function() _now;
  static const _key = 'plan.state';

  final plan = Plan.basic.obs;
  final state = AccountState.empty.obs;
  Timer? _end;

  /// From the values read at start, so the first frame has the right look.
  PlanService apply(Map<String, String> kv) {
    try {
      final saved = kv[_key];
      if (saved != null) _set(AccountState.fromJson(jsonDecode(saved) as Map<String, dynamic>));
    } on FormatException {
      // Asked again with the next sync.
    }
    return this;
  }

  Future<void> update(Map<String, dynamic> answer) async {
    _set(AccountState.fromJson(answer));
    await _db.setKv(_key, jsonEncode(answer));
  }

  Future<void> clear() async {
    _set(AccountState.empty);
    await _db.deleteKv(_key);
  }

  void _set(AccountState s) {
    state.value = s;
    plan.value = s.planAt(_now().toUtc());
    _end?.cancel();
    final end = s.expiresAt;
    if (plan.value == Plan.basic || end == null) return;
    final left = end.add(Duration(days: s.autoRenews ? 3 : 0)).difference(_now().toUtc());
    // Dart timers are fine for days; the plan is also looked at on resume.
    _end = Timer(left + const Duration(seconds: 1), recheck);
  }

  /// Looks at the clock again.
  void recheck() => _set(state.value);

  bool can(Perk p) => plan.value.includes(p);

  /// True when the plan covers [p]. Otherwise explains which plan does and
  /// offers to look at it.
  Future<bool> require(Perk p) async {
    if (can(p)) return true;
    final go = await Dialogs.confirm(
      title: 'perk_title'.trWith({'plan': 'plan_${p.from.name}'.tr}),
      message: 'perk_${p.name}'.tr,
      confirmLabel: 'see_plans'.tr,
    );
    if (go) await Get.toNamed(Routes.purchase);
    return false;
  }

  /// A colour of one's own belongs to the paid plans. Without one the choice
  /// is kept but not shown.
  AccentOption accent(AccentOption a) => a.isCustom && !can(Perk.customColor) ? AccentOption.iris : a;

  int? cardColor(int? c) => can(Perk.customColor) ? c : null;

  @override
  void onClose() {
    _end?.cancel();
    super.onClose();
  }
}
