import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../plans/plan.dart';
import '../plans/plan_service.dart';
import '../plans/usage_card.dart';
import '../privacy/vault_service.dart';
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
          if (sync.status.value == SyncStatus.asking) const _Connect() else const _When(),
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
          const _FilesToo(),
          if (plan.mediaLimit > 0 && sync.withFiles.value)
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
            Text(sync.statusLabel, style: context.text.titleSmall),
            if (s != SyncStatus.asking)
              Text(
                sync.lastSynced.value == null
                    ? 'never_synced'.tr
                    : 'last_synced'.trWith({'time': Fmt.ago(sync.lastSynced.value!)}),
                style: context.text.bodySmall,
              ),
            if (sync.pending.value > 0 && s != SyncStatus.syncing && s != SyncStatus.asking)
              Text('sync_pending'.trCount(sync.pending.value), style: context.text.bodySmall),
            if (sync.refused.value > 0 && s != SyncStatus.syncing)
              Text('sync_refused'.trCount(sync.refused.value), style: context.text.bodySmall),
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
                onPressed: s == SyncStatus.syncing ? null : sync.syncByHand,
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

/// The first time this phone and this account meet, with notes on the phone.
/// Says what each choice does before anything is sent or replaced.
class _Connect extends StatefulWidget {
  const _Connect();
  @override
  State<_Connect> createState() => _ConnectState();
}

class _ConnectState extends State<_Connect> {
  final _sync = Get.find<SyncService>();
  Contents? _here, _there;
  bool _unknown = false, _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    setState(() => _unknown = false);
    try {
      final here = await _sync.contentsHere(), there = await _sync.contentsInAccount();
      if (!mounted) return;
      setState(() {
        _here = here;
        _there = there;
      });
    } catch (_) {
      if (mounted) setState(() => _unknown = true);
    }
  }

  Future<void> _do(Future<void> Function() choice) async {
    setState(() => _busy = true);
    try {
      await choice();
    } catch (e) {
      if (kDebugMode) debugPrint('connecting failed: $e');
      Toast.error('connect_failed'.tr);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _replace() async {
    final private = VaultService.to.exists.value;
    if (await Dialogs.confirm(
      title: 'connect_replace'.tr,
      message: [
        'connect_replace_confirm'.trWith({'here': _list(_here!)}),
        if (private) 'connect_replace_private'.tr,
      ].join('\n\n'),
      confirmLabel: 'connect_replace_go'.tr,
      destructive: true,
    )) {
      await _do(_sync.useAccountOnly);
    }
  }

  static String _list(Contents c) => c.all == 0
      ? 'connect_nothing'.tr
      : [
          if (c.notes > 0) 'n_notes'.trCount(c.notes),
          if (c.tasks > 0) 'n_tasks'.trCount(c.tasks),
          if (c.cards > 0) 'cards_count'.trCount(c.cards),
          if (c.others > 0) 'n_others'.trCount(c.others),
        ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, here = _here, there = _there;
    Widget side(IconData icon, String title, Contents? c) => Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: t.accent),
          const SizedBox(width: Gap.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall),
                Text(c == null ? '…' : _list(c), style: context.text.bodySmall),
                if (c?.changedAt case final d?)
                  Text('connect_changed'.trWith({'time': Fmt.ago(d)}), style: context.text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
    Widget choice(IconData icon, String title, String body, VoidCallback? onTap) => Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: Opacity(
        opacity: onTap == null ? 0.55 : 1,
        child: MarginCard(
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: t.accent),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleMedium),
                    const SizedBox(height: Gap.xs),
                    Text(body, style: context.text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('connect_title'.tr, style: context.text.titleLarge),
          const SizedBox(height: Gap.xs),
          Text(
            [if (_sync.otherAccount.value) 'connect_other'.tr, 'connect_body'.tr].join(' '),
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: Gap.lg),
          side(Icons.phone_android_rounded, 'connect_here'.tr, here),
          if (!_unknown) side(Icons.cloud_outlined, 'connect_there'.tr, there),
          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.xl),
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: Gap.md),
                  Text('connect_working'.tr, style: context.text.bodyMedium, textAlign: TextAlign.center),
                ],
              ),
            )
          else if (_unknown) ...[
            Text('connect_unknown'.tr, style: context.text.bodyMedium),
            const SizedBox(height: Gap.sm),
            OutlinedButton(onPressed: _look, child: Text('retry'.tr)),
          ] else ...[
            const _FilesToo(),
            choice(
              Icons.merge_rounded,
              'connect_keep'.tr,
              'connect_keep_body'.tr,
              there == null ? null : () => _do(_sync.keepAndAdd),
            ),
            choice(
              Icons.cloud_download_outlined,
              'connect_replace'.tr,
              (there != null && there.all == 0 ? 'connect_replace_empty' : 'connect_replace_body').tr,
              there == null || there.all == 0 ? null : _replace,
            ),
          ],
        ],
      ),
    );
  }
}

/// Files are bigger and more personal than notes, so they have a switch of
/// their own. It is on screen before anything is sent.
class _FilesToo extends StatelessWidget {
  const _FilesToo();

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>();
    return Obx(
      () => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('what_syncs_files'.tr),
        subtitle: Text(
          sync.withFiles.value
              ? 'what_syncs_files_limit'.trWith({'size': Fmt.bytes(Plan.maxFileBytes)})
              : 'what_syncs_files_off'.tr,
        ),
        value: sync.withFiles.value,
        onChanged: sync.setWithFiles,
      ),
    );
  }
}

/// Whether and how often to sync without being asked.
class _When extends StatelessWidget {
  const _When();

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl),
      child: Obx(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader('sync_when'.tr),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('sync_automatic'.tr),
              subtitle: Text((sync.automatic.value ? 'sync_automatic_on' : 'sync_automatic_off').tr),
              value: sync.automatic.value,
              onChanged: sync.setAutomatic,
            ),
            if (sync.automatic.value)
              Wrap(
                spacing: Gap.sm,
                children: [
                  for (final p in SyncPace.values)
                    ChoiceChip(
                      label: Text('sync_pace_${p.name}'.tr),
                      selected: sync.pace.value == p,
                      onSelected: (_) => sync.setPace(p),
                    ),
                ],
              ),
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
