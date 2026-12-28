import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/illustrations.dart';
import '../synchronization/cloud_api.dart';
import '../synchronization/sync_service.dart';

/// Signing in and signing up are the same two steps: an email address, then
/// the code sent to it. There is no password to choose, forget or lose.
class SignInForm extends StatefulWidget {
  const SignInForm({super.key, this.signUp = false});
  final bool signUp;

  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  final _api = Get.find<SyncService>().api;
  final _email = TextEditingController(), _code = TextEditingController();

  /// Where the code went; null while the address is still being typed.
  String? _sentTo;
  String? _error;
  bool _busy = false;

  /// Seconds until another code can be asked for.
  int _wait = 0;
  Timer? _tick;

  /// Codes have six to ten digits: the project's settings decide.
  static const _shortestCode = 6;

  @override
  void dispose() {
    _tick?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _try(Future<void> Function() f) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      _error = switch (_api.problem(e)) {
        CloudProblem.offline => 'sync_offline_now',
        CloudProblem.wrongCode => 'code_wrong',
        CloudProblem.tooOften => 'code_too_often',
        CloudProblem.badEmail => 'invalid_email',
        CloudProblem.other => 'something_wrong',
      }.tr;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final to = _sentTo ?? _email.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(to)) {
      setState(() => _error = 'invalid_email'.tr);
      return;
    }
    await _try(() async {
      await _api.sendCode(to);
      if (!mounted) return;
      _sentTo = to;
      _code.clear();
      _wait = 60;
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() => _wait--);
        if (_wait <= 0) t.cancel();
      });
    });
  }

  Future<void> _enter() async {
    final code = _code.text.trim();
    if (code.length < _shortestCode) {
      setState(() => _error = (code.isEmpty ? 'code_required' : 'code_short').tr);
      return;
    }
    // On success the account screen replaces this form by itself.
    await _try(() => _api.enterCode(_sentTo!, code));
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sentTo;
    return ListView(
      padding: const EdgeInsets.all(Gap.xl),
      children: [
        const Center(child: IllustrationView(Illustration.sync, size: 130)),
        const SizedBox(height: Gap.lg),
        Text(
          (sent != null
                  ? 'code_title'
                  : widget.signUp
                  ? 'sign_up'
                  : 'sign_in')
              .tr,
          style: context.text.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Gap.sm),
        Text(
          sent != null ? 'code_sent'.trWith({'email': '\u2066$sent\u2069'}) : 'sign_in_how'.tr,
          style: context.text.bodyMedium?.copyWith(color: context.tokens.inkSoft),
          textAlign: TextAlign.center,
        ),
        if (sent == null && Get.find<SyncService>().sessionEnded.value) ...[
          const SizedBox(height: Gap.md),
          Text('session_ended'.tr, style: context.text.bodyMedium, textAlign: TextAlign.center),
        ],
        const SizedBox(height: Gap.xxl),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium,
          switchInCurve: Motion.stroke,
          child: sent == null ? _emailField() : _codeField(context),
        ),
        const SizedBox(height: Gap.lg),
        FilledButton(
          onPressed: _busy ? null : (sent == null ? _send : _enter),
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text((sent == null ? 'code_send' : 'continue').tr),
        ),
        if (sent != null) ...[
          const SizedBox(height: Gap.sm),
          TextButton(
            onPressed: _wait > 0 || _busy ? null : _send,
            child: Text(_wait > 0 ? 'code_again_in'.trWith({'seconds': _wait}) : 'code_again'.tr),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _sentTo = null;
                    _error = null;
                  }),
            child: Text('code_other_email'.tr),
          ),
        ],
        const SizedBox(height: Gap.lg),
        Text('account_optional'.tr, style: context.text.bodySmall, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _emailField() => TextField(
    key: const ValueKey('email'),
    controller: _email,
    autofocus: true,
    keyboardType: TextInputType.emailAddress,
    textInputAction: TextInputAction.send,
    autofillHints: const [AutofillHints.email],
    autocorrect: false,
    textDirection: TextDirection.ltr,
    decoration: InputDecoration(
      labelText: 'email'.tr,
      prefixIcon: const Icon(Icons.alternate_email_rounded),
      errorText: _error,
      errorMaxLines: 3,
    ),
    onSubmitted: (_) => _send(),
  );

  Widget _codeField(BuildContext context) => TextField(
    key: const ValueKey('code'),
    controller: _code,
    autofocus: true,
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.done,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [_Digits(), LengthLimitingTextInputFormatter(10)],
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    style: context.text.headlineMedium?.copyWith(letterSpacing: 10, fontFeatures: const [FontFeature.tabularFigures()]),
    decoration: InputDecoration(labelText: 'code_field'.tr, errorText: _error, errorMaxLines: 3),
    onSubmitted: (_) => _enter(),
  );
}

/// Digits only, typed on any keyboard: ١٢٣ counts as 123.
class _Digits extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    final text = [
      for (final c in value.text.runes)
        if (c >= 0x30 && c <= 0x39)
          c - 0x30
        else if (c >= 0x660 && c <= 0x669)
          c - 0x660
        else if (c >= 0x6F0 && c <= 0x6F9)
          c - 0x6F0,
    ].join();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
