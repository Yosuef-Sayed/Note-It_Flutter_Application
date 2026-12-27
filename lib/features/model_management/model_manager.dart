import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Value;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../core/services/settings_service.dart';
import '../../data/database/app_database.dart';
import '../ai_assistant/prompt_memory.dart';
import 'device_profile.dart';
import 'model_catalog.dart';
import 'part_downloader.dart';

enum ModelPhase { notInstalled, queued, downloading, paused, waitingRetry, verifying, installed, failed }

enum ModelFailure { network, checksum, storage, unknown }

class PartState {
  const PartState(this.phase, {this.progress = 0, this.failure, this.mbPerSecond, this.retryAt});
  final ModelPhase phase;
  final double progress;
  final ModelFailure? failure;
  final double? mbPerSecond;

  /// When the next automatic retry happens ([ModelPhase.waitingRetry]).
  final DateTime? retryAt;

  bool get busy =>
      phase == ModelPhase.queued ||
      phase == ModelPhase.downloading ||
      phase == ModelPhase.verifying ||
      phase == ModelPhase.waitingRetry;

  static const none = PartState(ModelPhase.notInstalled);
  static const done = PartState(ModelPhase.installed, progress: 1);
}

/// One option as the person sees it: a single thing that is downloading,
/// paused, ready or broken, however many files it has.
class OptionState {
  const OptionState(
    this.phase, {
    this.doneBytes = 0,
    this.totalBytes = 0,
    this.failure,
    this.mbPerSecond,
    this.missing = const [],
  });
  final ModelPhase phase;
  final int doneBytes;
  final int totalBytes;
  final ModelFailure? failure;
  final double? mbPerSecond;

  /// Parts that aren't installed yet.
  final List<ModelPart> missing;

  double get progress => totalBytes == 0 ? 0 : (doneBytes / totalBytes).clamp(0, 1);

  /// Some of it is on the device, but not all. The small silence filter that
  /// every speech option shares doesn't make the others half downloaded.
  bool get partial => phase != ModelPhase.installed && progress > 0.01;

  static OptionState of(ModelOption o, PartState Function(String partId) stateOf) {
    final states = {for (final p in o.parts) p: stateOf(p.id)};
    final total = o.sizeBytes;
    var done = 0.0, speed = 0.0;
    for (final MapEntry(key: p, value: s) in states.entries) {
      done += p.sizeBytes * s.progress;
      if (s.phase == ModelPhase.downloading) speed += s.mbPerSecond ?? 0;
    }
    bool any(ModelPhase x) => states.values.any((s) => s.phase == x);
    // The option is only ready when every part is, and says so if any part
    // needs attention.
    final phase = states.values.every((s) => s.phase == ModelPhase.installed)
        ? ModelPhase.installed
        : any(ModelPhase.downloading)
        ? ModelPhase.downloading
        : any(ModelPhase.verifying)
        ? ModelPhase.verifying
        : any(ModelPhase.waitingRetry)
        ? ModelPhase.waitingRetry
        : any(ModelPhase.queued)
        ? ModelPhase.queued
        : any(ModelPhase.failed)
        ? ModelPhase.failed
        : any(ModelPhase.paused)
        ? ModelPhase.paused
        : ModelPhase.notInstalled;
    return OptionState(
      phase,
      doneBytes: done.round(),
      totalBytes: total,
      failure: states.values.map((s) => s.failure).nonNulls.firstOrNull,
      mbPerSecond: speed > 0 ? speed : null,
      missing: [
        for (final MapEntry(key: p, value: s) in states.entries)
          if (s.phase != ModelPhase.installed) p,
      ],
    );
  }
}

enum ImportResult { installed, unknownFile, damaged, noSpace }

