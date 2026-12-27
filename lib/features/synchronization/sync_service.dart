import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/utils/formatters.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../domain/repositories/repositories.dart';
import '../notifications/notification_service.dart';
import '../plans/plan_service.dart';
import '../privacy/vault_service.dart';
import 'cloud_api.dart';
import 'file_sync.dart';
import 'sync_engine.dart';

enum SyncStatus {
  off,

  /// Another account's notes are on this phone; see [SyncService.addNotesHere].
  asking,
  idle,
  syncing,
  offline,
  error,

  /// Working, but the plan has no room for some changes.
  full,
}

/// Signs people in and decides when to sync. What syncing means is in
/// [SyncEngine] and [FileSync]; both work without this device being online,
/// everything is written locally first.
class SyncService extends GetxService with WidgetsBindingObserver {
  SyncService({this.api = const SupabaseApi()});

  final CloudApi api;
  final AppDatabase _db = sl<AppDatabase>();
  final ChangeTracker _tracker = sl<ChangeTracker>();
  late final files = Get.put(FileSync(_db, _tracker, sl<FileStorage>(), api), permanent: true);
  late final engine = SyncEngine(_db, _tracker, api, conflictSuffix: () => 'conflict_copy'.tr);

  final status = SyncStatus.off.obs;
  final userEmail = RxnString();
  final pending = 0.obs;
  final lastSynced = Rxn<DateTime>();

  /// This phone's private space isn't the account's; see [joinVault].
  final otherVault = false.obs;
  final filesOnWifiOnly = true.obs;

  StreamSubscription<void>? _changesSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  StreamSubscription<CloudUser?>? _authSub;
  Timer? _debounce, _periodic, _retry;
  int _failures = 0;
  bool _again = false, _online = true, _wifi = true;

  /// Signed in, and the notes on this phone belong to this account.
  bool _ready = false;
  DateTime? _planAskedAt;
  Future<void>? _running;
  String? _uid;

  static const _kLastSync = 'sync.lastSyncedAt', _kUser = 'sync.userId', _kWifi = 'sync.filesWifiOnly';

  bool get configured => api.configured;
  bool get signedIn => userEmail.value != null;

  String get statusLabel => switch (status.value) {
    SyncStatus.off => 'sync_status_off'.tr,
    SyncStatus.asking => 'sync_status_asking'.tr,
    SyncStatus.syncing => 'sync_status_syncing'.tr,
    SyncStatus.offline => 'sync_status_offline'.tr,
    SyncStatus.error => 'sync_status_error'.tr,
    SyncStatus.full => 'sync_status_full'.tr,
    SyncStatus.idle =>
      lastSynced.value == null ? 'never_synced'.tr : 'last_synced'.trWith({'time': Fmt.ago(lastSynced.value!)}),
  };

