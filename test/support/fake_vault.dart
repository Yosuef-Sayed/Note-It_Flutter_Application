import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/security/device_lock.dart';

class FakeKeys implements VaultKeyStore {
  final plain = <String, String>{}, locked = <String, String>{};
  PlatformException? refuse;
  @override
  Future<String?> read(String key) async => plain[key];
  @override
  Future<void> write(String key, String value) async => plain[key] = value;
  @override
  Future<void> delete(String key) async => plain.remove(key);
  @override
  Future<bool> canUseDeviceLock() async => true;
  @override
  Future<String?> readBehindLock(String key, String title) async => refuse == null ? locked[key] : throw refuse!;
  @override
  Future<void> writeBehindLock(String key, String value, String title) async => locked[key] = value;
  @override
  Future<void> deleteBehindLock(String key) async => locked.remove(key);
}

/// Argon2id is slow on purpose; its own test covers it.
Future<Uint8List> quick(String s, List<int> salt) async =>
    Uint8List.fromList(sha256.convert([...utf8.encode(s), ...salt]).bytes);

/// A phone with a lock, where the person answers as told.
class FakeLock extends DeviceLock {
  LockAnswer answer = LockAnswer.ok;
  DeviceLockInfo phone = const DeviceLockInfo(
    secure: true,
    biometric: BiometricState.ready,
    fingerprint: true,
    keys: true,
  );
  final asked = <({String title, bool biometrics})>[];
  bool? preview;
  int settings = 0;

  /// What happens to the app while the system's prompt is up.
  void Function()? meanwhile;

  @override
  Future<DeviceLockInfo> info() async => phone;
  @override
  Future<LockAnswer> ask({required String title, String? reason, bool biometrics = true}) async {
    asked.add((title: title, biometrics: biometrics));
    meanwhile?.call();
    return phone.secure ? answer : LockAnswer.none;
  }

  @override
  Future<void> openSettings({bool biometrics = false}) async => settings++;
  @override
  Future<void> shieldPreview(bool on) async => preview = on;
}
