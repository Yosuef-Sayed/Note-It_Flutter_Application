import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../core/security/vault_crypto.dart';
import 'secret_inputs.dart';
import 'vault_service.dart';

enum _Step { choose, enter, repeat, code }

/// Creates the private space, or with [change] picks another way to open it.
/// Returns true once it's done.
class VaultSetupView extends StatefulWidget {
  const VaultSetupView({super.key, this.change = false});
  final bool change;
  @override
  State<VaultSetupView> createState() => _VaultSetupViewState();
}

class _VaultSetupViewState extends State<VaultSetupView> {
  final v = VaultService.to;
  _Step _step = _Step.choose;
  VaultMethod _method = VaultMethod.pin;
  String _secret = '', _code = '';
  String? _error;
  bool _busy = false;
  late final Future<bool> _device = v.deviceLockAvailable();

  void _go(_Step s) => setState(() {
    _step = s;
    _error = null;
  });

  void _choose(VaultMethod m) {
    _method = m;
    m == VaultMethod.device ? _finish('') : _go(_Step.enter);
  }

  void _entered(String s) {
    if (weakness(_method, s) case final w?) {
      Haptics.medium();
      return setState(() => _error = w);
    }
    _secret = s;
    _go(_Step.repeat);
  }

  void _repeated(String s) {
    if (s == _secret) {
      _finish(s);
      return;
    }
    Haptics.medium();
    _go(_Step.enter);
    setState(() => _error = 'secrets_differ'.tr);
  }

