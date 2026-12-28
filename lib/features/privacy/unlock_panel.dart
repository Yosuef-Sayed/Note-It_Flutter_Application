import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import 'secret_inputs.dart';
import 'vault_service.dart';
import 'vault_setup_view.dart';

/// The way to anything locked.
abstract final class PrivacyGate {
  /// Opens the private space, setting it up first if needed. False when the
  /// person turned back.
  static Future<bool> ensure() async {
    final v = VaultService.to;
    if (v.isOpen) return true;
    if (!v.exists.value) return await Get.to<bool>(() => const VaultSetupView()) ?? false;
    return await Dialogs.sheet<bool>(
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            child: UnlockPanel(onOpened: () => Get.back(result: true)),
          ),
        ) ??
        false;
  }
}

class UnlockPanel extends StatefulWidget {
  const UnlockPanel({super.key, this.onOpened});
  final VoidCallback? onOpened;
  @override
  State<UnlockPanel> createState() => _UnlockPanelState();
}

class _UnlockPanelState extends State<UnlockPanel> with SingleTickerProviderStateMixin {
  final v = VaultService.to;
  late bool _recovery = v.needsRecovery;
  bool _busy = false;
  String? _error;
  Timer? _tick;
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _watchWait();
    if (!_recovery && !v.rested && (v.method.value == VaultMethod.device || v.quick.value)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _device());
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _shake.dispose();
    _code.dispose();
    super.dispose();
  }

  void _watchWait() {
    _tick?.cancel();
    if (!v.mustWait) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!v.mustWait) timer.cancel();
      setState(() {});
    });
  }

  Future<void> _run(Future<UnlockResult> Function() open, {required String wrong}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await open();
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case UnlockResult.opened:
        Haptics.success();
        widget.onOpened?.call();
      case UnlockResult.wrong:
        Haptics.medium();
        setState(() => _error = wrong);
        unawaited(_shake.forward(from: 0));
        _watchWait();
      case UnlockResult.unavailable:
        if (!v.mustWait) setState(() => _error = (v.quick.value ? 'quick_unavailable' : 'device_lock_changed').tr);
      case UnlockResult.cancelled:
        break;
    }
  }

  Future<void> _device() => _run(() => v.unlockWithDevice('unlock_private_space'.tr), wrong: '');

  Future<void> _useRecovery() async {
    final fresh = v.needsRecovery || v.method.value == VaultMethod.device;
    await _run(() => v.unlockWithRecovery(_code.text), wrong: 'recovery_wrong'.tr);
    // The code is for emergencies: choose a lock that works here.
    if (v.isOpen && fresh) await Get.to<bool>(() => const VaultSetupView(change: true));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, m = v.method.value;
    final wait = v.mustWait ? v.retryAt.value!.difference(DateTime.now()) : null;
    final hint = _recovery
        ? (v.needsRecovery ? 'recovery_needed'.tr : 'recovery_enter'.tr)
        : switch (m) {
            VaultMethod.pin => 'enter_pin'.tr,
            VaultMethod.password => 'enter_password'.tr,
            VaultMethod.pattern => 'draw_pattern'.tr,
            VaultMethod.device => 'use_device_lock'.tr,
          };
    final message = wait != null
        ? 'try_again_in'.trWith({'time': '${wait.inMinutes}:${(wait.inSeconds % 60).toString().padLeft(2, '0')}'})
        : _error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: t.accentSoft, shape: BoxShape.circle),
            child: Icon(Icons.lock_rounded, color: t.accent, size: 30),
          ),
        ),
        const SizedBox(height: Gap.md),
        Text('private_space'.tr, textAlign: TextAlign.center, style: context.text.headlineSmall),
        const SizedBox(height: Gap.xs),
        AnimatedBuilder(
          animation: _shake,
          builder: (_, child) => Transform.translate(
            offset: Offset(_shake.isAnimating ? 9 * (1 - _shake.value) * _wave(_shake.value) : 0, 0),
            child: child,
          ),
          child: Text(
            message ?? hint,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(color: message == null ? t.inkSoft : t.danger),
          ),
        ),
        const SizedBox(height: Gap.lg),
        if (_recovery)
          _recoveryForm(context)
        else if (m == VaultMethod.device)
          FilledButton.icon(
            onPressed: _busy ? null : _device,
            icon: const Icon(Icons.fingerprint_rounded),
            label: Text('unlock'.tr),
          )
        else
          SecretInput(
            method: m,
            length: v.pinLength.value,
            enabled: !_busy && wait == null,
            onDone: (s) => _run(
              () => v.unlock(s),
              wrong: switch (m) {
                VaultMethod.pin => 'wrong_pin'.tr,
                VaultMethod.pattern => 'wrong_pattern'.tr,
                _ => 'wrong_password'.tr,
              },
            ),
          ),
        if (!_recovery && v.quick.value) ...[
          const SizedBox(height: Gap.md),
          Center(
            child: TextButton.icon(
              onPressed: _busy ? null : _device,
              icon: const Icon(Icons.fingerprint_rounded),
              label: Text('quick_unlock'.tr),
            ),
          ),
        ],
        const SizedBox(height: Gap.sm),
        SizedBox(height: 4, child: _busy ? LinearProgressIndicator(borderRadius: BorderRadius.circular(2)) : null),
        if (!v.needsRecovery)
          TextButton(
            onPressed: () => setState(() {
              _recovery = !_recovery;
              _error = null;
            }),
            child: Text(_recovery ? 'back_to_unlock'.tr : 'use_recovery_code'.tr),
          ),
      ],
    );
  }

  static double _wave(double x) => (x * 6 % 2 < 1) ? 1 : -1;

  Widget _recoveryForm(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _code,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        textCapitalization: TextCapitalization.characters,
        // The code is Latin: an Arabic keyboard would be the wrong one.
        keyboardType: TextInputType.visiblePassword,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(hintText: 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX'),
        onSubmitted: (_) => _useRecovery(),
      ),
      const SizedBox(height: Gap.lg),
      FilledButton(onPressed: _busy ? null : _useRecovery, child: Text('unlock'.tr)),
    ],
  );
}
