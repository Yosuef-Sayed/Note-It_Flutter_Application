import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:background_downloader/background_downloader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:get/get.dart' hide Value;
import 'package:path/path.dart' as p;

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../core/services/settings_service.dart';
import '../../data/database/app_database.dart';
import 'device_profile.dart';
import 'model_catalog.dart';

enum ModelPhase { notInstalled, queued, downloading, paused, waitingRetry, verifying, installed, failed }

enum ModelFailure { network, checksum, size, storage, unknown }

class ModelState {
  const ModelState(this.phase, {this.progress = 0, this.failure, this.speedMbps, this.retryAt});
  final ModelPhase phase;
  final double progress;
  final ModelFailure? failure;

  /// When the next automatic retry happens ([ModelPhase.waitingRetry]).
  final DateTime? retryAt;
  final double? speedMbps;

  bool get busy =>
      phase == ModelPhase.queued ||
      phase == ModelPhase.downloading ||
      phase == ModelPhase.verifying ||
      phase == ModelPhase.waitingRetry;
  static const none = ModelState(ModelPhase.notInstalled);
}

/// Downloads, verifies, installs and selects on-device models.
///
/// Integrity: a download is written to `<file>.part`; only after its byte
/// size and SHA-256 match the catalog is it atomically renamed into place.
/// An interrupted or corrupt file can therefore never be loaded.
class ModelManager extends GetxService {
  ModelManager({AppDatabase? db, FileStorage? files, DeviceProfileService? device})
    : _db = db ?? sl<AppDatabase>(),
      _files = files ?? sl<FileStorage>(),
      device = device ?? DeviceProfileService();

  final AppDatabase _db;
  final FileStorage _files;
  final DeviceProfileService device;
  final states = <String, ModelState>{}.obs;
  final profile = DeviceProfile.unknown.obs;
  StreamSubscription<TaskUpdate>? _updates;
  final _downloader = FileDownloader();

  /// Hook for the capture pipeline to resume captures waiting on a model.
  void Function(ModelSpec)? onInstalled;

  static const _group = 'models';
  static String taskIdFor(ModelSpec m) => 'model:${m.id}';

  SettingsService get _settings => Get.find<SettingsService>();

  ModelState stateOf(String id) => states[id] ?? ModelState.none;
  bool isInstalled(String? id) => id != null && stateOf(id).phase == ModelPhase.installed;

  ModelSpec? get activeSpeech {
    final m = modelById(_settings.whisperModelId.value);
    return isInstalled(m?.id) ? m : null;
  }

  ModelSpec? get activeOrganizer {
    final m = modelById(_settings.llmModelId.value);
    return isInstalled(m?.id) ? m : null;
  }

  ModelSpec? get activeTranslator {
    final m = modelById(_settings.translatorModelId.value);
    return isInstalled(m?.id) ? m : null;
  }