/// Downloads, checks, installs and selects on-device models.
///
/// A file is written to `<file>.part` and only takes its real name after its
/// size and SHA-256 match the catalog. An interrupted, damaged or tampered
/// file can therefore never be loaded, and "installed" always means checked.
class ModelManager extends GetxService {
  ModelManager({AppDatabase? db, FileStorage? files, DeviceProfileService? device, PartDownloader? downloader})
    : _db = db ?? sl<AppDatabase>(),
      _files = files ?? sl<FileStorage>(),
      device = device ?? DeviceProfileService(),
      _downloads = downloader ?? BackgroundPartDownloader();

  final AppDatabase _db;
  final FileStorage _files;
  final PartDownloader _downloads;
  final DeviceProfileService device;

  final parts = <String, PartState>{}.obs;
  final profile = DeviceProfile.unknown.obs;

  /// Models of earlier versions still on the device, with their size.
  final retired = <RetiredModel, int>{}.obs;

  /// False until the first look at what is installed has finished.
  final ready = false.obs;

  /// Lets recordings that wait for a model continue.
  void Function(ModelOption)? onInstalled;

  /// Extra places to look for model files. Replaced in tests.
  @visibleForTesting
  Future<List<Directory>> Function() searchDirs = _defaultSearchDirs;

  StreamSubscription<PartEvent>? _sub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _watchdog;

  SettingsService get _settings => Get.find<SettingsService>();

  // ------------------------------------------------------------- queries

  PartState partState(String id) => parts[id] ?? PartState.none;
  bool partInstalled(ModelPart? p) => p != null && partState(p.id).phase == ModelPhase.installed;
  OptionState stateOf(ModelOption o) => OptionState.of(o, partState);
  bool isInstalled(ModelOption? o) => o != null && stateOf(o).phase == ModelPhase.installed;

  /// The option chosen for [k], installed or not.
  ModelOption? chosen(ModelKind k) => optionById(optionIdFromStored(_settings.modelOptions[k.name], k));

  /// The chosen option, if it is completely installed.
  ModelOption? active(ModelKind k) {
    final o = chosen(k);
    return isInstalled(o) ? o : null;
  }

  Future<String> pathFor(ModelPart part) async =>
      FileStorage.resolveInside((await _files.modelsDir()).path, part.fileName);

  Future<int> installedBytes() async {
    var total = 0;
    for (final part in allParts) {
      if (partInstalled(part)) total += part.sizeBytes;
    }
    return total + retired.values.fold<int>(0, (a, b) => a + b);
  }

  // ------------------------------------------------------------- start-up

