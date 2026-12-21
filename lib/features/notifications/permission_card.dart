import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import 'notification_service.dart';

/// Contextual, non-nagging explanation of a missing permission. Shown inline
/// where the feature lives (never as a repeated dialog), with one clear
/// action. Explains the difference between ordinary notifications and exact
/// alarms.
class PermissionCard extends StatelessWidget {
  const PermissionCard({super.key, this.needsExact = false});

  /// Features that must fire on the minute (alarms, timers) also need the
  /// Android "Alarms & reminders" permission.
  final bool needsExact;

  @override
  Widget build(BuildContext context) {
    final ns = Get.find<NotificationService>();
    return Obx(() {
      final notifOff = ns.permissionGranted.value == false;
      final exactOff = needsExact && GetPlatform.isAndroid && !ns.exactAlarms.value;
      if (!notifOff && !exactOff) return const SizedBox.shrink();
      final t = context.tokens;
      return Container(
        margin: const EdgeInsets.only(bottom: Gap.md),
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          color: t.warning.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: t.warning.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(notifOff ? Icons.notifications_off_outlined : Icons.alarm_off_rounded, color: t.warning),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text(
                    notifOff ? 'perm_notif_title'.tr : 'perm_exact_title'.tr,
                    style: context.text.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Text(notifOff ? 'perm_notif_body'.tr : 'perm_exact_body'.tr, style: context.text.bodySmall),
            const SizedBox(height: Gap.md),
            Wrap(
              spacing: Gap.sm,
              children: [
                FilledButton.tonal(
                  onPressed: () async {
                    if (notifOff) {
                      final ok = await ns.requestPermission();
                      // Once denied, Android/iOS stop showing the prompt:
                      // send the person to system settings instead.
                      if (!ok) await openAppSettings();
                    } else {
                      await ns.requestExactAlarms();
                    }
                  },
                  child: Text(notifOff ? 'perm_allow'.tr : 'perm_open_alarm_settings'.tr),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}
