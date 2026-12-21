import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../synchronization/sync_service.dart';

class AccountView extends StatelessWidget {
  const AccountView({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>();
    return Scaffold(
      appBar: AppBar(title: Text('account_sync'.tr)),
      body: !sync.configured
          ? EmptyState(
              illustration: Illustration.sync,
              title: 'sync_title'.tr,
              body: 'sync_not_configured'.tr,
            )
          : Obx(
              () => sync.userEmail.value == null
                  ? const _AuthForm()
                  : const _SyncPanel(),
            ),
    );
  }
}

class _SyncPanel extends StatelessWidget {
  const _SyncPanel();

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncService>();
    final t = context.tokens;
    return Obx(() {
      final st = sync.status.value;
      final color = switch (st) {
        SyncStatus.idle => t.success,
        SyncStatus.syncing => t.accent,
        SyncStatus.error || SyncStatus.offline => t.warning,
        SyncStatus.off => t.inkFaint,
      };
      return ListView(
        padding: const EdgeInsets.all(Gap.xl),
        children: [
          MarginCard(
            railColor: color,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      st == SyncStatus.syncing
                          ? Icons.sync_rounded
                          : Icons.cloud_done_outlined,
                      color: color,
                    ),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Text(
                        sync.userEmail.value ?? '',
                        style: context.text.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.sm),
                Text(sync.statusLabel, style: context.text.bodySmall),
                if (sync.pending.value > 0)
                  Text(
                    'sync_pending'.trWith({'count': sync.pending.value}),
                    style: context.text.bodySmall,
                  ),
                const SizedBox(height: Gap.md),
                FilledButton.tonalIcon(
                  onPressed: st == SyncStatus.syncing ? null : sync.syncNow,
                  icon: const Icon(Icons.sync_rounded),
                  label: Text('sync_now'.tr),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),
          SectionHeader('what_syncs'.tr),
          ListTile(
            leading: Icon(Icons.check_circle_rounded, color: t.success),
            title: Text('what_syncs_free'.tr),
          ),
          ListTile(
            leading: Icon(Icons.lock_outline_rounded, color: t.inkFaint),
            title: Text('what_syncs_media'.tr),
          ),
          ListTile(
            leading: Icon(Icons.perm_media_outlined, color: t.accent),
            title: Text('media_sync'.tr),
            subtitle: Text('media_sync_desc'.tr),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Get.toNamed(Routes.purchase),
          ),
          const _EmailPrefs(),
          const SizedBox(height: Gap.xl),
          OutlinedButton.icon(
            onPressed: () async {
              if (await Dialogs.confirm(
                title: 'sign_out'.tr,
                message: 'sign_out_confirm'.tr,
              ))
                await sync.signOut();
            },
            icon: const Icon(Icons.logout_rounded),
            label: Text('sign_out'.tr),
          ),
          TextButton(
            onPressed: () async {
              if (!await Dialogs.confirm(
                title: 'delete_account'.tr,
                message: 'delete_account_confirm'.tr,
                destructive: true,
              ))
                return;
              try {
                await sync.deleteAccount();
                Toast.show('deleted'.tr);
              } catch (_) {
                Toast.show('something_wrong'.tr);
              }
            },
            child: Text('delete_account'.tr, style: TextStyle(color: t.danger)),
          ),
        ],
      );
    });
  }
}

class _AuthForm extends StatefulWidget {
  const _AuthForm();
  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final sync = Get.find<SyncService>();
    try {
      if (_signUp) {
        await sync.signUp(_email.text, _password.text);
        Toast.show('check_email_confirm'.tr);
        setState(() => _signUp = false);
      } else {
        await sync.signIn(_email.text, _password.text);
      }
    } on AuthException catch (e) {
      // Supabase messages are generic (no account enumeration).
      Toast.show(e.message);
    } catch (_) {
      Toast.show('sync_status_offline'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(Gap.xl),
        children: [
          const Center(child: IllustrationView(Illustration.sync, size: 130)),
          const SizedBox(height: Gap.lg),
          Text(
            _signUp ? 'sign_up'.tr : 'sign_in'.tr,
            style: context.text.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.sm),
          Text(
            'account_optional'.tr,
            style: context.text.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.xxl),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'email'.tr,
              prefixIcon: const Icon(Icons.alternate_email_rounded),
            ),
            validator: (v) =>
                RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '')
                ? null
                : 'invalid_email'.tr,
          ),
          const SizedBox(height: Gap.md),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            autofillHints: [
              _signUp ? AutofillHints.newPassword : AutofillHints.password,
            ],
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'password'.tr,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (v) =>
                (v ?? '').length >= 8 ? null : 'password_short'.tr,
          ),
          if (_signUp) ...[
            const SizedBox(height: Gap.md),
            TextFormField(
              controller: _confirm,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: 'password_confirm'.tr,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
              ),
              validator: (v) =>
                  v == _password.text ? null : 'passwords_mismatch'.tr,
            ),
          ],
          const SizedBox(height: Gap.xl),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_signUp ? 'sign_up'.tr : 'sign_in'.tr),
          ),
          if (!_signUp)
            TextButton(
              onPressed: () async {
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                    .hasMatch(_email.text.trim())) {
                  Toast.show('invalid_email'.tr);
                  return;
                }
                try {
                  await Get.find<SyncService>().resetPassword(_email.text);
                } catch (_) {}
                Toast.show('reset_sent'.tr);
              },
              child: Text('forgot_password'.tr),
            ),
          TextButton(
            onPressed: () => setState(() => _signUp = !_signUp),
            child: Text(
              _signUp ? 'have_account'.tr : 'no_account'.tr,
              style: TextStyle(color: t.accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmailPrefs extends StatefulWidget {
  const _EmailPrefs();
  @override
  State<_EmailPrefs> createState() => _EmailPrefsState();
}

class _EmailPrefsState extends State<_EmailPrefs> {
  bool _daily = false;
  bool _overdue = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Get.find<SyncService>()
        .emailPrefs()
        .then((p) {
          if (!mounted) return;
          setState(() {
            _daily = p?['email_daily'] == true;
            _overdue = p?['email_overdue'] == true;
            _loaded = true;
          });
        })
        .catchError((_) {
          if (mounted) setState(() => _loaded = true);
        });
  }

  Future<void> _save() async {
    final settings = Get.find<SettingsService>();
    try {
      await Get.find<SyncService>().setEmailPrefs(
        daily: _daily,
        overdue: _overdue,
        timezone: await FlutterTimezone.getLocalTimezone().then(
          (t) => t.identifier,
        ),
        dailyMinute: settings.dailySummaryMinute.value,
      );
    } catch (_) {
      Toast.show('sync_status_offline'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader('email_notifications'.tr),
        Text('email_notifications_desc'.tr, style: context.text.bodySmall),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('email_daily'.tr),
          value: _daily,
          onChanged: (v) {
            setState(() => _daily = v);
            _save();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('email_overdue'.tr),
          value: _overdue,
          onChanged: (v) {
            setState(() => _overdue = v);
            _save();
          },
        ),
      ],
    );
  }
}
