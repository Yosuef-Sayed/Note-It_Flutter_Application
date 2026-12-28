import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/widgets/paper.dart' show Haptics;
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/brand_mark.dart';
import '../clock/alarm_service.dart';
import '../clock/clock_view.dart';
import 'app_lock.dart';
import 'device_lock.dart';

/// Stands in front of everything while the app is locked. What is behind it
/// stays as it was, but isn't drawn, read out or touched.
class AppLockGate extends StatelessWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Obx(() {
    final locked = AppLock.to.locked.value;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked,
          child: TickerMode(
            enabled: !locked,
            child: ExcludeFocus(excluding: locked, child: child),
          ),
        ),
        if (locked) const _Front(),
      ],
    );
  });
}

class _Front extends StatelessWidget {
  const _Front();
  @override
  Widget build(BuildContext context) =>
      Obx(() => Get.find<AlarmService>().ringing.value == null ? const AppLockScreen() : const AlarmRingPanel());
}

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});
  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> with WidgetsBindingObserver {
  final _lock = AppLock.to;
  LockAnswer? _answer;
  bool _busy = false;

  /// The system asks by itself once each time the app comes to the front.
  /// After "cancel" it takes the button.
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) _once();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The prompt itself can take the app from the front and give it back.
    if (_busy) return;
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _asked = false;
    if (state == AppLifecycleState.resumed) _once();
  }

  void _once() {
    if (_asked || !mounted) return;
    _ask();
  }

  Future<void> _ask() async {
    if (_busy) return;
    _asked = true;
    setState(() => _busy = true);
    final a = await _lock.unlock();
    if (a == LockAnswer.ok) Haptics.success();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _answer = a;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final problem = switch (_answer) {
      LockAnswer.lockedOut => 'app_lock_too_many'.tr,
      LockAnswer.failed => 'app_lock_failed'.tr,
      LockAnswer.none => 'app_lock_gone'.tr,
      _ => null,
    };
    return Scaffold(
      backgroundColor: t.paper,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 76),
                  const SizedBox(height: Gap.xl),
                  Text('app_locked'.tr, textAlign: TextAlign.center, style: context.text.headlineSmall),
                  const SizedBox(height: Gap.sm),
                  Text(
                    problem ?? 'app_locked_desc'.tr,
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(color: problem == null ? t.inkSoft : t.danger),
                  ),
                  const SizedBox(height: Gap.xl),
                  _answer == LockAnswer.none
                      ? FilledButton(onPressed: _lock.giveUp, child: Text('continue'.tr))
                      : FilledButton.icon(
                          onPressed: _busy ? null : _ask,
                          icon: const Icon(Icons.lock_open_rounded),
                          label: Text('unlock'.tr),
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
