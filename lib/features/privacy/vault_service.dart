import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../core/security/vault_crypto.dart';
import '../../core/services/file_storage.dart';
import '../../core/utils/errand.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/note_sealer.dart';
import '../security/app_lock.dart';
import '../security/device_lock.dart';
import 'vault_move.dart';

enum VaultMethod { device, pin, password, pattern }

enum UnlockResult { opened, wrong, cancelled, unavailable }

/// Whether the person turned the system's prompt away themselves (Android:
/// 5, 10 and 13; Apple: -128). Anything else went wrong before or during it.
bool promptCancelled(PlatformException e) {
  final text = '${e.code} ${e.message}'.toLowerCase();
  return text.contains('cancel') || text.contains('-128') || RegExp(r'error \[(5|10|13)\]').hasMatch(text);
}

/// Where the pieces that never leave this device are kept. A fake stands in
/// for it in tests.
abstract interface class VaultKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  /// The same, behind the phone's own lock: the system asks for a
  /// fingerprint, face or screen lock, and only then hands over the key.
  Future<bool> canUseDeviceLock();
  Future<String?> readBehindLock(String key, String title);
  Future<void> writeBehindLock(String key, String value, String title);
  Future<void> deleteBehindLock(String key);
}

class PlatformVaultKeyStore implements VaultKeyStore {
  static const _plain = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false, storageNamespace: 'note_it_vault'),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device, synchronizable: false),
  );

  FlutterSecureStorage _locked(String title) => FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      resetOnError: false,
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      storageNamespace: 'note_it_vault_lock',
      biometricPromptTitle: title,
    ),
    iOptions: const IOSOptions(
      accessibility: KeychainAccessibility.passcode,
      synchronizable: false,
      accountName: 'note_it_vault_lock',
      accessControlFlags: [AccessControlFlag.userPresence],
    ),
  );

  @override
  Future<String?> read(String key) => _plain.read(key: key);
  @override
  Future<void> write(String key, String value) => _plain.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _plain.delete(key: key);

  @override
  Future<bool> canUseDeviceLock() async => (await const DeviceLock().info()).keys;

  @override
  Future<String?> readBehindLock(String key, String title) => _locked(title).read(key: key);
  @override
  Future<void> writeBehindLock(String key, String value, String title) => _locked(title).write(key: key, value: value);
  @override
  Future<void> deleteBehindLock(String key) => _locked('').delete(key: key);
}

/// The private space: one random key encrypts every locked note. That key is
/// stored only in wrapped form -
///
///  * by a PIN, password or pattern (Argon2id) mixed with a secret that stays
///    in this phone's keystore, so a copied database can't be guessed at;
///  * or by the phone's own lock;
///  * and always by a recovery code shown once, which also opens a backup on
///    another phone.
///
/// While closed, the key isn't in memory and the notes are unreadable to the
/// app itself.
class VaultService extends GetxService with WidgetsBindingObserver implements NoteSealer {
  VaultService(
    this._db,
    this._files, {
    VaultKeyStore? keys,
    this.stretch = VaultCrypto.stretch,
    DateTime Function()? clock,
  }) : _keys = keys ?? PlatformVaultKeyStore(),
       _now = clock ?? DateTime.now;

  static VaultService get to => Get.find();

  final AppDatabase _db;
  final FileStorage _files;
  final VaultKeyStore _keys;
  final Future<Uint8List> Function(String secret, List<int> salt) stretch;
  final DateTime Function() _now;

  static const _record = 'vault.record', _fails = 'vault.fails', _wait = 'vault.retryAt', _auto = 'vault.autoLock';
  static const _discreet = 'vault.discreet', _onClose = 'vault.lockOnClose';
  static const _pepper = 'vault.pepper', _lockKey = 'vault.key';

  /// Wrong attempts before waiting begins.
  static const freeAttempts = 5;

  final exists = false.obs;
  final open = false.obs;
  final method = VaultMethod.pin.obs;

  /// Length of the PIN, to know when it is complete; 0 for other methods.
  final pinLength = 0.obs;

  /// Minutes until the space closes after leaving it or the app, and after
  /// the last touch while it is on screen; 0 = at once.
  final autoLock = 1.obs;

  /// Opens with a fingerprint or face as well. The PIN, password or pattern
  /// stays the way in when that doesn't work.
  final quick = false.obs;

