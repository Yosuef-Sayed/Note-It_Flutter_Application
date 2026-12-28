import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as c;
import 'package:cryptography/cryptography.dart' show Mac, SecretBox, SecretBoxAuthenticationError, SecretKeyData;
import 'package:cryptography/dart.dart' show DartAesGcm, DartArgon2id;

import '../../domain/services/note_sealer.dart';

/// The contents don't fit the key, or were changed.
class VaultDamaged implements Exception {
  const VaultDamaged();
}

/// Building blocks of the private space. Everything is AES-256-GCM, which
/// also notices any change to what it encrypted.
abstract final class VaultCrypto {
  static const keyBytes = 32;
  static const _nonce = 12, _tag = 16;

  static const textPrefix = sealedTextPrefix;
  static final _gcm = DartAesGcm();
  static final _random = Random.secure();

  static Uint8List random(int n) => Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

  static Uint8List encrypt(List<int> key, List<int> clear, {List<int> nonce = const [], List<int> aad = const []}) {
    final n = nonce.isEmpty ? random(_nonce) : nonce;
    final box = _gcm.encryptSync(clear, secretKeyData: SecretKeyData(key), nonce: n, aad: aad);
    return Uint8List.fromList([...n, ...box.cipherText, ...box.mac.bytes]);
  }

  static Uint8List decrypt(List<int> key, Uint8List sealed, {List<int> aad = const []}) {
    if (sealed.length < _nonce + _tag) throw const VaultDamaged();
    try {
      return Uint8List.fromList(
        _gcm.decryptSync(
          SecretBox(
            Uint8List.sublistView(sealed, _nonce, sealed.length - _tag),
            nonce: Uint8List.sublistView(sealed, 0, _nonce),
            mac: Mac(Uint8List.sublistView(sealed, sealed.length - _tag)),
          ),
          secretKeyData: SecretKeyData(key),
          aad: aad,
        ),
      );
    } on SecretBoxAuthenticationError {
      throw const VaultDamaged();
    }
  }

  static String sealText(List<int> key, String text) =>
      '$textPrefix${base64Encode(encrypt(key, utf8.encode(text), aad: utf8.encode('text')))}';

  static String openText(List<int> key, String sealed) {
    if (!isSealedText(sealed)) throw const VaultDamaged();
    final Uint8List raw;
    try {
      raw = base64Decode(sealed.substring(textPrefix.length));
    } on FormatException {
      throw const VaultDamaged();
    }
    return utf8.decode(decrypt(key, raw, aad: utf8.encode('text')));
  }

  /// Turns something a person can remember into a key. Argon2id makes every
  /// guess cost memory and time.
  static Future<Uint8List> stretch(String secret, List<int> salt, {int memoryKb = 19456, int rounds = 2}) =>
      Isolate.run(() async {
        final key = await DartArgon2id(
          parallelism: 1,
          memory: memoryKb,
          iterations: rounds,
          hashLength: keyBytes,
          maxIsolates: 0,
        ).deriveKeyFromPassword(password: secret, nonce: salt);
        return Uint8List.fromList(await key.extractBytes());
      });

  /// HKDF-SHA256 with one block of output.
  static Uint8List derive(List<int> material, {required List<int> salt, required String purpose}) {
    final prk = c.Hmac(c.sha256, salt).convert(material).bytes;
    return Uint8List.fromList(c.Hmac(c.sha256, prk).convert([...utf8.encode(purpose), 1]).bytes);
  }

  // ------------------------------------------------------------ recovery

  /// No I, L, O or U: they are misread, or spell things.
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  /// 125 random bits, written the way a person can copy.
  static String newRecoveryCode() {
    final s = List.generate(25, (_) => _alphabet[_random.nextInt(32)]).join();
    return [for (var i = 0; i < 25; i += 5) s.substring(i, i + 5)].join('-');
  }

  /// What was typed, in its normal form; null if it can't be a code.
  static String? readRecoveryCode(String typed) {
    final s = typed
        .toUpperCase()
        // Spaces, any kind of dash, underscore, dot.
        .replaceAll(RegExp(r'[\s\-\u2010-\u2015\u2212_.]'), '')
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    if (s.length != 25 || s.split('').any((ch) => !_alphabet.contains(ch))) return null;
    return [for (var i = 0; i < 25; i += 5) s.substring(i, i + 5)].join('-');
  }

  // --------------------------------------------------------------- files

  static const _magic = [0x4E, 0x49, 0x56, 0x31]; // NIV1
  static const _chunk = 1024 * 1024;

  /// Encrypts a file piece by piece in the background. Each piece knows its
  /// place and whether it is the last, so pieces can't be dropped, repeated
  /// or swapped.
  static Future<void> sealFile(Uint8List key, String from, String to) => Isolate.run(() async {
    final input = await File(from).open(), out = await File(to).open(mode: FileMode.write);
    try {
      final size = await input.length(), prefix = random(8);
      await out.writeFrom([..._magic, ...prefix]);
      var at = 0, n = 0;
      do {
        final piece = await input.read(_chunk);
        at += piece.length;
        final last = at >= size;
        final box = _gcm.encryptSync(
          piece,
          secretKeyData: SecretKeyData(key),
          nonce: [...prefix, ..._uint32(n)],
          aad: [..._uint32(n), last ? 1 : 0],
        );
        await out.writeFrom(box.cipherText);
        await out.writeFrom(box.mac.bytes);
        n++;
        if (last) break;
      } while (true);
      await out.flush();
    } finally {
      await input.close();
      await out.close();
    }
  });

  static Future<void> openFile(Uint8List key, String from, String to) => Isolate.run(() async {
    final input = await File(from).open(), out = await File(to).open(mode: FileMode.write);
    var ok = false;
    try {
      final size = await input.length();
      final head = await input.read(12);
      if (head.length < 12 || [for (var i = 0; i < 4; i++) head[i] == _magic[i]].contains(false)) {
        throw const VaultDamaged();
      }
      var at = 12, n = 0;
      while (true) {
        final piece = await input.read(_chunk + _tag);
        if (piece.length < _tag) throw const VaultDamaged();
        at += piece.length;
        final last = at >= size;
        try {
          await out.writeFrom(
            _gcm.decryptSync(
              SecretBox(
                Uint8List.sublistView(piece, 0, piece.length - _tag),
                nonce: [...head.sublist(4), ..._uint32(n)],
                mac: Mac(Uint8List.sublistView(piece, piece.length - _tag)),
              ),
              secretKeyData: SecretKeyData(key),
              aad: [..._uint32(n), last ? 1 : 0],
            ),
          );
        } on SecretBoxAuthenticationError {
          throw const VaultDamaged();
        }
        n++;
        if (last) break;
      }
      await out.flush();
      ok = true;
    } finally {
      await input.close();
      await out.close();
      // Never leave half of a file that failed its check.
      if (!ok) await File(to).delete();
    }
  });

  static List<int> _uint32(int n) => [n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255];
}
