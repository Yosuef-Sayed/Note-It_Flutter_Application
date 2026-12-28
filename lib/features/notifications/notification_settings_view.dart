import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;

import '../../core/services/notify_kind.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../routes/app_routes.dart';
import '../clock/alarm_service.dart';
import '../tasks/widgets/task_pickers.dart';
import 'notification_service.dart';
import 'permission_card.dart';
import 'sound_sheet.dart';
import 'system_access.dart';

/// Everything the app may notify about, one card each: what it is, whether
/// it is on, when it comes and how it sounds.
class NotificationSettingsView extends StatelessWidget {
  const NotificationSettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>(), ns = Get.find<NotificationService>();

    Future<void> rebuild(NotifyKind k) =>
        k == NotifyKind.alarms ? Get.find<AlarmService>().resync() : ns.rescheduleAll();

    Future<void> turn(NotifyKind k, bool on) async {
      if (on && ns.permissionGranted.value != true) await ns.requestPermission();
      await s.setNotifies(k, on);
      await rebuild(k);
    }

    Future<void> pickSound(NotifyKind k) async {
      final sound = await SoundSheet.pick(
        title: 'notify_${k.name}'.tr,
        options: SoundOption.notifications,
        selected: s.soundOf(k),
      );
      if (sound == null || sound == s.soundOf(k)) return;
      await s.setSound(k, sound);
      await ns.applySettings();
      if (k == NotifyKind.alarms) await rebuild(k);
    }

    Widget sound(NotifyKind k) => ListTile(
      leading: const Icon(Icons.music_note_rounded),
      title: Text('sound'.tr),
      subtitle: _Value('tone_${s.soundOf(k)}'.tr),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => pickSound(k),
    );