  /// Not offered among the tools once it exists; the owner knows where it is.
  final discreet = true.obs;
  bool get showsUp => !exists.value || !discreet.value;

  /// Closing a locked note locks it again, however long the space would have
  /// stayed open.
  final lockOnClose = false.obs;

  /// Set while the space has just locked behind a closed note: whoever closed
  /// it is done, so the phone's lock isn't asked for until they say so.
  bool rested = false;
  final retryAt = Rxn<DateTime>();

  Uint8List? _key;
  Map<String, Object?> _data = {};
  DateTime? _left;
  Timer? _timer;

  /// Editors save here before the key is gone.
  final beforeLock = <Future<void> Function()>[];

  /// Things that need the key and had to wait for it.
  final whenOpened = <Future<void> Function()>[];

  void apply(Map<String, String> kv) {
    try {
      _data = (jsonDecode(kv[_record] ?? '{}') as Map).cast<String, Object?>();
    } on FormatException {
      _data = {};
    }
    exists.value = _data['recovery'] is String;
    method.value = VaultMethod.values.asNameMap()[_data['method']] ?? VaultMethod.pin;
    pinLength.value = _data['length'] is int ? _data['length']! as int : 0;
    quick.value = _data['quick'] == true;
    autoLock.value = int.tryParse(kv[_auto] ?? '') ?? 1;
    discreet.value = kv[_discreet] != 'false';
    lockOnClose.value = kv[_onClose] == 'true';
    retryAt.value = DateTime.tryParse(kv[_wait] ?? '');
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
    _timer?.cancel();
    super.onClose();
  }

  // -------------------------------------------------------------- sealing

  @override
  bool get isOpen => _key != null;

  Uint8List get _need => _key ?? (throw const PrivateSpaceClosed());

  @override
  String seal(String text) => VaultCrypto.sealText(_need, text);

  @override
  String? unseal(String sealed) {
    final k = _key;
    if (k == null) return null;
    try {
      return VaultCrypto.openText(k, sealed);
    } on VaultDamaged {
      return null;
    }
  }

  @override
  Future<void> sealFile(String from, String to) => VaultCrypto.sealFile(_need, from, to);
  @override
  Future<void> unsealFile(String from, String to) => VaultCrypto.openFile(_need, from, to);

  // ---------------------------------------------------------------- setup

  /// Came from a backup or another phone: only its recovery code opens it
  /// until a lock is chosen here.
  bool get needsRecovery => method.value != VaultMethod.device && _data['wrapped'] is! String;

  /// What a backup carries. Useless without the recovery code: the PIN and
  /// the phone's lock only work on this phone.
  Map<String, Object?>? get portable => exists.value
      ? {
          for (final k in const ['v', 'id', 'recoverySalt', 'recovery']) k: _data[k],
        }
      : null;

  String? get id => _data['id'] as String?;

  static bool isPortable(Object? v) =>
      v is Map && v['id'] is String && v['recoverySalt'] is String && v['recovery'] is String;

  /// Takes over the private space of a backup when there is none here.
  Future<void> adopt(Map<Object?, Object?> portable) async {
    if (exists.value || !isPortable(portable)) return;
    await _store({
      for (final k in const ['v', 'id', 'recoverySalt', 'recovery']) k: portable[k],
      'method': VaultMethod.pin.name,
    });
  }

  /// The notes on this phone have been replaced by an account's: from now on
  /// its private space is the one here. Opens with that space's recovery code
  /// until a lock is chosen, as on a new phone.
  Future<void> replaceWith(Map<Object?, Object?> portable) async {
    if (!isPortable(portable)) return;
    if (exists.value) {
      await close();
      if (method.value == VaultMethod.device || quick.value) await _keys.deleteBehindLock(_lockKey);
    }
    await _store({
      for (final k in const ['v', 'id', 'recoverySalt', 'recovery']) k: portable[k],
      'method': VaultMethod.pin.name,
    });
  }

  /// A new recovery code was made on another device of the same account.
  Future<void> takeRecovery(Map<Object?, Object?> portable) async {
    if (!isPortable(portable) || portable['id'] != id) return;
    await _store({
      ..._data,
      for (final k in const ['recoverySalt', 'recovery']) k: portable[k],
    });
  }

