import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../plans/plan_service.dart';
import '../plans/usage_card.dart';
import '../synchronization/file_sync.dart';
import '../synchronization/sync_service.dart';
import 'sign_in_form.dart';

class AccountView extends StatefulWidget {
  const AccountView({super.key});
  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  // Read once: the arguments are gone while a sheet is on top.
  final _signUp = Get.arguments == 'signup';

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>();
    return Scaffold(
      appBar: AppBar(title: Text('account_sync'.tr)),
      body: !sync.configured
          ? EmptyState(illustration: Illustration.sync, title: 'sync_title'.tr, body: 'sync_not_configured'.tr)
          : Obx(() => sync.userEmail.value == null ? SignInForm(signUp: _signUp) : const _Panel()),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel();

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>(), t = context.tokens;
    return Obx(() {
      final plan = PlanService.to.state.value;
      return ListView(
        padding: const EdgeInsets.all(Gap.xl),
        children: [
          const _StatusCard(),
          if (sync.status.value == SyncStatus.asking) const _WhoseNotes(),
          if (sync.otherVault.value) const _OtherVault(),
          const SizedBox(height: Gap.xl),
          SectionHeader('plan_yours'.tr),
          const UsageCard(),
          const SizedBox(height: Gap.xl),
          SectionHeader('what_syncs'.tr),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.check_circle_rounded, color: t.success),
            title: Text('what_syncs_text'.tr),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              plan.mediaLimit > 0 ? Icons.check_circle_rounded : Icons.phone_android_rounded,
              color: plan.mediaLimit > 0 ? t.success : t.inkFaint,
            ),
            title: Text((plan.mediaLimit > 0 ? 'what_syncs_files' : 'what_syncs_files_not').tr),
          ),
          if (plan.mediaLimit > 0)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('files_wifi_only'.tr),
              value: sync.filesOnWifiOnly.value,
              onChanged: sync.setFilesOnWifiOnly,
            ),
          const _EmailPrefs(),
          const SizedBox(height: Gap.xl),
          OutlinedButton.icon(
            onPressed: () => _signOut(sync),
            icon: const Icon(Icons.logout_rounded),
            label: Text('sign_out'.tr),
          ),
          const SizedBox(height: Gap.sm),
          TextButton(onPressed: () => _signOutElsewhere(sync), child: Text('sign_out_elsewhere'.tr)),
          TextButton(
            onPressed: () => _delete(sync),
            child: Text('delete_account'.tr, style: TextStyle(color: t.danger)),
          ),
        ],
      );
    });
  }

  Future<void> _signOut(SyncService sync) async {
    final n = sync.pending.value;
    if (!await Dialogs.confirm(
      title: 'sign_out'.tr,
      message: n == 0 ? 'sign_out_confirm'.tr : 'sign_out_pending'.trCount(n),
    )) {
      return;
    }
    try {
      await sync.signOut();
    } catch (_) {
      Toast.error('something_wrong'.tr);
    }
  }

  Future<void> _signOutElsewhere(SyncService sync) async {
    if (!await Dialogs.confirm(title: 'sign_out_elsewhere'.tr, message: 'sign_out_elsewhere_confirm'.tr)) return;
    try {
      await sync.api.signOut(elsewhere: true);
      Toast.success('sign_out_elsewhere_done'.tr);
    } catch (_) {
      Toast.error('sync_offline_now'.tr);
    }
  }

  /// Says plainly what goes and what stays before anything is deleted.
  Future<void> _delete(SyncService sync) async {
    final state = PlanService.to.state.value;
    final store = state.isPaid && state.source == 'google_play' && state.autoRenews;
    if (!await Dialogs.confirm(
      title: 'delete_account'.tr,
      message: ['delete_account_confirm'.tr, if (store) 'delete_account_subscription'.tr].join('\n\n'),
      confirmLabel: 'continue'.tr,
      destructive: true,
    )) {
      return;
    }
    final left = await sync.bringFilesHere();
    if (left > 0 &&
        !await Dialogs.confirm(
          title: 'delete_account'.tr,
          message: 'delete_account_files'.trCount(left),
          confirmLabel: 'delete_account'.tr,
          destructive: true,
        )) {
      return;
    }
    try {
      await sync.deleteAccount();
      Toast.success('delete_account_done'.tr);
    } catch (_) {
      Toast.error('delete_account_failed'.tr);
    }
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard();

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>(), t = context.tokens;
    return Obx(() {
      final s = sync.status.value;
      final (color, icon) = switch (s) {
        SyncStatus.idle => (t.success, Icons.cloud_done_outlined),
        SyncStatus.syncing => (t.accent, Icons.cloud_sync_outlined),
        SyncStatus.offline => (t.warning, Icons.cloud_off_outlined),
        SyncStatus.full => (t.warning, Icons.cloud_outlined),
        SyncStatus.error || SyncStatus.asking => (t.warning, Icons.cloud_queue_rounded),
        SyncStatus.off => (t.inkFaint, Icons.cloud_off_outlined),
      };
      final files = sync.files, moving = files.total.value > 0;
      final hold = switch (files.hold.value) {
        FileSyncHold.wifi => 'files_hold_wifi',
        FileSyncHold.full => 'files_hold_full',
        FileSyncHold.tooBig => 'files_hold_big',
        FileSyncHold.failed => 'files_hold_failed',
        FileSyncHold.none => null,
      };
      return MarginCard(
        railColor: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Text(
                    sync.userEmail.value ?? '',
                    style: context.text.titleMedium,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.start,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Text(sync.statusLabel, style: context.text.bodySmall),
            if (sync.pending.value > 0 && s != SyncStatus.syncing)
              Text('sync_pending'.trWith({'count': sync.pending.value}), style: context.text.bodySmall),
            if (moving) ...[
              const SizedBox(height: Gap.md),
              Text(
                'files_moving'.trWith({'done': files.done.value + 1, 'total': files.total.value}),
                style: context.text.bodySmall,
              ),
              const SizedBox(height: Gap.xs),
              LinearProgressIndicator(value: files.done.value / files.total.value),
            ] else if (hold != null) ...[
              const SizedBox(height: Gap.xs),
              Text(hold.tr, style: context.text.bodySmall),
            ],
            if (s != SyncStatus.asking) ...[
              const SizedBox(height: Gap.md),
              FilledButton.tonalIcon(
                onPressed: s == SyncStatus.syncing ? null : sync.syncNow,
                icon: const Icon(Icons.sync_rounded),
                label: Text('sync_now'.tr),
              ),
            ],
          ],
        ),
      );
    });
  }
}

