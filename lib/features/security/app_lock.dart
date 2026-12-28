import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/utils/errand.dart';
import '../../data/database/app_database.dart';
import 'device_lock.dart';

/// Asks for the phone's lock before anything in the app is shown.
///
/// This keeps out somebody who holds the phone while it is unlocked. Locked
/// notes are something else (see VaultService): they are encrypted, and stay
/// so whether or not this is on.
class AppLock extends GetxService with WidgetsBindingObserver {
  AppLock(this._db, {this.device = const DeviceLock(), DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  static AppLock get to => Get.find();

  final AppDatabase _db;
  final DeviceLock device;
  final DateTime Function() _now;

  static const _on = 'lock.app', _after = 'lock.after', _finger = 'lock.biometrics';

  /// Seconds away before it locks; 0 = at once.
  static const choices = [0, 30, 60, 300, 900];

  /// Open and untouched, it locks as well, but never sooner than this.
  static const leastIdle = Duration(minutes: 5);

  final enabled = false.obs;
  final locked = false.obs;
  final after = 60.obs;

  /// Offers a fingerprint or face. The phone's PIN, pattern or password
  /// always works.
  final biometrics = true.obs;

  /// Something is going on that is watched or spoken to rather than touched,
  /// such as a recording: doing nothing isn't being away then.
  final busy = <bool Function()>[];

  DateTime? _left;
  bool _errand = false;
  Timer? _idle;
  int _asking = 0;
  final _waiting = <VoidCallback>[];

  /// The app always starts locked: whoever closed it may not be who opens it.
  void apply(Map<String, String> kv) {
    enabled.value = kv[_on] == 'true';
    biometrics.value = kv[_finger] != 'false';
    final s = int.tryParse(kv[_after] ?? '');
    after.value = choices.contains(s) ? s! : 60;
    locked.value = enabled.value;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _idle?.cancel();
    super.onClose();
  }

  /// Once the system can be talked to.
  Future<void> begin() => device.shieldPreview(enabled.value);

  /// Runs [action] now, or as soon as the app is unlocked.
  void whenOpen(VoidCallback action) => locked.value ? _waiting.add(action) : action();

  /// Runs [prompt] while leaving the app doesn't count: the system's own page
  /// for a PIN covers the app as another app would.
  Future<T> during<T>(Future<T> Function() prompt) async {
    _asking++;
    try {
      return await prompt();
    } finally {
      _asking--;
      _left = null;
      _arm();
    }
  }

  Future<LockAnswer> _ask(String title) => during(() => device.ask(title: title, biometrics: biometrics.value));

  /// On and off both take the phone's lock: on, to know that it works before
  /// it stands in the way; off, so that nobody else can.
  Future<LockAnswer> setEnabled(bool on) async {
    if (on == enabled.value) return LockAnswer.ok;
    final a = await _ask((on ? 'app_lock_on_ask' : 'app_lock_off_ask').tr);
    // Whoever took the phone's lock away had to know it.
    if (a != LockAnswer.ok && !(a == LockAnswer.none && !on)) return a;
    await _set(on);
    return LockAnswer.ok;
  }

  Future<void> _set(bool on) async {
    enabled.value = on;
    _arm();
    await _db.setKv(_on, '$on');
    await device.shieldPreview(on);
  }

  Future<void> setAfter(int seconds) async {
    after.value = seconds;
    _arm();
    await _db.setKv(_after, '$seconds');
  }

  Future<void> setBiometrics(bool on) async {
    biometrics.value = on;
    await _db.setKv(_finger, '$on');
  }

  Future<LockAnswer> unlock() async {
    if (!locked.value || _asking > 0) return LockAnswer.cancelled;
    final a = await _ask('app_lock_ask'.tr);
    if (a == LockAnswer.ok) _open();
    return a;
  }

  /// The phone has no lock any more, so there is nothing to ask for. Only its
  /// owner can have removed it; the app's lock goes with it.
  Future<void> giveUp() async {
    if ((await device.info()).secure) return;
    await _set(false);
    _open();
  }

  void _open() {
    locked.value = false;
    _arm();
    final todo = [..._waiting];
    _waiting.clear();
    for (final f in todo) {
      f();
    }
  }

  void lock() {
    if (!enabled.value || locked.value) return;
    _idle?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    locked.value = true;
  }

  // -------------------------------------------------------- leaving, resting

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!enabled.value || locked.value || _asking > 0) return;
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        // Coming back passes through "hidden" too.
        if (_left != null) return;
        _left = _now();
        _idle?.cancel();
        _errand = Errand.running;
        if (after.value == 0 && !_errand) lock();
      // Before the first new picture is drawn, not after.
      case AppLifecycleState.inactive || AppLifecycleState.resumed:
        final left = _left;
        if (left == null) return;
        _left = null;
        final away = _now().difference(left);
        // A clock that was turned back doesn't keep it open.
        final limit = Errand.limit(Duration(seconds: after.value), errand: _errand);
        away.isNegative || away >= limit ? lock() : _arm();
      case AppLifecycleState.detached:
        break;
    }
  }

  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent) _arm();
  }

  void _arm() {
    _idle?.cancel();
    if (!enabled.value || locked.value) return;
    final chosen = Duration(seconds: after.value);
    _idle = Timer(chosen > leastIdle ? chosen : leastIdle, _rested);
  }

  void _rested() {
    // Touches on the keyboard aren't seen here, so a keyboard that is up
    // means somebody is typing.
    final typing = WidgetsBinding.instance.platformDispatcher.views.any((v) => v.viewInsets.bottom > 0);
    typing || _asking > 0 || busy.any((b) => b()) ? _arm() : lock();
  }

  // -------------------------------------------------------------------- back

  /// Back while locked leaves the app, instead of closing hidden pages.
  @override
  Future<bool> didPopRoute() async {
    if (!locked.value) return false;
    await SystemNavigator.pop();
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) => locked.value;

  @override
  void handleCommitBackGesture() => unawaited(SystemNavigator.pop());
}