  /// Moves everything private on this phone into the space [portable] of the
  /// person's account, opened with that space's recovery code. Afterwards a
  /// lock has to be chosen again, as on a new phone.
  ///
  /// Can be repeated if it was interrupted: what has moved is recognised by
  /// opening with the new key. The record that says which key is in use
  /// changes last.
  Future<bool> join(Map<Object?, Object?> portable, String recoveryCode) async {
    final to = keyOf(portable, recoveryCode);
    if (to == null) return false;
    await moveToKey(_db, _files, from: _need, to: to);
    if (method.value == VaultMethod.device || quick.value) await _keys.deleteBehindLock(_lockKey);
    await _store({
      for (final k in const ['v', 'id', 'recoverySalt', 'recovery']) k: portable[k],
      'method': VaultMethod.pin.name,
    });
    await _opened(to);
    return true;
  }

  /// The key of another private space, to bring its notes into this one.
  /// Null when the code is wrong.
  static Uint8List? keyOf(Map<Object?, Object?> portable, String typed) {
    final code = VaultCrypto.readRecoveryCode(typed);
    if (code == null || !isPortable(portable)) return null;
    try {
      return _recover(code, portable['recoverySalt']! as String, portable['recovery']! as String);
    } on VaultDamaged {
      return null;
    } on FormatException {
      return null;
    }
  }

  static Uint8List _recover(String code, String salt, String wrapped) =>
      _unwrap(VaultCrypto.derive(utf8.encode(code), salt: base64Decode(salt), purpose: 'note-it recovery'), wrapped);

  Future<bool> deviceLockAvailable() => _keys.canUseDeviceLock();

  /// Creates the space and opens it. Returns the recovery code, which isn't
  /// kept anywhere and can't be shown again.
  Future<String> create(VaultMethod m, String secret, {String promptTitle = ''}) async {
    if (exists.value) throw StateError('The private space exists already');
    final key = VaultCrypto.random(VaultCrypto.keyBytes);
    final (code, recovery) = _wrapForRecovery(key);
    final data = {'v': 1, 'id': const Uuid().v4(), ...recovery, ...await _wrapFor(m, secret, key, promptTitle)};
    await _db.scrub();
    await _store(data);
    await _opened(key);
    return code;
  }

  /// Only while open: a stranger with the phone can't swap the lock.
  Future<void> changeMethod(VaultMethod m, String secret, {String promptTitle = ''}) async {
    final key = _need, before = method.value;
    final wrapped = await _wrapFor(m, secret, key, promptTitle);
    await _store({
      for (final e in _data.entries)
        if (!{'method', 'salt', 'wrapped', 'length', if (m == VaultMethod.device) 'quick'}.contains(e.key))
          e.key: e.value,
      ...wrapped,
    });
    if (before == VaultMethod.device && m != VaultMethod.device) await _keys.deleteBehindLock(_lockKey);
  }

  /// A new code; the previous one stops working.
  Future<String> newRecoveryCode() async {
    final (code, recovery) = _wrapForRecovery(_need);
    await _store({..._data, ...recovery});
    return code;
  }

  /// Adds or removes the fingerprint or face as a second, quicker way in.
  /// The system asks for it once, so it can only be added by its owner.
  Future<void> setQuick(bool on, {String promptTitle = ''}) async {
    if (method.value == VaultMethod.device || on == quick.value) return;
    if (on) {
      await _prompt(() => _keys.writeBehindLock(_lockKey, base64Encode(_need), promptTitle));
    } else {
      await _keys.deleteBehindLock(_lockKey);
    }
    await _store({..._data, 'quick': on});
  }

  Future<void> setDiscreet(bool on) async {
    discreet.value = on;
    await _db.setKv(_discreet, '$on');
  }

  Future<void> setLockOnClose(bool on) async {
    lockOnClose.value = on;
    await _db.setKv(_onClose, '$on');
  }

  Future<void> setAutoLock(int minutes) async {
    autoLock.value = minutes;
    _arm();
    await _db.setKv(_auto, '$minutes');
  }

  (String, Map<String, Object?>) _wrapForRecovery(Uint8List key) {
    final code = VaultCrypto.newRecoveryCode();
    final salt = VaultCrypto.random(16);
    final kek = VaultCrypto.derive(utf8.encode(code), salt: salt, purpose: 'note-it recovery');
    return (code, {'recoverySalt': base64Encode(salt), 'recovery': _wrap(kek, key)});
  }