  Future<SyncService> init() async {
    if (!configured) return this;
    await api.start();
    lastSynced.value = DateTime.tryParse(await _db.getKv(_kLastSync) ?? '');
    filesOnWifiOnly.value = await _db.getKv(_kWifi) != 'false';
    VaultService.to.whenOpened.add(_vaultOpened);
    WidgetsBinding.instance.addObserver(this);
    _changesSub = _tracker.changes.listen((_) {
      unawaited(_refreshPending());
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), syncNow);
    });
    _connSub = Connectivity().onConnectivityChanged.listen(_connection);
    try {
      _connection(await Connectivity().checkConnectivity());
    } catch (_) {
      // Unknown: a sync that fails will tell.
    }
    _authSub = api.users.listen(_onUser);
    _onUser(api.user);
    return this;
  }

  void _connection(List<ConnectivityResult> r) {
    final cameBack = !_online;
    _online = r.isEmpty || !r.contains(ConnectivityResult.none);
    final wifi = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    final nowWifi = wifi && !_wifi;
    _wifi = wifi;
    if (!_online && status.value != SyncStatus.off) status.value = SyncStatus.offline;
    if (_online && (cameBack || nowWifi)) unawaited(syncNow());
  }

  void _onUser(CloudUser? user) {
    // The library also reports every renewed session.
    if (user?.id == _uid) return;
    _uid = user?.id;
    _ready = false;
    userEmail.value = user?.email;
    _periodic?.cancel();
    _retry?.cancel();
    _failures = 0;
    if (user == null) {
      status.value = SyncStatus.off;
      otherVault.value = false;
      unawaited(PlanService.to.clear());
      return;
    }
    _planAskedAt = null;
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => syncNow());
    unawaited(_startFor(user.id));
  }

  Future<void> _startFor(String uid) async {
    final before = await _db.getKv(_kUser);
    if (before != null && before != uid) {
      // Whose notes are these? Not for the app to decide.
      status.value = SyncStatus.asking;
      return;
    }
    if (before == null) await _adopt(uid);
    _ready = _uid == uid;
    await _refreshPending();
    await syncNow();
  }

  /// First sign-in: everything written so far goes to the account as well.
  Future<void> _adopt(String uid) async {
    await _db.setKv(_kUser, uid);
    await _tracker.setEnabled(true);
    await _tracker.enqueueEverything();
  }

  /// The answer to [SyncStatus.asking]: yes, this account gets a copy of
  /// what is on this phone. The other account keeps its own.
  Future<void> addNotesHere() async {
    final uid = _uid;
    if (uid == null) return;
    await engine.forgetServer();
    await _adopt(uid);
    _ready = _uid == uid;
    await syncNow();
  }

  Future<void> _refreshPending() async {
    final r = await _db.customSelect('SELECT count(*) AS n FROM sync_outbox').getSingle();
    pending.value = r.read<int>('n');
  }

  /// While a note is open, changes from other devices to it wait, so the
  /// text doesn't move under the fingers.
  void noteOpened(String id) => SyncEngine.openNotes.add(id);

  void noteClosed(String id) {
    if (SyncEngine.openNotes.remove(id) && _ready) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 1), syncNow);
    }
  }

  // ---------------------------------------------------------------- account

  /// Changes stay queued after signing out and go once the same person is
  /// back. Sends what it can first.
  Future<void> signOut() async {
    if (_online) await syncNow().timeout(const Duration(seconds: 8), onTimeout: () {});
    await api.signOut();
    _onUser(null);
  }

  /// Files that only exist in the cloud, which would go with the account.
  Future<int> bringFilesHere() async {
    await files.run(mayUpload: false, maxFileBytes: 0);
    return files.watchMissing().first;
  }

  /// Deletes the account and all it holds. This device keeps its notes.
  Future<void> deleteAccount() async {
    _debounce?.cancel();
    await _running;
    await api.deleteAccount();
    _onUser(null);
    await _tracker.setEnabled(false);
    await engine.forgetServer();
    await _db.deleteKv(_kUser);
    await _db.deleteKv(_kLastSync);
    lastSynced.value = null;
    await _refreshPending();
  }

  // ------------------------------------------------------------------ sync

  /// Syncs now, or once more right after the sync that is under way.
  Future<void> syncNow() async {
    if (!_ready) return;
    if (!_online) {
      status.value = SyncStatus.offline;
      return;
    }
    if (_running != null) {
      _again = true;
      return _running;
    }
    final done = _running = _sync();
    try {
      await done;
    } finally {
      _running = null;
    }
    if (_again) {
      _again = false;
      return syncNow();
    }
  }

  /// Done with everything that was started. Nothing may close the database
  /// before that.
  @visibleForTesting
  Future<void> finished() async {
    while (_running != null) {
      await _running;
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> _sync() async {
    _retry?.cancel();
    status.value = SyncStatus.syncing;
    try {
      await refreshPlan(ifOlderThan: const Duration(minutes: 15));
      final plans = PlanService.to.state.value;
      engine.withFiles = plans.mediaLimit > 0;
      final report = await engine.run();
      await files.clean(here: report.staleFiles);
      if (report.changed) {
        await sl<AttachmentRepository>().matchLocks();
        if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
      }
      otherVault.value = report.otherVault;
      _failures = 0;
      lastSynced.value = DateTime.now().toUtc();
      await _db.setKv(_kLastSync, lastSynced.value!.toIso8601String());
      status.value = report.full ? SyncStatus.full : SyncStatus.idle;
      unawaited(_syncFiles());
    } catch (e) {
      if (kDebugMode) debugPrint('sync failed: $e');
      _failures++;
      if (_uid == null) return;
      final offline = !_online || api.problem(e) == CloudProblem.offline;
      status.value = offline ? SyncStatus.offline : SyncStatus.error;
      // 15 s, 30 s, 1 min … up to 15 min.
      _retry = Timer(Duration(seconds: math.min(900, 15 * (1 << math.min(_failures - 1, 6)))), syncNow);
    } finally {
      await _refreshPending();
    }
  }

  Future<void> _syncFiles() {
    final plan = PlanService.to.state.value;
    return files.run(
      mayUpload: plan.mediaLimit > 0,
      maxFileBytes: plan.maxFile,
      mayUseNetwork: _wifi || !filesOnWifiOnly.value,
    );
  }

  Future<void> setFilesOnWifiOnly(bool v) async {
    filesOnWifiOnly.value = v;
    await _db.setKv(_kWifi, '$v');
    if (!v) unawaited(_syncFiles());
  }

  /// Asks the server for the plan. After an upgrade, what didn't fit before
  /// is sent.
  Future<void> refreshPlan({Duration ifOlderThan = Duration.zero}) async {
    final now = DateTime.now();
    if (_uid == null || _planAskedAt != null && now.difference(_planAskedAt!) < ifOlderThan) return;
    final before = PlanService.to.state.value;
    await PlanService.to.update(await api.accountState());
    _planAskedAt = now;
    final after = PlanService.to.state.value;
    if (after.textLimit > before.textLimit || after.mediaLimit > before.mediaLimit) await engine.retryRefused();
  }

  // --------------------------------------------------------- private space

  Future<void> _vaultOpened() async => sl<AttachmentRepository>().matchLocks();

  /// Moves this phone's private notes into the account's private space.
  /// False when the recovery code is wrong.
  Future<bool> joinVault(String code) async {
    final v = await api.vault();
    if (v == null) return false;
    if (!await VaultService.to.join({...v, 'recoverySalt': v['recovery_salt']}, code)) return false;
    otherVault.value = false;
    await engine.retryRefused();
    unawaited(syncNow());
    return true;
  }

  // --------------------------------------------------------------- moments

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PlanService.to.recheck();
      unawaited(syncNow());
    } else if (state == AppLifecycleState.paused && pending.value > 0) {
      // While the system still lets us.
      _debounce?.cancel();
      unawaited(syncNow());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final t in [_debounce, _periodic, _retry]) {
      t?.cancel();
    }
    _changesSub?.cancel();
    _connSub?.cancel();
    _authSub?.cancel();
    super.onClose();
  }
}