  Future<ModelManager> init() async {
    profile.value = await device.refresh();
    _sub = _downloads.events.listen(_onEvent);
    await _downloads.start();
    await _restore();
    ready.value = true;
    // Connectivity is only a hint (a "connected" Wi-Fi may have no internet):
    // it brings a retry forward, it never blocks one.
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) retryNow();
    });
    _watchdog = Timer.periodic(const Duration(seconds: 20), (_) => checkStalled());
    return this;
  }

  Future<void> _restore() async {
    final rows = {for (final r in await _db.select(_db.modelInstalls).get()) r.modelId: r.status};
    for (final part in allParts) {
      final file = File(await pathFor(part));
      if (rows[part.id] == 'installed' && await _hasSize(file, part)) {
        parts[part.id] = PartState.done;
        continue;
      }
      switch (await _downloads.record(part)) {
        case PartRecord.active:
          _touch(part.id);
          parts[part.id] = PartState(ModelPhase.downloading, progress: await _downloads.progressOf(part));
        case PartRecord.paused:
          parts[part.id] = PartState(ModelPhase.paused, progress: await _downloads.progressOf(part));
        case PartRecord.complete:
          // Finished while the app wasn't running.
          unawaited(_verifyAndInstall(part));
        case PartRecord.failed:
          // Interrupted, not given up: offer to continue, and do so by
          // itself when it had been under way.
          final progress = await _downloads.progressOf(part);
          if (rows[part.id] == 'downloading') {
            _scheduleRetry(part, progress: progress);
          } else {
            parts[part.id] = PartState.none;
          }
        case PartRecord.none:
          parts[part.id] = PartState.none;
          if (rows[part.id] == 'downloading') _scheduleRetry(part);
      }
    }
    await _findRetired();
    // A selection that isn't (or is no longer) installed is dropped, except
    // while its download is still under way.
    for (final k in ModelKind.values) {
      final o = chosen(k);
      if (o == null || (!isInstalled(o) && !stateOf(o).partial && !o.parts.any((x) => partState(x.id).busy))) {
        await _settings.setModelOption(k.name, null);
      }
      if (active(k) == null) {
        final any = optionsOf(k).where(isInstalled).lastOrNull;
        if (any != null) await _settings.setModelOption(k.name, any.id);
      }
    }
  }

  Future<void> _findRetired() async {
    final dir = (await _files.modelsDir()).path;
    final found = <RetiredModel, int>{};
    for (final m in retiredModels) {
      final f = File(p.join(dir, m.fileName));
      if (await f.exists()) found[m] = await f.length();
    }
    retired.value = found;
  }

  Future<void> deleteRetired(RetiredModel m) async {
    final f = File(p.join((await _files.modelsDir()).path, m.fileName));
    if (await f.exists()) await f.delete();
    await (_db.delete(_db.modelInstalls)..where((r) => r.modelId.equals(m.id))).go();
    retired.remove(m);
  }

  // ------------------------------------------------------------- download

  /// Installs [o]: uses what is on the device already, downloads the rest.
  /// Refuses options this device can't run safely.
  Future<bool> download(ModelOption o) async {
    if (profile.value.totalBytes > 0 && !MemoryPolicy.fits(o, profile.value)) return false;
    // Selected right away, so it is in use the moment it is complete.
    if (active(o.kind) == null) await _settings.setModelOption(o.kind.name, o.id);
    final missing = [
      for (final part in o.parts)
        if (!partInstalled(part) && !partState(part.id).busy) part,
    ];
    // Shown as busy at once; looking for files and hashing takes seconds.
    for (final part in missing) {
      parts[part.id] = PartState(ModelPhase.queued, progress: partState(part.id).progress);
      _touch(part.id);
    }
    for (final part in missing) {
      if (await _adoptLocal(part)) continue;
      if (partState(part.id).phase != ModelPhase.queued) continue; // cancelled meanwhile
      await _start(part, o);
    }
    return true;
  }

  Future<void> _start(ModelPart part, ModelOption o) async {
    final dir = await _files.modelsDir();
    final relative = p.relative(dir.path, from: (await _files.root()).path);
    await _saveRow(part, 'downloading');
    final n = o.parts.indexOf(part) + 1;
    final title =
        '${'models_${o.kind.name}'.tr} (${o.parts.length > 1 ? '$n/${o.parts.length}' : 'model_tier_${o.tier.name}'.tr})';
    if (!await _downloads.enqueue(part, directory: relative, title: title)) _scheduleRetry(part);
  }

  ModelOption _optionWith(ModelPart part) => allOptions.firstWhere(
    (o) => o.parts.contains(part) && chosen(o.kind)?.id == o.id,
    orElse: () {
      return allOptions.firstWhere((o) => o.parts.contains(part));
    },
  );

  Future<void> pause(ModelOption o) async {
    for (final part in o.parts) {
      final s = partState(part.id);
      _timers.remove(part.id)?.cancel();
      if (s.phase == ModelPhase.waitingRetry) {
        parts[part.id] = PartState(ModelPhase.paused, progress: s.progress);
        await _saveRow(part, 'paused');
      } else if (s.phase == ModelPhase.downloading || s.phase == ModelPhase.queued) {
        await _saveRow(part, 'paused');
        if (!await _downloads.pause(part)) {
          // Not started yet, or the server can't continue: stop it. Resuming
          // starts this part again, the others keep what they have.
          await _downloads.cancel(part);
          parts[part.id] = const PartState(ModelPhase.paused);
        }
      }
    }
  }

  /// Continues a paused or failed option: only what is missing.
  Future<void> resume(ModelOption o) async {
    for (final part in o.parts) {
      final s = partState(part.id);
      if (s.phase == ModelPhase.installed || s.phase == ModelPhase.downloading || s.phase == ModelPhase.verifying) {
        continue;
      }
      _attempts.remove(part.id);
      await _resumePart(part);
    }
  }

  Future<void> _resumePart(ModelPart part) async {
    _timers.remove(part.id)?.cancel();
    _touch(part.id);
    final progress = partState(part.id).progress;
    parts[part.id] = PartState(ModelPhase.queued, progress: progress);
    await _saveRow(part, 'downloading');
    if (await _downloads.resume(part)) {
      parts[part.id] = PartState(ModelPhase.downloading, progress: progress);
      return;
    }
    await _downloads.cancel(part);
    if (await _adoptLocal(part)) return;
    parts[part.id] = const PartState(ModelPhase.queued);
    await _start(part, _optionWith(part));
  }

  /// Stops and removes everything this option was downloading. Parts that
  /// another installed option uses stay.
  Future<void> cancel(ModelOption o) => _remove(o);

  Future<void> delete(ModelOption o) => _remove(o);

  Future<void> _remove(ModelOption o) async {
    for (final part in o.parts) {
      final shared = allOptions.any((x) => x.id != o.id && x.parts.any((y) => y.id == part.id) && _keeps(x));
      if (shared) continue;
      _timers.remove(part.id)?.cancel();
      _attempts.remove(part.id);
      parts[part.id] = PartState.none;
      await _downloads.cancel(part);
      final path = await pathFor(part);
      for (final f in [File(path), File('$path.part')]) {
        if (await f.exists()) await f.delete();
      }
      await PromptMemory(_files).forget(part.id);
      await (_db.delete(_db.modelInstalls)..where((r) => r.modelId.equals(part.id))).go();
    }
    if (chosen(o.kind)?.id == o.id) {
      final other = optionsOf(o.kind).where((x) => x.id != o.id && isInstalled(x)).lastOrNull;
      await _settings.setModelOption(o.kind.name, other?.id);
    }
  }

  /// Installed or on its way: its shared parts must not be taken away.
  bool _keeps(ModelOption o) => o.parts
      .where((x) => x.role != PartRole.voiceActivity)
      .any((x) => partInstalled(x) || partState(x.id).busy || partState(x.id).phase == ModelPhase.paused);

  Future<bool> select(ModelOption o) async {
    if (!isInstalled(o)) return false;
    if (profile.value.totalBytes > 0 && !MemoryPolicy.fits(o, profile.value)) return false;
    await _settings.setModelOption(o.kind.name, o.id);
    return true;
  }

  // ------------------------------------------------------------- retries

  final _attempts = <String, int>{};
  final _timers = <String, Timer>{};
  final _lastSign = <String, DateTime>{};
  static const maxAutoRetries = 12;

  void _touch(String id) => _lastSign[id] = DateTime.now();

  void _scheduleRetry(ModelPart part, {double? progress}) {
    final at = progress ?? partState(part.id).progress;
    final n = (_attempts[part.id] ?? 0) + 1;
    _attempts[part.id] = n;
    if (n > maxAutoRetries) {
      parts[part.id] = PartState(ModelPhase.failed, failure: ModelFailure.network, progress: at);
      unawaited(_saveRow(part, 'failed'));
      return;
    }
    // 5 s, 10 s, 20 s … capped at 5 minutes.
    final delay = Duration(seconds: (5 * (1 << (n - 1))).clamp(5, 300));
    parts[part.id] = PartState(ModelPhase.waitingRetry, progress: at, retryAt: DateTime.now().add(delay));
    _timers[part.id]?.cancel();
    _timers[part.id] = Timer(delay, () => _resumePart(part));
  }

  @visibleForTesting
  void retryNow() {
    for (final id in _timers.keys.toList()) {
      final part = partById(id);
      if (part != null) unawaited(_resumePart(part));
    }
  }

  /// A part that says "downloading" but hasn't moved for a minute and a half
  /// is asked about, and restarted if nobody is working on it. Without this a
  /// lost update leaves a progress bar that never ends.
  @visibleForTesting
  Future<void> checkStalled({DateTime? now}) async {
    final t = now ?? DateTime.now();
    for (final part in allParts) {
      final s = partState(part.id);
      if (s.phase != ModelPhase.downloading && s.phase != ModelPhase.queued) continue;
      if (t.difference(_lastSign[part.id] ?? t) < const Duration(seconds: 90)) continue;
      _touch(part.id);
      switch (await _downloads.record(part)) {
        case PartRecord.complete:
          unawaited(_verifyAndInstall(part));
        case PartRecord.paused:
          parts[part.id] = PartState(ModelPhase.paused, progress: s.progress);
        case PartRecord.active:
          final now = await _downloads.progressOf(part);
          if (now > s.progress) {
            parts[part.id] = PartState(ModelPhase.downloading, progress: now);
          } else {
            _scheduleRetry(part);
          }
        case PartRecord.failed || PartRecord.none:
          _scheduleRetry(part);
      }
    }
  }

  void _onEvent(PartEvent e) {
    final part = partById(e.partId);
    if (part == null) return;
    final s = partState(part.id);
    // Late news about something cancelled or finished.
    if (s.phase == ModelPhase.installed || (s.phase == ModelPhase.notInstalled && e.kind != PartEventKind.complete)) {
      return;
    }
    _touch(part.id);
    switch (e.kind) {
      case PartEventKind.queued:
        parts[part.id] = PartState(ModelPhase.queued, progress: s.progress);
      case PartEventKind.progress:
        if (s.phase == ModelPhase.verifying) return;
        if ((e.progress ?? 0) > s.progress) _attempts.remove(part.id);
        parts[part.id] = PartState(
          ModelPhase.downloading,
          progress: e.progress ?? s.progress,
          mbPerSecond: e.mbPerSecond ?? s.mbPerSecond,
        );
      case PartEventKind.paused:
        parts[part.id] = PartState(ModelPhase.paused, progress: s.progress);
      case PartEventKind.complete:
        _attempts.remove(part.id);
        _timers.remove(part.id)?.cancel();
        unawaited(_verifyAndInstall(part));
      case PartEventKind.canceled:
        // Cancelled by us: the new state is set already. Cancelled by the
        // system: carry on later.
        if (s.phase == ModelPhase.downloading) _scheduleRetry(part);
      case PartEventKind.offline:
        _scheduleRetry(part);
      case PartEventKind.storageFull:
        _fail(part, ModelFailure.storage);
      case PartEventKind.refused:
        _fail(part, ModelFailure.network);
    }
  }

  void _fail(ModelPart part, ModelFailure why) {
    parts[part.id] = PartState(ModelPhase.failed, failure: why, progress: partState(part.id).progress);
    unawaited(_saveRow(part, 'failed'));
  }

  // ------------------------------------------------------------- checking

  Future<void> _verifyAndInstall(ModelPart part) async {
    if (partState(part.id).phase == ModelPhase.verifying) return;
    parts[part.id] = const PartState(ModelPhase.verifying, progress: 1);
    final path = await pathFor(part);
    final file = File('$path.part');
    final ok = await matches(file.path, part.sizeBytes, part.sha256);
    if (partState(part.id).phase != ModelPhase.verifying) return; // cancelled meanwhile
    if (!ok) {
      if (await file.exists()) await file.delete();
      await _downloads.cancel(part);
      _fail(part, ModelFailure.checksum);
      return;
    }
    await file.rename(path);
    await _downloads.cancel(part);
    await _installed(part);
  }

  Future<void> _installed(ModelPart part) async {
    await _saveRow(part, 'installed');
    parts[part.id] = PartState.done;
    for (final o in allOptions) {
      if (!o.parts.contains(part) || !isInstalled(o)) continue;
      if (active(o.kind) == null) await _settings.setModelOption(o.kind.name, o.id);
      onInstalled?.call(o);
    }
  }

  static Future<bool> _hasSize(File f, ModelPart part) async => await f.exists() && await f.length() == part.sizeBytes;

  /// Size and SHA-256. Hashing several gigabytes happens off the UI thread.
  static Future<bool> matches(String path, int size, String sha) async {
    final f = File(path);
    if (!await f.exists() || await f.length() != size) return false;
    return Isolate.run(() async => (await sha256.bind(File(path).openRead()).first).toString() == sha.toLowerCase());
  }

  // ------------------------------------------------- files already here

  /// Where a model file may already be. Only places this app may read
  /// without asking: its own folders on both systems, including the ones a
  /// computer can copy files to over USB.
  static Future<List<Directory>> _defaultSearchDirs() async => [
    if (Platform.isAndroid) ...?await getExternalStorageDirectories(),
    await getApplicationDocumentsDirectory(),
  ];

  /// Uses a copy of [part] that is on the device already instead of
  /// downloading it. A file counts only if its size and checksum match.
  Future<bool> _adoptLocal(ModelPart part) async {
    final path = await pathFor(part);
    final own = [File(path), File('$path.part')];
    final others = <File>[];
    try {
      for (final dir in await searchDirs()) {
        if (!await dir.exists()) continue;
        await for (final e in dir.list(recursive: true, followLinks: false)) {
          if (e is File && p.extension(e.path) == p.extension(part.fileName)) others.add(e);
        }
      }
    } on Exception {
      // An unreadable folder is no reason not to download.
    }
    for (final f in [...own, ...others]) {
      if (!await _hasSize(f, part)) continue;
      parts[part.id] = const PartState(ModelPhase.verifying, progress: 1);
      if (!await matches(f.path, part.sizeBytes, part.sha256)) {
        parts[part.id] = const PartState(ModelPhase.queued);
        continue;
      }
      if (partState(part.id).phase != ModelPhase.verifying) return true; // cancelled meanwhile
      if (f.path != path) own.contains(f) ? await f.rename(path) : await f.copy(path);
      await _installed(part);
      return true;
    }
    return false;
  }

  /// Installs a model file the person picked, for phones without a good
  /// connection. The file is recognised by its contents, not its name.
  Future<ImportResult> importFile(String source) async {
    final f = File(source);
    if (!await f.exists()) return ImportResult.unknownFile;
    final size = await f.length();
    final candidates = allParts.where((x) => x.sizeBytes == size).toList();
    if (candidates.isEmpty) return ImportResult.unknownFile;
    for (final part in candidates) {
      if (!await matches(source, part.sizeBytes, part.sha256)) continue;
      if (partInstalled(part)) return ImportResult.installed;
      final path = await pathFor(part);
      try {
        await _downloads.cancel(part);
        await f.copy('$path.part');
        await File('$path.part').rename(path);
      } on FileSystemException {
        final half = File('$path.part');
        if (await half.exists()) await half.delete();
        return ImportResult.noSpace;
      }
      await _installed(part);
      return ImportResult.installed;
    }
    return ImportResult.damaged;
  }

  Future<void> _saveRow(ModelPart part, String status) => _db
      .into(_db.modelInstalls)
      .insertOnConflictUpdate(
        ModelInstallsCompanion.insert(
          modelId: part.id,
          status: status,
          fileName: part.fileName,
          bytes: Value(part.sizeBytes),
          updatedAt: DateTime.now().toUtc(),
        ),
      );

  @override
  void onClose() {
    _connSub?.cancel();
    _watchdog?.cancel();
    for (final t in _timers.values) {
      t.cancel();
    }
    _sub?.cancel();
    super.onClose();
  }
}