  Future<Map<String, Object?>> _wrapFor(VaultMethod m, String secret, Uint8List key, String title) async {
    if (m == VaultMethod.device) {
      await _prompt(() => _keys.writeBehindLock(_lockKey, base64Encode(key), title));
      return {'method': m.name};
    }
    final salt = VaultCrypto.random(16);
    return {
      'method': m.name,
      if (m == VaultMethod.pin) 'length': secret.length,
      'salt': base64Encode(salt),
      'wrapped': _wrap(await _kek(secret, salt), key),
    };
  }

  Future<Uint8List> _kek(String secret, List<int> salt) async {
    var pepper = await _keys.read(_pepper);
    if (pepper == null) {
      pepper = base64Encode(VaultCrypto.random(32));
      await _keys.write(_pepper, pepper);
    }
    final strong = await stretch(secret, salt);
    return VaultCrypto.derive([...strong, ...base64Decode(pepper)], salt: salt, purpose: 'note-it secret');
  }

  static String _wrap(Uint8List kek, Uint8List key) =>
      base64Encode(VaultCrypto.encrypt(kek, key, aad: utf8.encode('vault-key')));

  static Uint8List _unwrap(Uint8List kek, String wrapped) =>
      VaultCrypto.decrypt(kek, base64Decode(wrapped), aad: utf8.encode('vault-key'));

  Future<void> _store(Map<String, Object?> data) async {
    await _db.setKv(_record, jsonEncode(data));
    _data = data;
    exists.value = true;
    method.value = VaultMethod.values.byName(data['method']! as String);
    pinLength.value = data['length'] as int? ?? 0;
    quick.value = data['quick'] == true;
  }

  // -------------------------------------------------------------- opening

  bool get mustWait => retryAt.value != null && _now().isBefore(retryAt.value!);

  Future<UnlockResult> unlock(String secret) async {
    if (mustWait) return UnlockResult.unavailable;
    if (method.value == VaultMethod.device || _data['wrapped'] is! String) return UnlockResult.unavailable;
    // Counted before checking: closing the app mid-check isn't a free guess.
    await _countAttempt();
    try {
      final kek = await _kek(secret, base64Decode(_data['salt']! as String));
      await _opened(_unwrap(kek, _data['wrapped']! as String));
      return UnlockResult.opened;
    } on VaultDamaged {
      return UnlockResult.wrong;
    }
  }

  Future<UnlockResult> unlockWithDevice(String title) async {
    try {
      final k = await _prompt(() => _keys.readBehindLock(_lockKey, title));
      if (k == null) return UnlockResult.unavailable;
      final key = base64Decode(k);
      if (key.length != VaultCrypto.keyBytes) return UnlockResult.unavailable;
      await _opened(key);
      return UnlockResult.opened;
    } on PlatformException catch (e) {
      // Changing the phone's lock can retire its key for good; the recovery
      // code is the way in then.
      return promptCancelled(e) ? UnlockResult.cancelled : UnlockResult.unavailable;
    }
  }

  Future<UnlockResult> unlockWithRecovery(String typed) async {
    final code = VaultCrypto.readRecoveryCode(typed);
    if (code == null || _data['recovery'] is! String) return UnlockResult.wrong;
    try {
      await _opened(_recover(code, _data['recoverySalt']! as String, _data['recovery']! as String));
      return UnlockResult.opened;
    } on VaultDamaged {
      return UnlockResult.wrong;
    }
  }

  Future<void> _countAttempt() async {
    final n = (int.tryParse(await _db.getKv(_fails) ?? '') ?? 0) + 1;
    await _db.setKv(_fails, '$n');
    if (n < freeAttempts) return;
    // 30 s, 1 min, 2 min … up to an hour.
    final wait = Duration(seconds: (30 * (1 << (n - freeAttempts).clamp(0, 7))).clamp(30, 3600));
    retryAt.value = _now().add(wait);
    await _db.setKv(_wait, retryAt.value!.toUtc().toIso8601String());
  }

  bool _prompting = false;

  /// While the system asks for the phone's lock, its page may cover the app.
  /// That isn't leaving it.
  Future<T> _prompt<T>(Future<T> Function() ask) async {
    _prompting = true;
    try {
      return await (Get.isRegistered<AppLock>() ? AppLock.to.during(ask) : ask());
    } finally {
      _prompting = false;
      _left = null;
    }
  }

