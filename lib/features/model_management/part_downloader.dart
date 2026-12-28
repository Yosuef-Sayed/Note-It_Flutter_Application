import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:get/get.dart';

import 'model_catalog.dart';

enum PartEventKind { queued, progress, paused, complete, canceled, offline, storageFull, refused }

class PartEvent {
  const PartEvent(this.partId, this.kind, {this.progress, this.mbPerSecond});
  final String partId;
  final PartEventKind kind;
  final double? progress;
  final double? mbPerSecond;
}

/// What the system's downloader still knows about a part after a restart.
enum PartRecord { none, active, paused, complete, failed }

/// The downloads themselves, apart from the logic that decides about them, so
/// that logic can be tested without a network or a phone.
abstract interface class PartDownloader {
  Stream<PartEvent> get events;
  Future<void> start();

  /// Downloads to `<directory>/<fileName>.part` inside the app's support
  /// directory.
  Future<bool> enqueue(ModelPart part, {required String directory, required String title});
  Future<bool> pause(ModelPart part);

  /// Continues from the bytes already there. False when that isn't possible.
  Future<bool> resume(ModelPart part);
  Future<void> cancel(ModelPart part);
  Future<PartRecord> record(ModelPart part);
  Future<double> progressOf(ModelPart part);
}

/// The file named in the resume data of iOS, a property list in base64.
String? pausedFileName(String resumeData) {
  try {
    return RegExp(r'CFNetworkDownload_\w+\.tmp').stringMatch(latin1.decode(base64.decode(resumeData)));
  } on FormatException {
    return null;
  }
}

class BackgroundPartDownloader implements PartDownloader {
  final _dl = FileDownloader();
  final _events = StreamController<PartEvent>.broadcast();
  static const _group = 'models';

  static String _id(ModelPart p) => 'model:${p.id}';

  @override
  Stream<PartEvent> get events => _events.stream;

  @override
  Future<void> start() async {
    await _dl.configure(
      globalConfig: [
        (Config.checkAvailableSpace, 200),
        // Fail a stalled request after a minute (then resume) instead of
        // spinning forever on a half-dead Wi-Fi.
        (Config.requestTimeout, const Duration(seconds: 60)),
      ],
      // Large downloads run as a foreground service on Android so the system
      // doesn't stop them after a few minutes in the background.
      androidConfig: [(Config.runInForeground, Config.whenAble)],
    );
    _dl.configureNotificationForGroup(
      _group,
      running: TaskNotification('{displayName}', 'notif_dl_running'.tr),
      complete: TaskNotification('{displayName}', 'model_download_done'.tr),
      error: TaskNotification('{displayName}', 'notif_dl_error'.tr),
      paused: TaskNotification('{displayName}', 'model_paused'.tr),
      progressBar: true,
    );
    _dl.updates.listen(_onUpdate);
    await _dl.start(doTrackTasks: true, markDownloadedComplete: true, doRescheduleKilledTasks: true);
  }

  void _onUpdate(TaskUpdate u) {
    final id = u.task.metaData;
    if (partById(id) == null) return;
    switch (u) {
      case TaskProgressUpdate(:final progress, :final networkSpeed):
        if (progress >= 0 && progress <= 1) {
          _events.add(
            PartEvent(
              id,
              PartEventKind.progress,
              progress: progress,
              mbPerSecond: networkSpeed > 0 ? networkSpeed : null,
            ),
          );
        }
      case TaskStatusUpdate(:final status, :final exception):
        final kind = switch (status) {
          TaskStatus.enqueued => PartEventKind.queued,
          TaskStatus.running || TaskStatus.waitingToRetry => PartEventKind.progress,
          TaskStatus.paused => PartEventKind.paused,
          TaskStatus.complete => PartEventKind.complete,
          TaskStatus.canceled => PartEventKind.canceled,
          TaskStatus.notFound => PartEventKind.refused,
          TaskStatus.failed => _failure(exception),
        };
        _events.add(PartEvent(id, kind));
    }
  }

  /// DNS errors, timeouts, dropped connections and server hiccups pass by
  /// themselves. A full disk and a refusal by the server don't.
  static PartEventKind _failure(TaskException? e) {
    if (e is TaskFileSystemException || (e?.description.toLowerCase().contains('space') ?? false)) {
      return PartEventKind.storageFull;
    }
    if (e is TaskHttpException) {
      final c = e.httpResponseCode;
      // 416: the part file no longer matches the server's; start it over.
      if (c >= 400 && c < 500 && c != 408 && c != 416 && c != 429) return PartEventKind.refused;
    }
    return PartEventKind.offline;
  }

  Future<DownloadTask?> _task(ModelPart p) async {
    final rec = await _dl.database.recordForId(_id(p));
    final task = rec?.task;
    return task is DownloadTask ? task : null;
  }

  @override
  Future<bool> enqueue(ModelPart p, {required String directory, required String title}) => _dl.enqueue(
    DownloadTask(
      taskId: _id(p),
      url: '${p.url}',
      filename: '${p.fileName}.part',
      directory: directory,
      baseDirectory: BaseDirectory.applicationSupport,
      group: _group,
      updates: Updates.statusAndProgress,
      allowPause: true,
      retries: 5,
      metaData: p.id,
      displayName: title,
    ),
  );

  @override
  Future<bool> pause(ModelPart p) async {
    final task = await _task(p);
    return task != null && await _dl.pause(task);
  }

  @override
  Future<bool> resume(ModelPart p) async {
    final task = await _task(p);
    return task != null && await _dl.resume(task);
  }

  @override
  Future<void> cancel(ModelPart p) async {
    final half = Platform.isIOS ? await _pausedFile(p) : null;
    await _dl.cancelTaskWithId(_id(p));
    await _dl.database.deleteRecordWithId(_id(p));
    if (half != null && await half.exists()) await half.delete();
  }

  /// iOS moves the bytes of a paused download to the app's temporary folder.
  /// The downloader leaves them there when the download is cancelled, which
  /// can be gigabytes.
  Future<File?> _pausedFile(ModelPart p) async {
    // ignore: invalid_use_of_visible_for_testing_member
    final data = (await _dl.downloaderForTesting.getResumeData(_id(p)))?.data;
    final name = data == null ? null : pausedFileName(data);
    return name == null ? null : File('${Directory.systemTemp.path}/$name');
  }

  @override
  Future<PartRecord> record(ModelPart p) async {
    final rec = await _dl.database.recordForId(_id(p));
    if (rec == null) return PartRecord.none;
    return switch (rec.status) {
      TaskStatus.paused => PartRecord.paused,
      TaskStatus.complete => PartRecord.complete,
      // The record may say "running" although the process that ran it is long
      // gone. Only the system knows what is really going on; a record it
      // doesn't confirm would show a progress bar that never moves.
      TaskStatus.running ||
      TaskStatus.enqueued ||
      TaskStatus.waitingToRetry => await _dl.taskForId(_id(p)) != null ? PartRecord.active : PartRecord.failed,
      _ => PartRecord.failed,
    };
  }

  @override
  Future<double> progressOf(ModelPart p) async =>
      ((await _dl.database.recordForId(_id(p)))?.progress ?? 0).clamp(0, 1).toDouble();
}
