import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_name.dart';
import '../../bootstrap.dart' show refreshShortcuts;
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/card_styles.dart';
import '../../core/widgets/ink_slider.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../routes/app_routes.dart';
import '../privacy/vault_service.dart';
import '../model_management/model_catalog.dart';
import '../model_management/model_manager.dart';
import '../notes/appearance_sheet.dart';
import '../notifications/notification_service.dart';

import '../notifications/permission_card.dart';
import '../onboarding/product_tour.dart';
import '../plans/plan_service.dart';
import '../synchronization/sync_service.dart';
import 'accent_row.dart';

const kSupportEmail = 'note.it.manager@gmail.com';

/// The page in store/site, which the stores ask for too.
const kPrivacyPolicy = 'https://yosuef-sayed.github.io/Note-It_Flutter_Application/privacy.html';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>();
    final ns = Get.find<NotificationService>();
    final models = Get.find<ModelManager>();
    return Scaffold(
      appBar: AppBar(title: Text('settings_title'.tr)),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
          children: [
            const _AccountCard(),
            SettingsGroup(
              title: 'appearance'.tr,
              children: [
                Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: InkSegmented<ThemeMode>(
                    value: s.themeMode.value,
                    onChanged: s.setThemeMode,
                    options: [
                      Option(ThemeMode.system, 'theme_system'.tr, icon: Icons.brightness_auto_outlined),
                      Option(ThemeMode.light, 'theme_light'.tr, icon: Icons.light_mode_outlined),
                      Option(ThemeMode.dark, 'theme_dark'.tr, icon: Icons.dark_mode_outlined),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('accent_color'.tr, style: context.text.labelMedium),
                      const SizedBox(height: Gap.sm),
                      const AccentRow(),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_mosaic_outlined),
                  title: Text('note_cards'.tr),
                  subtitle: Text((CardStyle.parse(s.cardStyle.value)?.labelKey ?? 'edge_none').tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: AppearanceSheet.show,
                ),
                ListTile(
                  leading: const Icon(Icons.widgets_outlined),
                  title: Text('widgets'.tr),
                  subtitle: Text('widgets_desc'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.widgets),
                ),
                _SliderTile(
                  icon: Icons.format_size_rounded,
                  title: 'display_size'.tr,
                  value: s.appScale.value,
                  min: 0.85,
                  max: 1.3,
                  divisions: 9,
                  label: (v) => '${(v * 100).round()}%',
                  // Resizing the whole app under the finger is disorienting:
                  // apply once the slider has rested for a second.
                  applyAfter: const Duration(seconds: 1),
                  onChanged: s.setAppScale,
                ),
                SwitchListTile(title: Text('grid_notes'.tr), value: s.notesGrid.value, onChanged: s.setNotesGrid),
                SwitchListTile(
                  title: Text('reduce_motion'.tr),
                  subtitle: Text('reduce_motion_desc'.tr),
                  value: s.reduceMotion.value,
                  onChanged: s.setReduceMotion,
                ),
              ],
            ),
            SettingsGroup(
              title: 'writing'.tr,
              children: [
                _SliderTile(
                  icon: Icons.text_fields_rounded,
                  title: 'editor_font_size'.tr,
                  value: s.editorFontSize.value,
                  min: 12,
                  max: 30,
                  divisions: 18,
                  label: (v) => '${v.round()}',
                  onChanged: s.setEditorFontSize,
                ),
                _SliderTile(
                  icon: Icons.code_rounded,
                  title: 'code_font_size'.tr,
                  value: s.codeFontSize.value,
                  min: 10,
                  max: 26,
                  divisions: 16,
                  label: (v) => '${v.round()}',
                  onChanged: s.setCodeFontSize,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.notes_rounded),
                  title: Text('notebook_lines'.tr),
                  subtitle: Text('notebook_lines_desc'.tr),
                  value: s.notebookLines.value,
                  onChanged: s.setNotebookLines,
                ),
              ],
            ),
            SettingsGroup(
              title: 'language'.tr,
              children: [
                ChoiceTile<String?>(
                  icon: Icons.language_rounded,
                  title: 'language'.tr,
                  value: s.localeCode.value,
                  onChanged: (v) async {
                    await s.setLocale(v);
                    refreshShortcuts();
                    ns.scheduleRefresh();
                  },
                  options: [
                    Option(null, 'language_system'.tr),
                    const Option('en', 'English'),
                    const Option('ar', 'العربية'),
                  ],
                ),
                ChoiceTile<int>(
                  icon: Icons.calendar_view_week_rounded,
                  title: 'week_starts'.tr,
                  value: s.weekStart.value,
                  onChanged: s.setWeekStart,
                  options: [Option(6, 'saturday'.tr), Option(7, 'sunday'.tr), Option(1, 'monday'.tr)],
                ),
              ],
            ),
            SettingsGroup(
              title: 'notifications'.tr,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, 0),
                  child: PermissionCard(needsExact: true),
                ),
                ListTile(
                  leading: const Icon(Icons.notifications_none_rounded),
                  title: Text('notify_settings'.tr),
                  subtitle: Text('notify_settings_desc'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.notifications),
                ),
                _nav(Icons.alarm_rounded, 'reminders'.tr, Routes.reminders),
              ],
            ),
            SettingsGroup(
              title: 'security'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text('security_title'.tr),
                  subtitle: Text('security_desc'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.security),
                ),
              ],
            ),
            SettingsGroup(
              title: 'feedback'.tr,
              children: [
                SwitchListTile(title: Text('haptics'.tr), value: s.haptics.value, onChanged: s.setHaptics),
                if (s.haptics.value)
                  ChoiceTile<String>(
                    icon: Icons.vibration_rounded,
                    title: 'vibration_strength'.tr,
                    value: s.vibration.value,
                    onChanged: (v) {
                      s.setVibration(v);
                      Haptics.celebrate();
                    },
                    options: [
                      Option('normal', 'vibration_normal'.tr, subtitle: 'vibration_normal_desc'.tr),
                      Option('important', 'vibration_important'.tr, subtitle: 'vibration_important_desc'.tr),
                    ],
                  ),
              ],
            ),
            SettingsGroup(
              title: 'ai_and_voice'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.memory_rounded),
                  title: Text('models_title'.tr),
                  subtitle: Text(
                    models.active(ModelKind.speech) == null
                        ? 'capture_need_whisper'.tr
                        : [
                            for (final k in ModelKind.values)
                              if (models.active(k) case final o?)
                                '${'models_${k.name}'.tr}: ${'model_tier_${o.tier.name}'.tr}',
                          ].join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(Routes.models),
                ),
                ChoiceTile<String>(
                  icon: Icons.translate_rounded,
                  title: 'capture_language'.tr,
                  value: s.captureLanguage.value,
                  onChanged: s.setCaptureLanguage,
                  options: [Option('auto', 'lang_auto'.tr), Option('ar', 'lang_ar'.tr), Option('en', 'lang_en'.tr)],
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.auto_awesome_rounded),
                  title: Text('auto_analyze'.tr),
                  subtitle: Text('auto_analyze_desc'.tr),
                  value: s.autoAnalyze.value,
                  onChanged: s.setAutoAnalyze,
                ),
                _nav(Icons.graphic_eq_rounded, 'captures'.tr, Routes.captures),
              ],
            ),
            SettingsGroup(
              title: 'data_storage'.tr,
              children: [
                // Once it exists, the way there is through Security, which
                // reads the same whether or not anything is locked.
                if (VaultService.to.showsUp)
                  ListTile(
                    leading: const Icon(Icons.lock_outline_rounded),
                    title: Text('private_space'.tr),
                    subtitle: Text('private_desc'.tr),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(Routes.privateSpace),
                  ),
                _nav(Icons.folder_outlined, 'organize'.tr, Routes.organize),
                _nav(Icons.attach_file_rounded, 'files'.tr, Routes.files),
                _nav(Icons.archive_outlined, 'archive'.tr, Routes.archive),
                _nav(Icons.delete_outline_rounded, 'trash'.tr, Routes.trash),
                _nav(Icons.save_alt_rounded, 'backup_restore'.tr, Routes.backup),
              ],
            ),
            SettingsGroup(
              title: 'help'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: Text('product_tour'.tr),
                  subtitle: Text('product_tour_desc'.tr),
                  onTap: () {
                    Get.back();
                    ProductTour.start();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.mail_outline_rounded),
                  title: Text('contact_support'.tr),
                  subtitle: const Text(kSupportEmail, textDirection: TextDirection.ltr),
                  onTap: () => launchUrl(
                    Uri(scheme: 'mailto', path: kSupportEmail, query: 'subject=${Uri.encodeComponent(kAppName)}'),
                  ),
                ),
              ],
            ),
            SettingsGroup(
              title: 'plan_yours'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: Text('plans_pricing'.tr),
                  subtitle: Text('plans_pricing_desc'.tr),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'plan_${PlanService.to.plan.value.name}'.tr,
                        style: context.text.labelLarge?.copyWith(color: context.tokens.accent),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => Get.toNamed(Routes.purchase),
                ),
              ],
            ),
            SettingsGroup(
              title: 'about'.tr,
              children: [
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text('privacy'.tr),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: Gap.xs),
                    child: Text('privacy_summary'.tr),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.policy_outlined),
                  title: Text('privacy_policy'.tr),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchUrl(
                    Uri.parse(kPrivacyPolicy).replace(fragment: Get.locale?.languageCode == 'ar' ? 'ar' : null),
                    mode: LaunchMode.externalApplication,
                  ),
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
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text('licenses'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(context: context, applicationName: kAppName),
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

class _SliderTile extends StatefulWidget {
  const _SliderTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
    this.applyAfter = Duration.zero,
  });
  final IconData icon;
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String Function(double) label;
  final ValueChanged<double> onChanged;

  /// How long the slider must rest before the change is applied.
  final Duration applyAfter;

  @override
  State<_SliderTile> createState() => _SliderTileState();
}

class _SliderTileState extends State<_SliderTile> {
  double? _pending;
  Timer? _timer;

  void _change(double v) {
    if (widget.applyAfter == Duration.zero) return widget.onChanged(v);
    setState(() => _pending = v);
    _timer?.cancel();
    _timer = Timer(widget.applyAfter, _apply);
  }

  void _apply() {
    _timer?.cancel();
    final v = _pending;
    _pending = null;
    if (v != null) widget.onChanged(v);
  }

  @override
  void dispose() {
    // Leaving the page within that second still keeps the choice.
    if (_pending != null) scheduleMicrotask(_apply);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = (_pending ?? widget.value).clamp(widget.min, widget.max);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(widget.icon, color: context.tokens.inkSoft),
              const SizedBox(width: Gap.lg),
              Expanded(child: Text(widget.title, style: context.text.bodyLarge)),
              Text(widget.label(value), style: context.text.labelLarge?.copyWith(color: context.tokens.accent)),
            ],
          ),
          InkSlider(
            name: widget.title,
            value: value,
            min: widget.min,
            max: widget.max,
            divisions: widget.divisions,
            describe: widget.label,
            onChanged: _change,
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard();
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
                    Text(user ?? 'account_sync'.tr, style: context.text.titleMedium),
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
