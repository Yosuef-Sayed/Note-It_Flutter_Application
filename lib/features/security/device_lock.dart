import 'package:flutter/services.dart';

/// What the phone says about its fingerprint or face.
enum BiometricState { ready, notSetUp, busy, denied, missing }

/// What came of asking. [none]: the phone has no lock of its own.
enum LockAnswer { ok, cancelled, lockedOut, none, failed }

class DeviceLockInfo {
  const DeviceLockInfo({
    this.secure = false,
    this.biometric = BiometricState.missing,
    this.fingerprint = false,
    this.face = false,
    this.keys = false,
  });

  /// It has a PIN, pattern or password.
  final bool secure;
  final BiometricState biometric;

  /// Which sensors it has, whether or not apps may use them.
  final bool fingerprint, face;

  /// Keys can be kept behind this lock (see [VaultMethod.device]).
  final bool keys;

  bool get biometricReady => secure && biometric == BiometricState.ready;
}

/// The phone's own lock, asked through Android's BiometricPrompt or Apple's
/// LocalAuthentication. The app never sees the fingerprint, face or PIN.
class DeviceLock {
  const DeviceLock();
  static const _system = MethodChannel('nauta/system');

  Future<DeviceLockInfo> info() async {
    final m = await _call<Map<Object?, Object?>>('deviceLock');
    if (m == null) return const DeviceLockInfo();
    return DeviceLockInfo(
      secure: m['secure'] == true,
      biometric: BiometricState.values.asNameMap()[m['biometric']] ?? BiometricState.missing,
      fingerprint: m['fingerprint'] == true,
      face: m['face'] == true,
      keys: m['keys'] == true,
    );
  }

  Future<LockAnswer> ask({required String title, String? reason, bool biometrics = true}) async {
    final a = await _call<String>('askDeviceLock', {'title': title, 'reason': reason, 'biometrics': biometrics});
    return LockAnswer.values.asNameMap()[a] ?? LockAnswer.failed;
  }

  /// The phone's settings, where a lock or fingerprint is set up.
  Future<void> openSettings({bool biometrics = false}) => _call<Object>('openLockSettings', biometrics);

  /// Keeps the app's contents out of the list of recent apps.
  Future<void> shieldPreview(bool on) => _call<Object>('shieldPreview', on);

  static Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _system.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