/// Signed in with another account than the notes on this phone belong to.
class _WhoseNotes extends StatelessWidget {
  const _WhoseNotes();

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: MarginCard(
        railColor: context.tokens.warning,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('whose_notes'.tr, style: context.text.titleMedium),
            const SizedBox(height: Gap.xs),
            Text('whose_notes_body'.tr, style: context.text.bodyMedium),
            const SizedBox(height: Gap.md),
            FilledButton(onPressed: sync.addNotesHere, child: Text('whose_notes_add'.tr)),
            TextButton(onPressed: sync.signOut, child: Text('sign_out'.tr)),
          ],
        ),
      ),
    );
  }
}

/// A private space was set up here before signing in, and the account has
/// another one.
class _OtherVault extends StatefulWidget {
  const _OtherVault();
  @override
  State<_OtherVault> createState() => _OtherVaultState();
}

class _OtherVaultState extends State<_OtherVault> {
  bool _busy = false;

  Future<void> _join() async {
    final code = await Dialogs.prompt(
      title: 'other_vault_code'.tr,
      help: 'other_vault_code_help'.tr,
      action: 'continue'.tr,
    );
    if (code == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final ok = await Get.find<SyncService>().joinVault(code);
      ok ? Toast.success('other_vault_done'.tr) : Toast.error('recovery_wrong'.tr);
    } catch (_) {
      Toast.error('something_wrong'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.md),
    child: MarginCard(
      railColor: context.tokens.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('other_vault'.tr, style: context.text.titleMedium),
          const SizedBox(height: Gap.xs),
          Text('other_vault_body'.tr, style: context.text.bodyMedium),
          const SizedBox(height: Gap.md),
          FilledButton.tonal(onPressed: _busy ? null : _join, child: Text('other_vault_join'.tr)),
        ],
      ),
    ),
  );
}

class _EmailPrefs extends StatefulWidget {
  const _EmailPrefs();
  @override
  State<_EmailPrefs> createState() => _EmailPrefsState();
}

class _EmailPrefsState extends State<_EmailPrefs> {
  final _api = Get.find<SyncService>().api;
  bool _daily = false, _overdue = false, _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final p = await _api.profile();
      if (!mounted) return;
      setState(() {
        _daily = p?['email_daily'] == true;
        _overdue = p?['email_overdue'] == true;
        _loaded = true;
      });
    } catch (_) {
      // Offline: shown the next time.
    }
  }

  Future<void> _set({bool? daily, bool? overdue}) async {
    final before = (_daily, _overdue);
    setState(() {
      _daily = daily ?? _daily;
      _overdue = overdue ?? _overdue;
    });
    try {
      await _api.saveProfile({
        'email_daily': _daily,
        'email_overdue': _overdue,
        'timezone': (await FlutterTimezone.getLocalTimezone()).identifier,
        'daily_minute': Get.find<SettingsService>().dailySummaryMinute.value,
        'locale': Get.locale?.languageCode == 'ar' ? 'ar' : 'en',
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _daily = before.$1;
        _overdue = before.$2;
      });
      Toast.error('sync_offline_now'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: Gap.xl),
        SectionHeader('email_notifications'.tr),
        Text('email_notifications_desc'.tr, style: context.text.bodySmall),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('email_daily'.tr),
          value: _daily,
          onChanged: (v) => _set(daily: v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('email_overdue'.tr),
          value: _overdue,
          onChanged: (v) => _set(overdue: v),
        ),
      ],
    );
  }
}