  Future<ModelManager> init() async {
    profile.value = await device.refresh();
    await _downloader.configure(
      globalConfig: [
        (Config.checkAvailableSpace, 200),
        // Fail a stalled request after a minute (then auto-resume) instead
        // of spinning forever on a half-dead Wi-Fi.
        (Config.requestTimeout, const Duration(seconds: 60)),
      ],
      // Large downloads run as a foreground service on Android so the OS
      // doesn't stop them after a few minutes in the background.
      androidConfig: [(Config.runInForeground, Config.whenAble)],
    );
    _downloader.configureNotificationForGroup(
      _group,
      running: TaskNotification('{displayName}', 'notif_dl_running'.tr),
      complete: TaskNotification('{displayName}', 'model_download_done'.tr),
      error: TaskNotification('{displayName}', 'notif_dl_error'.tr),
      paused: TaskNotification('{displayName}', 'model_paused'.tr),
      progressBar: true,
    );
    _updates = _downloader.updates.listen(_onUpdate);
    // Connectivity is only a hint (a "connected" Wi-Fi may have no
    // internet): it triggers an early retry, never blocks one.
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) _retryNow();
    });
    await _downloader.start(doTrackTasks: true, markDownloadedComplete: true);
    await _restoreStates();
    return this;
  }

  Future<String> pathFor(ModelSpec m) async => FileStorage.resolveInside((await _files.modelsDir()).path, m.fileName);

  Future<void> _restoreStates() async {
    final rows = {for (final r in await _db.select(_db.modelInstalls).get()) r.modelId: r};
    for (final m in allModels) {
      final row = rows[m.id];
      final file = File(await pathFor(m));
      if (row?.status == 'installed' && await file.exists() && await file.length() == m.sizeBytes) {
        states[m.id] = const ModelState(ModelPhase.installed, progress: 1);
        continue;
      }
      final rec = await _downloader.database.recordForId(taskIdFor(m));
      if (rec != null) {
        switch (rec.status) {
          case TaskStatus.paused:
            states[m.id] = ModelState(ModelPhase.paused, progress: rec.progress.clamp(0, 1));
          case TaskStatus.running || TaskStatus.enqueued || TaskStatus.waitingToRetry:
            states[m.id] = ModelState(ModelPhase.downloading, progress: rec.progress.clamp(0, 1));
          case TaskStatus.complete:
            // Finished while we were not listening: verify now.
            unawaited(_verifyAndInstall(m));
          default:
            states[m.id] = ModelState.none;
        }
      } else {
        states[m.id] = ModelState.none;
      }
    }
    // A selected model that disappeared is deselected.
    if (!isInstalled(_settings.whisperModelId.value)) await _settings.setWhisperModel(null);
    if (!isInstalled(_settings.llmModelId.value)) await _settings.setLlmModel(null);
    if (!isInstalled(_settings.translatorModelId.value)) await _settings.setTranslatorModel(null);
  }

  Future<void> download(ModelSpec m) async {
    if (stateOf(m.id).busy || isInstalled(m.id)) return;
    states[m.id] = const ModelState(ModelPhase.queued);
    final dir = await _files.modelsDir();
    final relativeDir = p.relative(dir.path, from: (await _files.root()).path);
    final task = DownloadTask(
      taskId: taskIdFor(m),
      url: m.url.toString(),
      filename: '${m.fileName}.part',
      directory: relativeDir,
      baseDirectory: BaseDirectory.applicationSupport,
      group: _group,
      updates: Updates.statusAndProgress,
      allowPause: true,
      retries: 5,
      metaData: m.id,
      displayName: m.displayName,
    );
    await _upsertRow(m, 'downloading');
    final ok = await _downloader.enqueue(task);
    if (!ok) states[m.id] = const ModelState(ModelPhase.failed, failure: ModelFailure.unknown);
  }

  Future<void> pause(ModelSpec m) async {
    final rec = await _downloader.database.recordForId(taskIdFor(m));
    if (rec != null && rec.task is DownloadTask) await _downloader.pause(rec.task as DownloadTask);
  }

  Future<void> resume(ModelSpec m) async {
    _retryTimers.remove(m.id)?.cancel();
    final rec = await _downloader.database.recordForId(taskIdFor(m));
    if (rec != null && rec.task is DownloadTask && await _downloader.resume(rec.task as DownloadTask)) {
      // HTTP Range resume from the bytes already on disk.
      states[m.id] = ModelState(ModelPhase.downloading, progress: stateOf(m.id).progress);
    } else {
      // No resume data (server didn't allow ranges): start over safely.
      await _downloader.cancelTaskWithId(taskIdFor(m));
      await _downloader.database.deleteRecordWithId(taskIdFor(m));
      states[m.id] = ModelState.none;
      await download(m);
    }
  }

  /// Retry after a failure: resumes where possible.
  Future<void> retry(ModelSpec m) async {
    _attempts.remove(m.id);
    await resume(m);
  }

  final _attempts = <String, int>{};
  final _retryTimers = <String, Timer>{};
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  static const _maxAutoRetries = 12;

  void _scheduleRetry(ModelSpec m) {
    final n = (_attempts[m.id] ?? 0) + 1;
    _attempts[m.id] = n;
    if (n > _maxAutoRetries) {
      states[m.id] = ModelState(ModelPhase.failed, failure: ModelFailure.network, progress: stateOf(m.id).progress);
      return;
    }
    // 5s, 10s, 20s … capped at 5 minutes.
    final delay = Duration(seconds: (5 * (1 << (n - 1))).clamp(5, 300));
    states[m.id] = ModelState(
      ModelPhase.waitingRetry,
      progress: stateOf(m.id).progress,
      retryAt: DateTime.now().add(delay),
    );
    _retryTimers[m.id]?.cancel();
    _retryTimers[m.id] = Timer(delay, () => resume(m));
  }

  void _retryNow() {
    for (final id in _retryTimers.keys.toList()) {
      final m = modelById(id);
      if (m != null) unawaited(resume(m));
    }
  }

  /// Permanent failures need the user (or a code fix); everything else
  /// (DNS, timeouts, dropped connections, 5xx) is retried automatically.
  static bool _isPermanent(TaskException? e) {
    if (e is TaskHttpException) {
      final c = e.httpResponseCode;
      return c >= 400 && c < 500 && c != 408 && c != 429;
    }
    return false;
  }

  Future<void> cancel(ModelSpec m) async {
    _retryTimers.remove(m.id)?.cancel();
    _attempts.remove(m.id);
    await _downloader.cancelTaskWithId(taskIdFor(m));
    await _downloader.database.deleteRecordWithId(taskIdFor(m));
    await _deleteFiles(m);
    states[m.id] = ModelState.none;
  }

  Future<void> delete(ModelSpec m) async {
    await _deleteFiles(m);
    await (_db.delete(_db.modelInstalls)..where((r) => r.modelId.equals(m.id))).go();
    await _downloader.database.deleteRecordWithId(taskIdFor(m));
    states[m.id] = ModelState.none;
    if (_settings.whisperModelId.value == m.id) await _settings.setWhisperModel(null);
    if (_settings.llmModelId.value == m.id) await _settings.setLlmModel(null);
    if (_settings.translatorModelId.value == m.id) await _settings.setTranslatorModel(null);
  }

  Future<void> select(ModelSpec m) async {
    if (!isInstalled(m.id)) return;
    switch (m.kind) {
      case ModelKind.speech:
        await _settings.setWhisperModel(m.id);
      case ModelKind.organizer:
        await _settings.setLlmModel(m.id);
      case ModelKind.translator:
        await _settings.setTranslatorModel(m.id);
    }
  }

  /// Downloads every model of a recommended bundle that isn't installed.
  Future<void> downloadBundle(ModelBundle b) async {
    for (final m in b.models) {
      if (!isInstalled(m.id) && !stateOf(m.id).busy) await download(m);
    }
  }

  Future<int> installedBytes() async {
    var total = 0;
    for (final m in allModels) {
      if (isInstalled(m.id)) total += m.sizeBytes;
    }
    return total;
  }

  Future<void> _deleteFiles(ModelSpec m) async {
    for (final path in [await pathFor(m), '${await pathFor(m)}.part']) {
      final f = File(path);
      if (await f.exists()) await f.delete();
    }
  }

  ModelSpec? _specFor(Task t) => modelById(t.metaData);

  void _onUpdate(TaskUpdate u) {
    final m = _specFor(u.task);
    if (m == null) return;
    switch (u) {
      case TaskProgressUpdate(:final progress, :final networkSpeed):
        if (progress >= 0 && progress <= 1) {
          states[m.id] = ModelState(
            ModelPhase.downloading,
            progress: progress,
            speedMbps: networkSpeed > 0 ? networkSpeed : null,
          );
        }
      case TaskStatusUpdate(:final status, :final exception):
        switch (status) {
          case TaskStatus.enqueued:
            states[m.id] = const ModelState(ModelPhase.queued);
          case TaskStatus.running || TaskStatus.waitingToRetry:
            states[m.id] = ModelState(ModelPhase.downloading, progress: stateOf(m.id).progress);
          case TaskStatus.paused:
            states[m.id] = ModelState(ModelPhase.paused, progress: stateOf(m.id).progress);
          case TaskStatus.complete:
            _attempts.remove(m.id);
            _retryTimers.remove(m.id)?.cancel();
            unawaited(_verifyAndInstall(m));
          case TaskStatus.canceled:
            states[m.id] = ModelState.none;
          case TaskStatus.notFound:
            states[m.id] = const ModelState(ModelPhase.failed, failure: ModelFailure.network);
            unawaited(_upsertRow(m, 'failed'));
          case TaskStatus.failed:
            final storage =
                exception is TaskFileSystemException ||
                (exception?.description.toLowerCase().contains('space') ?? false);
            if (storage) {
              states[m.id] = const ModelState(ModelPhase.failed, failure: ModelFailure.storage);
              unawaited(_upsertRow(m, 'failed'));
            } else if (_isPermanent(exception)) {
              states[m.id] = const ModelState(ModelPhase.failed, failure: ModelFailure.network);
              unawaited(_upsertRow(m, 'failed'));
            } else {
              _scheduleRetry(m);
            }
        }
    }
  }

  Future<void> _verifyAndInstall(ModelSpec m) async {
    states[m.id] = const ModelState(ModelPhase.verifying, progress: 1);
    final finalPath = await pathFor(m);
    final partPath = '$finalPath.part';
    final result = await verifyFile(partPath, m.sizeBytes, m.sha256);
    if (result != null) {
      final f = File(partPath);
      if (await f.exists()) await f.delete();
      states[m.id] = ModelState(ModelPhase.failed, failure: result);
      await _upsertRow(m, 'failed');
      return;
    }
    await File(partPath).rename(finalPath);
    await _upsertRow(m, 'installed');
    await _downloader.database.deleteRecordWithId(taskIdFor(m));
    states[m.id] = const ModelState(ModelPhase.installed, progress: 1);
    // First installed model of a kind becomes the active one.
    if (m.kind == ModelKind.speech && activeSpeech == null) await select(m);
    if (m.kind == ModelKind.organizer && activeOrganizer == null) await select(m);
    if (m.kind == ModelKind.translator && activeTranslator == null) await select(m);
    onInstalled?.call(m);
  }

  /// Returns null when the file matches, otherwise the failure reason.
  /// Hashing runs in a background isolate (multi-GB files).
  static Future<ModelFailure?> verifyFile(String path, int expectedSize, String expectedSha) => Isolate.run(() async {
    final f = File(path);
    if (!await f.exists()) return ModelFailure.unknown;
    if (await f.length() != expectedSize) return ModelFailure.size;
    final digest = await sha256.bind(f.openRead()).first;
    return digest.toString() == expectedSha.toLowerCase() ? null : ModelFailure.checksum;
  });

  Future<void> _upsertRow(ModelSpec m, String status) => _db
      .into(_db.modelInstalls)
      .insertOnConflictUpdate(
        ModelInstallsCompanion.insert(
          modelId: m.id,
          status: status,
          fileName: m.fileName,
          bytes: Value(m.sizeBytes),
          taskId: Value(taskIdFor(m)),
          updatedAt: DateTime.now().toUtc(),
        ),
      );

  @override
  void onClose() {
    _connSub?.cancel();
    for (final t in _retryTimers.values) {
      t.cancel();
    }
    _updates?.cancel();
    super.onClose();
  }
}
