import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../routes/app_routes.dart';
import '../privacy/vault_service.dart';
import 'app_lock.dart';
import 'device_lock.dart';

/// Rebuilds with what the phone's lock offers, again whenever the person
/// comes back from the phone's settings.
class DeviceLockBuilder extends StatefulWidget {
  const DeviceLockBuilder({super.key, required this.builder});
  final Widget Function(BuildContext, DeviceLockInfo) builder;
  @override
  State<DeviceLockBuilder> createState() => _DeviceLockBuilderState();
}

class _DeviceLockBuilderState extends State<DeviceLockBuilder> {
  late final AppLifecycleListener _life = AppLifecycleListener(onResume: _read);
  DeviceLockInfo? _info;

  @override
  void initState() {
    super.initState();
    _life;
    _read();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final i = await AppLock.to.device.info();
    if (mounted) setState(() => _info = i);
  }

  @override
  Widget build(BuildContext context) => switch (_info) {
    final i? => widget.builder(context, i),
    null => const SizedBox.shrink(),
  };
}

/// Settings › Security: the lock of the whole app, what opens it, and how
/// locked notes behave.
class SecurityView extends StatelessWidget {
  const SecurityView({super.key});

  Future<void> _turn(bool on) async {
    final a = await AppLock.to.setEnabled(on);
    switch (a) {
      case LockAnswer.ok:
        Haptics.success();
        if (on) Toast.success('app_lock_on_done'.tr, icon: Icons.lock_rounded);
      case LockAnswer.cancelled:
        break;
      case LockAnswer.lockedOut:
        Toast.error('app_lock_too_many'.tr);
      case LockAnswer.none:
        Toast.error('no_phone_lock'.tr);
      case LockAnswer.failed:
        Toast.error('app_lock_failed'.tr);
    }
  }

  static String after(int seconds) => switch (seconds) {
    0 => 'lock_at_once'.tr,
    < 60 => 'lock_after_seconds'.trWith({'n': seconds}),
    60 => 'lock_after_minute'.tr,
    _ => 'lock_after_minutes'.trWith({'n': seconds ~/ 60}),
  };

  @override
  Widget build(BuildContext context) {
    final lock = AppLock.to, vault = VaultService.to;
    return Scaffold(
      appBar: AppBar(title: Text('security'.tr)),
      body: DeviceLockBuilder(
        builder: (context, phone) => Obx(
          () => ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
            children: [
              SettingsGroup(
                title: 'app_lock'.tr,
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.lock_outline_rounded),
                    title: Text('lock_entire_app'.tr),
                    subtitle: Text('lock_entire_app_desc'.tr),
                    value: lock.enabled.value,
                    onChanged: phone.secure || lock.enabled.value ? _turn : null,
                  ),
                  if (!phone.secure)
                    _Hint(
                      text: 'no_phone_lock'.tr,
                      action: 'open_settings'.tr,
                      onTap: () => lock.device.openSettings(),
                    ),
                  if (lock.enabled.value)
                    ChoiceTile<int>(
                      icon: Icons.timer_outlined,
                      title: 'app_lock_after'.tr,
                      help: 'app_lock_after_help'.tr,
                      value: lock.after.value,
                      onChanged: lock.setAfter,
                      options: [for (final s in AppLock.choices) Option(s, after(s))],
                    ),
                ],
              ),
              SettingsGroup(
                title: 'ways_to_unlock'.tr,
                children: [
                  _Biometrics(phone: phone),
                  ListTile(
                    leading: const Icon(Icons.pin_outlined),
                    title: Text('phone_credential'.tr),
                    subtitle: Text((phone.secure ? 'phone_credential_desc' : 'not_set_up').tr),
                    trailing: phone.secure
                        ? Icon(Icons.check_circle_rounded, color: context.tokens.success)
                        : TextButton(onPressed: () => lock.device.openSettings(), child: Text('set_up'.tr)),
                  ),
                ],
              ),
              SettingsGroup(
                title: 'locked_notes'.tr,
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.sticky_note_2_outlined),
                    title: Text('lock_on_close'.tr),
                    subtitle: Text('lock_on_close_desc'.tr),
                    value: vault.lockOnClose.value,
                    onChanged: vault.setLockOnClose,
                  ),
                  ChoiceTile<int>(
                    icon: Icons.timer_outlined,
                    title: 'auto_lock'.tr,
                    help: 'auto_lock_help'.tr,
                    value: vault.autoLock.value,
                    onChanged: vault.setAutoLock,
                    options: autoLockOptions(),
                  ),
                  ListTile(
                    leading: const Icon(Icons.key_outlined),
                    title: Text('locked_notes'.tr),
                    subtitle: Text('locked_notes_desc'.tr),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(Routes.privateSpace),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static List<Option<int>> autoLockOptions() => [
    Option(0, 'auto_lock_now'.tr),
    for (final m in const [1, 5, 15]) Option(m, 'auto_lock_minutes'.trWith({'n': m})),
  ];
}

/// The fingerprint or face: on or off, and if it can't be used, why.
class _Biometrics extends StatelessWidget {
  const _Biometrics({required this.phone});
  final DeviceLockInfo phone;

  static String name(DeviceLockInfo p) => GetPlatform.isIOS
      ? (p.face ? 'Face ID' : 'Touch ID')
      : (p.fingerprint && p.face
                ? 'quick_unlock'
                : p.face
                ? 'face'
                : 'fingerprint')
            .tr;

  @override
  Widget build(BuildContext context) {
    final lock = AppLock.to;
    final icon = Icon(phone.face && !phone.fingerprint ? Icons.face_rounded : Icons.fingerprint_rounded);
    if (phone.biometricReady) {
      return SwitchListTile(
        secondary: icon,
        title: Text(name(phone)),
        // Android lets apps use only sensors it rates secure enough, and
        // many phones keep their face unlock for the phone itself.
        subtitle: Text((GetPlatform.isAndroid && phone.face ? 'biometrics_desc_face' : 'biometrics_desc').tr),
        value: lock.biometrics.value,
        onChanged: lock.setBiometrics,
      );
    }
    final (why, settings) = switch (phone.biometric) {
      BiometricState.denied => ('biometrics_denied', true),
      BiometricState.busy => ('biometrics_busy', false),
      BiometricState.missing => ('biometrics_missing', false),
      _ => ('not_set_up', true),
    };
    return ListTile(
      leading: icon,
      title: Text(name(phone)),
      subtitle: Text(why.tr),
      trailing: settings
          ? TextButton(onPressed: () => lock.device.openSettings(biometrics: true), child: Text('set_up'.tr))
          : null,
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, required this.action, required this.onTap});
  final String text, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: context.text.bodySmall?.copyWith(color: context.tokens.inkSoft)),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    ),
  );
}
