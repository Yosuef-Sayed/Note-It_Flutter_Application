import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../domain/repositories/repositories.dart';
import '../data_portability/backup_service.dart';
import '../notifications/notification_service.dart';
import '../plans/billing_service.dart';
import '../plans/plan_service.dart';
import '../privacy/vault_service.dart';
import 'cloud_api.dart';
import 'file_sync.dart';
import 'sync_engine.dart';

enum SyncStatus {
  off,

  /// There are notes on this phone that this account doesn't know. What
  /// happens with them is the person's choice: [SyncService.keepAndAdd] or
  /// [SyncService.useAccountOnly]. Nothing is sent, fetched or deleted before.
  asking,
  idle,
  syncing,
  offline,
  error,

  /// Working, but the plan has no room for some changes.
  full,
}

/// How much there is, on this phone or in the account.
typedef Contents = ({int notes, int tasks, int cards, int others, DateTime? changedAt});

extension ContentsX on Contents {
  int get all => notes + tasks + cards + others;
}

/// How soon changes are sent and fetched without being asked to.
enum SyncPace {
  /// Seconds after a change, and whenever the app is opened.
  right(Duration.zero),
  quarter(Duration(minutes: 15)),
  hour(Duration(hours: 1)),
  day(Duration(days: 1));

  const SyncPace(this.wait);
  final Duration wait;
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

  /// Changes the server refused for a reason of their own.
  final refused = 0.obs;

  /// Off: only [syncByHand].
  final automatic = true.obs;
  final pace = SyncPace.right.obs;

  /// Signed out by the server, not by the person.
  final sessionEnded = false.obs;

  /// Another account's notes are on this phone, not just ones from before
  /// there was an account.
  final otherAccount = false.obs;

  /// This phone's private space isn't the account's; see [joinVault].
  final otherVault = false.obs;

  /// Whether photos, recordings and files go to the cloud too. Asked before
  /// anything is sent, and can be changed any time.
  final withFiles = true.obs;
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

  static const _kLastSync = 'sync.lastSyncedAt',
      _kUser = 'sync.userId',
      _kWifi = 'sync.filesWifiOnly',
      _kFiles = 'sync.files';
  static const _kAutomatic = 'sync.automatic', _kPace = 'sync.pace';

  bool get configured => api.configured;
  bool get signedIn => userEmail.value != null;

  String get statusLabel => switch (status.value) {
    SyncStatus.off => 'sync_status_off'.tr,
    SyncStatus.asking => 'sync_status_asking'.tr,
    SyncStatus.syncing => 'sync_status_syncing'.tr,
    SyncStatus.offline => 'sync_status_offline'.tr,
    SyncStatus.error => 'sync_status_error'.tr,
    SyncStatus.full => 'sync_status_full'.tr,
    SyncStatus.idle => pending.value > 0 && !automatic.value ? 'sync_status_by_hand'.tr : 'sync_status_idle'.tr,
  };

