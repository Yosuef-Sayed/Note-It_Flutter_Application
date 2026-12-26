import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../routes/app_routes.dart';
import 'plan.dart';

/// The plan the signed-in account is on. The server decides it; the app only
/// asks and remembers the answer until it runs out.
class PlanService extends GetxService {
  static PlanService get to => Get.find<PlanService>();

  final plan = Plan.basic.obs;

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
}
