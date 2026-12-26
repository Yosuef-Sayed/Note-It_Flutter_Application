import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:note_it/features/privacy/vault_service.dart';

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