    Widget time(String title, int minute, Future<void> Function(int) save) => ListTile(
      leading: const Icon(Icons.schedule_rounded),
      title: Text(title),
      subtitle: _Value(Fmt.minuteOfDay(minute)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () async {
        final m = await TaskPickers.time(context, initial: minute);
        if (m == null) return;
        await save(m);
        await ns.rescheduleAll();
      },
    );

    return Scaffold(
      appBar: AppBar(title: Text('notify_settings'.tr)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxl),
        children: [
          Text('notify_intro'.tr, style: context.text.bodyMedium?.copyWith(color: context.tokens.inkSoft)),
          const SizedBox(height: Gap.lg),
          const PermissionCard(needsExact: true),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.tasks),
              blocked: ns.blocked.contains(NotifyKind.tasks),
              kind: NotifyKind.tasks,
              icon: Icons.check_circle_outline_rounded,
              onChanged: (v) => turn(NotifyKind.tasks, v),
              children: [
                ChoiceTile<int?>(
                  icon: Icons.notifications_none_rounded,
                  title: 'default_reminder'.tr,
                  help: 'default_reminder_help'.tr,
                  value: s.defaultReminder.value,
                  onChanged: s.setDefaultReminder,
                  options: [for (final o in TaskPickers.reminderOptions) Option(o, TaskPickers.reminderLabel(o))],
                ),
                SwitchListTile(
                  title: Text('auto_reminders'.tr),
                  subtitle: Text('auto_reminders_desc'.tr),
                  value: s.autoReminders.value,
                  onChanged: (v) async {
                    await s.setAutoReminders(v);
                    await ns.rescheduleAll();
                  },
                ),
                sound(NotifyKind.tasks),
              ],
            ),
          ),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.notes),
              blocked: ns.blocked.contains(NotifyKind.notes),
              kind: NotifyKind.notes,
              icon: Icons.sticky_note_2_outlined,
              onChanged: (v) => turn(NotifyKind.notes, v),
              children: [sound(NotifyKind.notes)],
            ),
          ),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.cards),
              blocked: ns.blocked.contains(NotifyKind.cards),
              kind: NotifyKind.cards,
              icon: Icons.style_outlined,
              onChanged: (v) => turn(NotifyKind.cards, v),
              children: [
                time('reminder_time'.tr, s.flashcardReminderMinute.value, (m) => s.setFlashcardReminder(minute: m)),
                sound(NotifyKind.cards),
              ],
            ),
          ),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.summary),
              blocked: ns.blocked.contains(NotifyKind.summary),
              kind: NotifyKind.summary,
              icon: Icons.wb_twilight_rounded,
              onChanged: (v) => turn(NotifyKind.summary, v),
              children: [
                time('summary_time'.tr, s.dailySummaryMinute.value, (m) => s.setDailySummary(true, minute: m)),
                sound(NotifyKind.summary),
              ],
            ),
          ),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.alarms),
              blocked: ns.blocked.contains(NotifyKind.alarms),
              kind: NotifyKind.alarms,
              icon: Icons.alarm_rounded,
              onChanged: (v) => turn(NotifyKind.alarms, v),
              children: [sound(NotifyKind.alarms)],
            ),
          ),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.focus),
              blocked: ns.blocked.contains(NotifyKind.focus),
              kind: NotifyKind.focus,
              icon: Icons.timer_outlined,
              children: [
                ListTile(
                  leading: const Icon(Icons.hourglass_bottom_rounded),
                  title: Text('timer_sound'.tr),
                  subtitle: _Value('sound_${s.timerSound.value}'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    final picked = await SoundSheet.pick(
                      title: 'timer_sound'.tr,
                      options: [
                        for (final a in alarmSounds) SoundOption(a, 'sound_$a'.tr, asset: 'assets/sounds/$a.wav'),
                      ],
                      selected: s.timerSound.value,
                    );
                    if (picked != null) await s.setTimerSound(picked);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.local_florist_outlined),
                  title: Text('pomodoro_sound'.tr),
                  subtitle: _Value('tone_${s.soundOf(NotifyKind.focus)}'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => pickSound(NotifyKind.focus),
                ),
              ],
            ),
          ),
          Obx(
            () => _KindCard(
              on: s.notifies(NotifyKind.captures),
              blocked: ns.blocked.contains(NotifyKind.captures),
              kind: NotifyKind.captures,
              icon: Icons.graphic_eq_rounded,
              onChanged: (v) => turn(NotifyKind.captures, v),
              children: [sound(NotifyKind.captures)],
            ),
          ),
          Material(
            color: context.tokens.raised,
            shape: RoundedRectangleBorder(
              borderRadius: Radii.card,
              side: BorderSide(color: context.tokens.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.send_outlined),
                  title: Text('notify_try'.tr),
                  subtitle: Text('notify_try_desc'.tr),
                  onTap: () async {
                    if (ns.permissionGranted.value != true && !await ns.requestPermission()) return;
                    await ns.showSample(NotifyKind.tasks);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.event_available_outlined),
                  title: Text('reminders'.tr),
                  subtitle: Text('reminders_desc'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.reminders),
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text('notify_phone_settings'.tr),
                  subtitle: Text((GetPlatform.isIOS ? 'notify_limits_ios' : 'notify_limits_android').tr),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => GetPlatform.isAndroid ? SystemAccess.openNotificationSettings() : openAppSettings(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: context.text.bodySmall?.copyWith(color: context.tokens.accent));
}

class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.kind,
    required this.on,
    required this.blocked,
    required this.icon,
    required this.children,
    this.onChanged,
  });
  final NotifyKind kind;

  /// [blocked]: turned off in the phone's own settings.
  final bool on, blocked;
  final IconData icon;
  final List<Widget> children;

  /// Null for what can't be switched off.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final header = (
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: on ? t.accentSoft : t.sunken, shape: BoxShape.circle),
        child: Icon(icon, color: on ? t.accent : t.inkFaint, size: 22),
      ),
      Text('notify_${kind.name}'.tr, style: context.text.titleMedium),
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text('notify_${kind.name}_desc'.tr, style: context.text.bodySmall),
      ),
    );
    const inset = EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Material(
        color: t.raised,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.card,
          side: BorderSide(color: t.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onChanged == null)
              ListTile(contentPadding: inset, leading: header.$1, title: header.$2, subtitle: header.$3)
            else
              SwitchListTile(
                contentPadding: inset,
                secondary: header.$1,
                title: header.$2,
                subtitle: header.$3,
                value: on,
                onChanged: (v) {
                  Haptics.light();
                  onChanged!(v);
                },
              ),
            AnimatedSize(
              duration: Motion.medium,
              curve: Motion.stroke,
              alignment: Alignment.topCenter,
              child: !on
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      children: [
                        Divider(height: 1, color: t.line),
                        if (blocked)
                          ListTile(
                            leading: Icon(Icons.notifications_off_outlined, color: t.warning),
                            title: Text('notify_blocked'.tr),
                            trailing: TextButton(
                              onPressed: () => SystemAccess.openNotificationSettings(
                                channel: Get.find<NotificationService>().channelOf(kind),
                              ),
                              child: Text('open_settings'.tr),
                            ),
                          ),
                        ...children,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
