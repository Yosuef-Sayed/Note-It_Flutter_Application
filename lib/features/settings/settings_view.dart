import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../model_management/model_catalog.dart';
import '../model_management/model_manager.dart';
import '../notifications/notification_service.dart';
import '../synchronization/sync_service.dart';
import '../tasks/widgets/task_pickers.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>();
    final ns = Get.find<NotificationService>();
    final models = Get.find<ModelManager>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('settings_title'.tr)),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
          children: [
            _AccountCard(),
            _Group(
              title: 'appearance'.tr,
              children: [
                Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('theme_system'.tr),
                        icon: const Icon(Icons.brightness_auto_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('theme_light'.tr),
                        icon: const Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('theme_dark'.tr),
                        icon: const Icon(Icons.dark_mode_outlined),
                      ),
                    ],
                    selected: {s.themeMode.value},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => s.setThemeMode(v.first),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('accent_color'.tr, style: context.text.labelMedium),
                      const SizedBox(height: Gap.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final a in AccentOption.values)
                            Semantics(
                              button: true,
                              selected: s.accent.value == a,
                              label: a.labelKey.tr,
                              child: GestureDetector(
                                onTap: () {
                                  Haptics.light();
                                  s.setAccent(a);
                                },
                                child: AnimatedContainer(
                                  duration: Motion.fast,
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: t.isDark ? a.dark : a.light,
                                    border: Border.all(
                                      color: s.accent.value == a ? t.ink : Colors.transparent,
                                      width: 3,
                                    ),
                                  ),
                                  child: s.accent.value == a
                                      ? const Icon(Icons.check_rounded, color: Colors.white)
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                SwitchListTile(title: Text('grid_notes'.tr), value: s.notesGrid.value, onChanged: s.setNotesGrid),
                SwitchListTile(title: Text('haptics'.tr), value: s.haptics.value, onChanged: s.setHaptics),
              ],
            ),
            _Group(
              title: 'language'.tr,
              children: [
                for (final (code, label) in [(null, 'language_system'.tr), ('en', 'English'), ('ar', 'العربية')])
                  RadioListTile<String?>(
                    value: code,
                    // ignore: deprecated_member_use
                    groupValue: s.localeCode.value,
                    // ignore: deprecated_member_use
                    onChanged: (v) => s.setLocale(v),
                    title: Text(label),
                  ),
                ListTile(
                  title: Text('week_starts'.tr),
                  trailing: DropdownButton<int>(
                    value: s.weekStart.value,
                    underline: const SizedBox.shrink(),
                    onChanged: (v) => s.setWeekStart(v!),
                    items: [
                      DropdownMenuItem(value: 6, child: Text('saturday'.tr)),
                      DropdownMenuItem(value: 7, child: Text('sunday'.tr)),
                      DropdownMenuItem(value: 1, child: Text('monday'.tr)),
                    ],
                  ),
                ),
              ],
            ),
            _Group(
              title: 'notifications'.tr,
              children: [
                if (ns.permissionGranted.value == false)
                  ListTile(
                    leading: Icon(Icons.notifications_off_outlined, color: t.warning),
                    title: Text('notif_denied'.tr),
                    trailing: TextButton(onPressed: ns.requestPermission, child: Text('continue'.tr)),
                  ),
                if (GetPlatform.isAndroid && !ns.exactAlarms.value)
                  ListTile(
                    leading: Icon(Icons.alarm_outlined, color: t.warning),
                    title: Text('exact_alarm_hint'.tr),
                    trailing: TextButton(onPressed: ns.requestExactAlarms, child: Text('open_settings'.tr)),
                  ),
                SwitchListTile(
                  title: Text('daily_summary'.tr),
                  subtitle: Text('${'daily_summary_desc'.tr} · ${Fmt.minuteOfDay(s.dailySummaryMinute.value)}'),
                  value: s.dailySummary.value,
                  onChanged: (v) async {
                    if (v && ns.permissionGranted.value != true) await ns.requestPermission();
                    await s.setDailySummary(v);
                    await ns.rescheduleAll();
                  },
                ),
                if (s.dailySummary.value)
                  ListTile(
                    leading: const Icon(Icons.schedule_rounded),
                    title: Text(Fmt.minuteOfDay(s.dailySummaryMinute.value)),
                    onTap: () async {
                      final m = await TaskPickers.time(context, initial: s.dailySummaryMinute.value);
                      if (m == null) return;
                      await s.setDailySummary(true, minute: m);
                      await ns.rescheduleAll();
                    },
                  ),
                ListTile(
                  title: Text('default_reminder'.tr),
                  subtitle: Text(TaskPickers.reminderLabel(s.defaultReminder.value)),
                  onTap: () async {
                    final r = await TaskPickers.reminder(s.defaultReminder.value);
                    if (r != null) await s.setDefaultReminder(r.$1);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.alarm_rounded),
                  title: Text('reminders'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.reminders),
                ),
              ],
            ),
            _Group(
              title: 'ai_and_voice'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.memory_rounded),
                  title: Text('models_title'.tr),
                  subtitle: Text(
                    [
                      modelById(s.whisperModelId.value)?.displayName ?? 'capture_need_whisper'.tr,
                      if (models.activeOrganizer != null) models.activeOrganizer!.displayName,
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.models),
                ),
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text('capture_language'.tr),
                  trailing: DropdownButton<String>(
                    value: s.captureLanguage.value,
                    underline: const SizedBox.shrink(),
                    onChanged: (v) => s.setCaptureLanguage(v!),
                    items: [
                      DropdownMenuItem(value: 'auto', child: Text('lang_auto'.tr)),
                      DropdownMenuItem(value: 'ar', child: Text('lang_ar'.tr)),
                      DropdownMenuItem(value: 'en', child: Text('lang_en'.tr)),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.graphic_eq_rounded),
                  title: Text('captures'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.captures),
                ),
              ],
            ),
            _Group(
              title: 'data_storage'.tr,
              children: [
                _nav(Icons.folder_outlined, 'organize'.tr, Routes.organize),
                _nav(Icons.attach_file_rounded, 'files'.tr, Routes.files),
                _nav(Icons.archive_outlined, 'archive'.tr, Routes.archive),
                _nav(Icons.delete_outline_rounded, 'trash'.tr, Routes.trash),
                _nav(Icons.save_alt_rounded, 'backup_restore'.tr, Routes.backup),
              ],
            ),
            _Group(
              title: 'about'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text('privacy'.tr),
                  subtitle: Text('privacy_summary'.tr),
                  isThreeLine: true,
                ),
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (_, snap) => ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: Text('app_name'.tr),
                    subtitle: Text(
                      'version'.trWith({
                        'v': snap.data == null ? '' : '${snap.data!.version} (${snap.data!.buildNumber})',
                      }),
                    ),
                    onTap: () => showLicensePage(context: context, applicationName: 'Note It!'),
                    trailing: TextButton(
                      onPressed: () => showLicensePage(context: context, applicationName: 'Note It!'),
                      child: Text('licenses'.tr),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _nav(IconData icon, String label, String route) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () => Get.toNamed(route),
  );
}

class _AccountCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sync = Get.find<SyncService>();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.sm),
      child: Obx(() {
        final user = sync.userEmail.value;
        return MarginCard(
          railColor: user == null ? t.inkFaint : t.success,
          onTap: () => Get.toNamed(Routes.account),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: t.accentSoft,
                child: Icon(user == null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined, color: t.accent),
              ),
              const SizedBox(width: Gap.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user ?? 'account_sync'.tr,
                      style: context.text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(user == null ? 'account_optional'.tr : sync.statusLabel, style: context.text.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        );
      }),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title),
        Container(
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: Radii.card,
            border: Border.all(color: t.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}