  Future<void> _opened(Uint8List key) async {
    _key = key;
    rested = false;
    retryAt.value = null;
    await _db.deleteKv(_fails);
    await _db.deleteKv(_wait);
    open.value = true;
    _arm();
    await _shield(on: true);
    _refresh();
    for (final f in [...whenOpened]) {
      unawaited(f().catchError((Object _) {}));
    }
  }

  // -------------------------------------------------------------- closing

  int _screens = 0;
  bool _errand = false;

  /// How long it stays open while the app isn't in front.
  Duration get _stay => Errand.limit(
    lockOnClose.value && _notes > 0 ? Duration.zero : Duration(minutes: autoLock.value),
    errand: _errand,
  );

  /// Screens that show something private say when they come and go. Leaving
  /// the last one locks the space, at once or after the chosen time.
  void entered() {
    _screens++;
    _arm();
  }

  void left() {
    if (_screens > 0) _screens--;
    if (_screens > 0 || _key == null) return;
    // Screens go in the middle of building a frame; this changes others.
    autoLock.value == 0 ? unawaited(Future<void>(() => _screens == 0 ? close() : null)) : _arm();
  }

  int _notes = 0;

  /// The same for one locked note.
  void noteOpened() {
    _notes++;
    entered();
  }

  void noteClosed() {
    if (_notes > 0) _notes--;
    left();
    if (!lockOnClose.value || _notes > 0 || _key == null) return;
    rested = true;
    unawaited(Future<void>(() => _notes == 0 ? close() : null));
  }

  final _writes = <Future<void>>{};

  /// A note that saves itself while closing: the key waits for it.
  void finishing(Future<void> write) {
    late final Future<void> w;
    w = write.catchError((Object _) {}).whenComplete(() => _writes.remove(w));
    _writes.add(w);
  }

  /// Something was done in the space: the time starts over. Typing isn't seen
  /// here by itself, so editors say so.
  void used() {
    if (_screens > 0) _arm();
  }

  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent) used();
  }

  void _arm() {
    if (_key == null || _left != null) return;
    _timer?.cancel();
    // "At once" is about leaving. Without a touch, a minute has to pass.
    _timer = Timer(Duration(minutes: autoLock.value == 0 ? 1 : autoLock.value), close);
  }

  Future<void> close() async {
    if (_key == null) return;
    _timer?.cancel();
    for (final save in [...beforeLock]) {
      try {
        await save();
      } catch (_) {
        // One editor failing must not keep the space open.
      }
    }
    await Future.wait([..._writes]);
    _key?.fillRange(0, _key!.length, 0);
    _key = null;
    open.value = false;
    await clearOpened();
    await _shield(on: false);
    _refresh();
  }

  /// Files are decrypted into a folder of their own to be shown. It's emptied
  /// when the space closes, and at start in case the app was killed.
  Future<Directory> openedDir() => _files.dir('tmp/private');

  Future<void> clearOpened() async {
    try {
      final d = await openedDir();
      if (await d.exists()) await d.delete(recursive: true);
    } on FileSystemException {
      // In use by a viewer that is closing; the next start clears it.
    }
  }

  /// Lists re-read their notes, now readable or no longer so.
  void _refresh() =>
      _db.notifyUpdates({TableUpdate(_db.notes.actualTableName), TableUpdate(_db.attachments.actualTableName)});

  /// Keeps private notes out of screenshots and the app switcher.
  Future<void> _shield({required bool on}) async {
    try {
      await const MethodChannel('nauta/system').invokeMethod<void>('shieldScreen', on);
    } on MissingPluginException {
      // Tests and platforms without it.
    } on PlatformException {
      // Not supported by this system version.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_key == null || _prompting) return;
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        if (_left != null) return;
        _left = _now();
        _errand = Errand.running;
        _timer?.cancel();
        if (_stay == Duration.zero) {
          unawaited(close());
        } else {
          _timer = Timer(_stay, close);
        }
      case AppLifecycleState.resumed:
        final left = _left;
        _left = null;
        _timer?.cancel();
        // Timers stand still while the system has the app suspended.
        final away = left == null ? null : _now().difference(left);
        if (away != null && (away.isNegative || away >= _stay)) {
          unawaited(close());
        } else {
          _arm();
        }
      case _:
    }
  }
}