  Future<SyncService> init() async {
    if (!configured) return this;
    await api.start();
    lastSynced.value = DateTime.tryParse(await _db.getKv(_kLastSync) ?? '');
    filesOnWifiOnly.value = await _db.getKv(_kWifi) != 'false';
    automatic.value = await _db.getKv(_kAutomatic) != 'false';
    withFiles.value = await _db.getKv(_kFiles) != 'false';
    pace.value = SyncPace.values.asNameMap()[await _db.getKv(_kPace)] ?? SyncPace.right;
    VaultService.to.whenOpened.add(_vaultOpened);
    WidgetsBinding.instance.addObserver(this);
    _changesSub = _tracker.changes.listen((_) {
      unawaited(_refreshPending());
      _soon(const Duration(seconds: 3));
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

  void _soon(Duration wait) {
    _debounce?.cancel();
    _debounce = Timer(wait, _byItself);
  }

  /// Every sync nobody asked for goes through here.
  Future<void> _byItself() async {
    if (!automatic.value) return;
    if (lastSynced.value case final last?) {
      final gone = DateTime.now().toUtc().difference(last);
      if (!gone.isNegative && gone < pace.value.wait) return;
    }
    await syncNow();
  }

  Future<void> setAutomatic(bool on) async {
    automatic.value = on;
    await _db.setKv(_kAutomatic, '$on');
    if (!on) _retry?.cancel();
    unawaited(_byItself());
  }

  Future<void> setPace(SyncPace p) async {
    pace.value = p;
    await _db.setKv(_kPace, p.name);
    unawaited(_byItself());
  }

  /// The button. Also gives changes that were refused before another try.
  Future<void> syncByHand() async {
    await engine.retryRefused();
    await syncNow();
  }

  void _connection(List<ConnectivityResult> r) {
    final cameBack = !_online;
    _online = r.isEmpty || !r.contains(ConnectivityResult.none);
    final wifi = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    final nowWifi = wifi && !_wifi;
    _wifi = wifi;
    if (!_online && status.value != SyncStatus.off) status.value = SyncStatus.offline;
    if (_online && (cameBack || nowWifi)) unawaited(_byItself());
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
      sessionEnded.value = !_leaving;
      status.value = SyncStatus.off;
      otherVault.value = false;
      unawaited(PlanService.to.clear());
      return;
    }
    sessionEnded.value = false;
    _planAskedAt = null;
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => _byItself());
    unawaited(_startFor(user.id));
  }

  Future<void> _startFor(String uid) async {
    final before = await _db.getKv(_kUser);
    if (before == uid) {
      _ready = _uid == uid;
      await _refreshPending();
      return syncNow();
    }
    otherAccount.value = before != null;
    if ((await contentsHere()).all > 0) {
      if (_uid == uid) status.value = SyncStatus.asking;
      return;
    }
    // Nothing here yet, so there is nothing to decide.
    if (before != null) await engine.forgetServer();
    await _adopt(uid);
    _ready = _uid == uid;
    await syncNow();
  }

  Future<void> _adopt(String uid) async {
    await _db.setKv(_kUser, uid);
    await _tracker.setEnabled(true);
    await _tracker.enqueueEverything();
  }

  /// What is on this phone, private notes included.
  Future<Contents> contentsHere() async {
    Future<int> n(String table) async =>
        (await _db.customSelect('SELECT count(*) AS n FROM $table WHERE deleted_at IS NULL').getSingle()).read<int>(
          'n',
        );
    return (
      notes: await n(SyncEntity.notes),
      tasks: await n(SyncEntity.tasks),
      cards: await n(SyncEntity.cards),
      others:
          await n(SyncEntity.folders) +
          await n(SyncEntity.tags) +
          await n(SyncEntity.decks) +
          await n(SyncEntity.counters),
      changedAt: null,
    );
  }

  Future<Contents> contentsInAccount() async {
    final m = await api.accountContents();
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return (
      notes: n('notes'),
      tasks: n('tasks'),
      cards: n('cards'),
      others: n('others'),
      changedAt: DateTime.tryParse('${m['changed_at']}'),
    );
  }

  /// The first answer to [SyncStatus.asking]: what is on this phone stays and
  /// joins what the account has. If the notes were synced with another
  /// account, that one keeps its own copy.
  ///
  /// Fails without having changed anything when the account can't be reached.
  Future<void> keepAndAdd() async {
    final uid = _uid;
    if (uid == null) return;
    await engine.addToAccount(alongside: () => _adopt(uid));
    _ready = _uid == uid;
    await _refreshPending();
    await syncNow();
  }

  /// The second answer: this phone takes over what the account has, and what
  /// was here goes. A copy of it is kept as a backup file first; without the
  /// copy, or without everything from the account, nothing is replaced.
  Future<void> useAccountOnly() async {
    final uid = _uid;
    if (uid == null) return;
    final storage = sl<FileStorage>();
    await BackupService(_db, storage, _tracker).createBackup(into: await storage.copiesDir());
    final stage = File(p.join((await storage.tempDir()).path, 'account-${DateTime.now().microsecondsSinceEpoch}'));
    final SyncReport report;
    try {
      report = await engine.replaceWithAccount(
        stage,
        alongside: () async {
          await _db.setKv(_kUser, uid);
          await _tracker.setEnabled(true);
        },
      );
    } finally {
      if (await stage.exists()) await stage.delete();
    }
    await files.clean(here: report.staleFiles);
    _changedHere();
    _ready = _uid == uid;
    await _refreshPending();
    await syncNow();
  }

  void _changedHere() {
    if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
  }

  Future<void> _refreshPending() async {
    // Files that are meant to stay here aren't waiting for anything.
    final r = await _db
        .customSelect(
          'SELECT count(*) AS n, count(CASE WHEN attempts > 0 THEN 1 END) AS bad FROM sync_outbox '
          "WHERE ? OR entity <> 'attachments'",
          variables: [Variable.withBool(withFiles.value)],
        )
        .getSingle();
    pending.value = r.read<int>('n');
    refused.value = r.read<int>('bad');
  }

  /// While a note is open, changes from other devices to it wait, so the
  /// text doesn't move under the fingers.
  void noteOpened(String id) => SyncEngine.openNotes.add(id);

  void noteClosed(String id) {
    if (SyncEngine.openNotes.remove(id) && _ready) {
      _soon(const Duration(seconds: 1));
    }
  }

  // ---------------------------------------------------------------- account

  /// Changes stay queued after signing out and go once the same person is
  /// back. Sends what it can first.
  Future<void> signOut() async {
    if (_online && automatic.value) await syncNow().timeout(const Duration(seconds: 8), onTimeout: () {});
    await _leave(api.signOut);
  }

  bool _leaving = false;
  Future<void> _leave(Future<void> Function() how) async {
    _leaving = true;
    try {
      await how();
      _onUser(null);
    } finally {
      _leaving = false;
    }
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
    await _leave(api.deleteAccount);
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
      engine.withFiles = plans.mediaLimit > 0 && withFiles.value;
      final report = await engine.run();
      await files.clean(here: report.staleFiles);
      if (report.changed) {
        await sl<AttachmentRepository>().matchLocks();
        _changedHere();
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
      if (!automatic.value) return;
      _retry = Timer(Duration(seconds: math.min(900, 15 * (1 << math.min(_failures - 1, 6)))), syncNow);
    } finally {
      await _refreshPending();
    }
  }

  Future<void> _syncFiles() {
    final plan = PlanService.to.state.value;
    return files.run(
      mayUpload: plan.mediaLimit > 0 && withFiles.value,
      maxFileBytes: plan.maxFile,
      mayUseNetwork: _wifi || !filesOnWifiOnly.value,
    );
  }

  /// Off keeps what is in the cloud there and sends nothing new.
  Future<void> setWithFiles(bool v) async {
    withFiles.value = v;
    await _db.setKv(_kFiles, '$v');
    await _refreshPending();
    if (!v) return;
    await engine.retryRefused();
    if (automatic.value) unawaited(syncNow());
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
    if (after.roomierThan(before)) await engine.retryRefused();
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
      if (Get.isRegistered<BillingService>()) unawaited(Get.find<BillingService>().settle());
      unawaited(_byItself());
    } else if (state == AppLifecycleState.paused && pending.value > 0) {
      // While the system still lets us.
      _debounce?.cancel();
      unawaited(_byItself());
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
