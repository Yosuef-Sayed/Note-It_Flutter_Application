import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import 'notification_service.dart';
import 'system_access.dart';

/// What alarms and timers need from the system, explained in one place.
///
/// The app can't grant these itself, so it checks first, says why each one
/// matters, opens the right settings page, and ticks items off when the
/// person comes back.
abstract final class AlarmAccess {
  static bool _askedForTimer = false;

  /// True when alarms can ring on time. Shows the checklist if they can't.
  static Future<bool> ensure({bool forTimer = false}) async {
    final ns = Get.find<NotificationService>();
    await ns.refreshPermissionState();
    if (_ready(ns)) return true;
    // A timer still works on screen: explain once per session, don't nag.
    if (forTimer && _askedForTimer) return false;
    if (forTimer) _askedForTimer = true;
    await show();
    return _ready(ns);
  }

  static bool _ready(NotificationService ns) =>
      ns.permissionGranted.value != false && (!GetPlatform.isAndroid || ns.exactAlarms.value);

  static Future<void> show() => Dialogs.sheet<void>(const _Checklist());
}

class _Checklist extends StatefulWidget {
  const _Checklist();
  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  final ns = Get.find<NotificationService>();

  Future<void> _notifications() async {
    // Once refused, the system stops showing its prompt: use Settings.
    if (!await ns.requestPermission()) await openAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      child: Obx(() {
        final ready = AlarmAccess._ready(ns);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('access_title'.tr, style: context.text.titleLarge),
            const SizedBox(height: Gap.xs),
            Text('access_body'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
            const SizedBox(height: Gap.lg),
            _Item(
              icon: Icons.notifications_active_rounded,
              title: 'access_notif'.tr,
              body: 'access_notif_why'.tr,
              granted: ns.permissionGranted.value != false,
              required: true,
              onAllow: _notifications,
            ),
            if (GetPlatform.isAndroid) ...[
              _Item(
                icon: Icons.alarm_on_rounded,
                title: 'access_exact'.tr,
                body: 'access_exact_why'.tr,
                granted: ns.exactAlarms.value,
                required: true,
                onAllow: ns.requestExactAlarms,
              ),
              _Item(
                icon: Icons.fullscreen_rounded,
                title: 'access_fullscreen'.tr,
                body: 'access_fullscreen_why'.tr,
                granted: ns.fullScreenAlarms.value,
                onAllow: SystemAccess.openFullScreenSettings,
              ),
              _Item(
                icon: Icons.battery_saver_rounded,
                title: 'access_battery'.tr,
                body: 'access_battery_why'.tr,
                granted: ns.batteryUnrestricted.value,
                onAllow: SystemAccess.openBatterySettings,
              ),
            ],
            const SizedBox(height: Gap.md),
            FilledButton(onPressed: Get.back, child: Text(ready ? 'done'.tr : 'not_now'.tr)),
          ],
        );
      }),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.title,
    required this.body,
    required this.granted,
    required this.onAllow,
    this.required = false,
  });
  final IconData icon;
  final String title, body;
  final bool granted, required;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(granted ? Icons.check_circle_rounded : icon, color: granted ? t.success : t.accent),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall),
                Text(body, style: context.text.bodySmall),
                if (!granted && !required)
                  Text('access_optional'.tr, style: context.text.labelSmall?.copyWith(color: t.inkSoft)),
              ],
            ),
          ),
          const SizedBox(width: Gap.sm),
          if (!granted) FilledButton.tonal(onPressed: onAllow, child: Text('access_allow'.tr)),
        ],
      ),
    );
  }
}