  Future<void> _finish(String secret) async {
    setState(() => _busy = true);
    try {
      final title = 'unlock_private_space'.tr;
      if (widget.change) {
        await v.changeMethod(_method, secret, promptTitle: title);
        Haptics.success();
        Toast.success('lock_changed'.tr, icon: Icons.lock_rounded);
        Get.back(result: true);
        return;
      }
      _code = await v.create(_method, secret, promptTitle: title);
      _secret = '';
      if (mounted) _go(_Step.code);
    } on PlatformException {
      // Turned back at the system's prompt, or it isn't available.
      if (mounted) setState(() => _error = 'device_lock_failed'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // The code can't be shown again, so leaving takes a decision.
    canPop: _step != _Step.code && !_busy,
    onPopInvokedWithResult: (popped, _) async {
      if (popped || _busy) return;
      if (await Dialogs.confirm(title: 'recovery_skip_title'.tr, message: 'recovery_skip_body'.tr, destructive: true)) {
        Get.back(result: true);
      }
    },
    child: Scaffold(
      appBar: AppBar(
        leading: _step == _Step.enter || _step == _Step.repeat
            ? BackButton(onPressed: () => _go(_step == _Step.repeat ? _Step.enter : _Step.choose))
            : null,
        title: Text(widget.change ? 'change_lock'.tr : 'private_space'.tr),
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: Motion.medium,
          child: ListView(
            key: ValueKey(_step),
            padding: const EdgeInsets.all(Gap.xl),
            children: switch (_step) {
              _Step.choose => _chooseStep(context),
              _Step.enter || _Step.repeat => _enterStep(context),
              _Step.code => [RecoveryCodeCard(code: _code, onDone: () => Get.back(result: true))],
            },
          ),
        ),
      ),
    ),
  );

  List<Widget> _chooseStep(BuildContext context) {
    final t = context.tokens;
    return [
      if (!widget.change) ...[
        HighlightTitle('private_intro_title'.tr, style: context.text.headlineMedium),
        const SizedBox(height: Gap.md),
        Text('private_intro_body'.tr, style: context.text.bodyLarge?.copyWith(color: t.inkSoft)),
        const SizedBox(height: Gap.xl),
      ],
      Text('choose_lock'.tr, style: context.text.titleMedium),
      const SizedBox(height: Gap.md),
      if (_error != null) ...[Text(_error!, style: TextStyle(color: t.danger)), const SizedBox(height: Gap.md)],
      FutureBuilder<bool>(
        future: _device,
        builder: (_, s) => Column(
          children: [
            for (final (m, icon, label, desc) in [
              if (s.data ?? false)
                (VaultMethod.device, Icons.fingerprint_rounded, 'lock_device'.tr, 'lock_device_desc'.tr),
              (VaultMethod.pin, Icons.dialpad_rounded, 'lock_pin'.tr, 'lock_pin_desc'.tr),
              (VaultMethod.password, Icons.password_rounded, 'password'.tr, 'lock_password_desc'.tr),
              (VaultMethod.pattern, Icons.pattern_rounded, 'lock_pattern'.tr, 'lock_pattern_desc'.tr),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Pressable(
                  onTap: _busy ? null : () => _choose(m),
                  child: Container(
                    padding: const EdgeInsets.all(Gap.lg),
                    decoration: BoxDecoration(
                      color: t.raised,
                      borderRadius: Radii.card,
                      border: Border.all(color: t.line),
                    ),
                    child: Row(
                      children: [
                        Icon(icon, color: t.accent, size: 28),
                        const SizedBox(width: Gap.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label, style: context.text.titleMedium),
                              const SizedBox(height: 2),
                              Text(desc, style: context.text.bodySmall?.copyWith(color: t.inkSoft)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: t.inkFaint),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _enterStep(BuildContext context) {
    final t = context.tokens, again = _step == _Step.repeat;
    return [
      const SizedBox(height: Gap.lg),
      Text(
        switch (_method) {
          VaultMethod.pin => again ? 'repeat_pin'.tr : 'new_pin'.tr,
          VaultMethod.pattern => again ? 'repeat_pattern'.tr : 'new_pattern'.tr,
          _ => again ? 'repeat_password'.tr : 'new_password'.tr,
        },
        textAlign: TextAlign.center,
        style: context.text.headlineSmall,
      ),
      const SizedBox(height: Gap.sm),
      Text(
        _error ??
            switch (_method) {
              VaultMethod.pin => 'pin_rule'.tr,
              VaultMethod.pattern => 'pattern_rule'.tr,
              _ => 'password_rule'.tr,
            },
        textAlign: TextAlign.center,
        style: context.text.bodyMedium?.copyWith(color: _error == null ? t.inkSoft : t.danger),
      ),
      const SizedBox(height: Gap.xl),
      SecretInput(key: ValueKey(_step), method: _method, enabled: !_busy, onDone: again ? _repeated : _entered),
      const SizedBox(height: Gap.lg),
      if (_busy) const Center(child: CircularProgressIndicator()),
    ];
  }
}

/// Shows a new recovery code and makes sure it was written down.
class RecoveryCodeCard extends StatefulWidget {
  const RecoveryCodeCard({super.key, required this.code, required this.onDone});
  final String code;
  final VoidCallback onDone;
  @override
  State<RecoveryCodeCard> createState() => _RecoveryCodeCardState();
}

class _RecoveryCodeCardState extends State<RecoveryCodeCard> {
  final _last = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _last.dispose();
    super.dispose();
  }

  void _check() {
    // Reading it the same forgiving way as when it's really needed.
    final typed = '${widget.code.substring(0, 24)}${_last.text}';
    if (_last.text.trim().isNotEmpty && VaultCrypto.readRecoveryCode(typed) == widget.code) {
      Haptics.success();
      return widget.onDone();
    }
    Haptics.medium();
    setState(() => _error = 'recovery_check_wrong'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HighlightTitle('recovery_title'.tr, style: context.text.headlineMedium),
        const SizedBox(height: Gap.md),
        Text('recovery_body'.tr, style: context.text.bodyLarge?.copyWith(color: t.inkSoft)),
        const SizedBox(height: Gap.xl),
        Container(
          padding: const EdgeInsets.all(Gap.xl),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: Radii.card,
            border: Border.all(color: t.accent, width: 1.4),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: Gap.lg,
              runSpacing: Gap.sm,
              children: [
                for (final g in widget.code.split('-'))
                  Text(
                    g,
                    style: context.text.titleLarge?.copyWith(
                      fontFamily: 'monospace',
                      letterSpacing: 2.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Gap.md),
        Text('recovery_keep'.tr, style: context.text.bodySmall?.copyWith(color: t.inkSoft)),
        const SizedBox(height: Gap.xl),
        Text('recovery_check'.tr, style: context.text.titleMedium),
        const SizedBox(height: Gap.sm),
        TextField(
          controller: _last,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 5,
          decoration: InputDecoration(errorText: _error, counterText: '', hintText: '•••••'),
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
          onSubmitted: (_) => _check(),
        ),
        const SizedBox(height: Gap.lg),
        FilledButton(onPressed: _check, child: Text('done'.tr)),
      ],
    );
  }
}
