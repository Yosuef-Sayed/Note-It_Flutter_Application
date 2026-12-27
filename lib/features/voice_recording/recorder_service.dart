import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';

enum RecorderState { idle, recording, paused }

enum RecordStartResult { started, permissionDenied, busy, failed }

/// Records 16 kHz mono PCM WAV - exactly what whisper.cpp consumes, so no
/// conversion step is needed and nothing is lost to compression.
///
/// On Android a foreground service (type `microphone`) keeps recording
/// alive when the user leaves the app; on iOS the `audio` background mode
/// does the same once recording started in the foreground.
class RecorderService extends GetxService {
  /// Created on first use: constructing it opens a native session.
  AudioRecorder get _recorder => _opened ??= AudioRecorder();
  AudioRecorder? _opened;
  final state = RecorderState.idle.obs;
  final elapsed = Duration.zero.obs;

  /// Recent normalized levels (0..1) for the live waveform.
  final levels = <double>[].obs;
  String? _currentPath;
  String? _captureId;
  Timer? _ticker;
  StreamSubscription<Amplitude>? _amp;
  final _watch = Stopwatch();

  static const maxDuration = Duration(minutes: 15);

  bool get isActive => state.value != RecorderState.idle;

  Future<RecorderService> init() async {
    if (Platform.isAndroid) {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'recording',
          channelName: 'channel_recording'.tr,
          channelImportance: NotificationChannelImportance.LOW,
          priority: NotificationPriority.LOW,
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.nothing(),
          allowWakeLock: true,
          autoRunOnBoot: false,
        ),
      );
    }
    await recoverInterrupted();
    return this;
  }

  Future<bool> hasPermission() => _recorder.hasPermission(request: false);

  Future<RecordStartResult> start() async {
    if (isActive) return RecordStartResult.busy;
    if (!await _recorder.hasPermission()) return RecordStartResult.permissionDenied;
    final dir = await sl<FileStorage>().recordingsDir();
    final id = const Uuid().v4();
    final name = '$id.wav';
    _currentPath = p.join(dir.path, name);
    try {
      if (Platform.isAndroid) {
        await FlutterForegroundTask.startService(
          serviceTypes: [ForegroundServiceTypes.microphone],
          notificationTitle: 'app_name'.tr,
          notificationText: 'recording_notification'.tr,
          callback: recorderTaskCallback,
        );
      }
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
          echoCancel: false,
          noiseSuppress: true,
          // Phone calls and Siri pause the recording instead of killing it.
          audioInterruption: AudioInterruptionMode.pause,
        ),
        path: _currentPath!,
      );
    } catch (_) {
      await _stopService();
      _currentPath = null;
      return RecordStartResult.failed;
    }
    // Persist immediately so a crash mid-recording is recoverable.
    final cap = await sl<CaptureRepository>().create(audioPath: name);
    await sl<CaptureRepository>().update(cap.id, status: CaptureStatus.recording);
    _captureId = cap.id;
    levels.clear();
    elapsed.value = Duration.zero;
    _watch
      ..reset()
      ..start();
    state.value = RecorderState.recording;
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      elapsed.value = _watch.elapsed;
      if (_watch.elapsed >= maxDuration) unawaited(stop());
    });
    _amp = _recorder.onAmplitudeChanged(const Duration(milliseconds: 80)).listen((a) {
      // dBFS (-60..0) → 0..1 with a gentle curve.
      final v = ((a.current + 60) / 60).clamp(0.0, 1.0);
      levels.add(v * v);
      if (levels.length > 120) levels.removeRange(0, levels.length - 120);
    });
    return RecordStartResult.started;
  }

  Future<void> pause() async {
    if (state.value != RecorderState.recording) return;
    await _recorder.pause();
    _watch.stop();
    state.value = RecorderState.paused;
  }

  Future<void> resume() async {
    if (state.value != RecorderState.paused) return;
    await _recorder.resume();
    _watch.start();
    state.value = RecorderState.recording;
  }

  /// Finishes the recording and returns the saved capture id.
  Future<String?> stop() async {
    if (!isActive) return null;
    _ticker?.cancel();
    await _amp?.cancel();
    _watch.stop();
    final path = await _recorder.stop();
    await _stopService();
    state.value = RecorderState.idle;
    final id = _captureId;
    _captureId = null;
    final file = File(path ?? _currentPath ?? '');
    if (id == null) return null;
    // Under half a second is an accidental tap: discard.
    if (_watch.elapsed < const Duration(milliseconds: 600) || !await file.exists()) {
      await _discard(id, file);
      return null;
    }
    await sl<CaptureRepository>().update(id, status: CaptureStatus.recorded, durationMs: _watch.elapsed.inMilliseconds);
    return id;
  }

  Future<void> cancel() async {
    if (!isActive) return;
    _ticker?.cancel();
    await _amp?.cancel();
    await _recorder.cancel();
    await _stopService();
    state.value = RecorderState.idle;
    final id = _captureId;
    _captureId = null;
    if (id != null) await _discard(id, File(_currentPath ?? ''));
  }

  Future<void> _discard(String id, File f) async {
    if (await f.exists()) await f.delete();
    await sl<CaptureRepository>().delete(id);
  }

  Future<void> _stopService() async {
    if (Platform.isAndroid && await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  /// After the OS killed the app mid-recording, the WAV header still has
  /// zero lengths. Repair it from the file size so the audio is kept.
  Future<void> recoverInterrupted() async {
    final repo = sl<CaptureRepository>();
    final dir = await sl<FileStorage>().recordingsDir();
    for (final c in await repo.watchRecent(limit: 20).first) {
      if (c.status != CaptureStatus.recording) continue;
      final f = File(FileStorage.resolveInside(dir.path, c.audioPath));
      if (!await f.exists() || await f.length() <= 44 + 16000) {
        if (await f.exists()) await f.delete();
        await repo.delete(c.id);
        continue;
      }
      final ms = await repairWavHeader(f);
      await repo.update(c.id, status: CaptureStatus.recorded, durationMs: ms);
    }
  }

  /// Rewrites RIFF/data chunk sizes; returns the audio duration in ms
  /// (16 kHz, 16-bit, mono).
  static Future<int> repairWavHeader(File f) async {
    final len = await f.length();
    final raf = await f.open(mode: FileMode.append);
    try {
      final header = ByteData(4);
      await raf.setPosition(4);
      header.setUint32(0, len - 8, Endian.little);
      await raf.writeFrom(header.buffer.asUint8List());
      await raf.setPosition(40);
      header.setUint32(0, len - 44, Endian.little);
      await raf.writeFrom(header.buffer.asUint8List());
    } finally {
      await raf.close();
    }
    return ((len - 44) / 32).round(); // 32 bytes per ms
  }

  @override
  void onClose() {
    _ticker?.cancel();
    _amp?.cancel();
    _opened?.dispose();
    super.onClose();
  }
}

/// Foreground-service entry point. The service only keeps the process (and
/// therefore the microphone session) alive; recording runs in the app.
@pragma('vm:entry-point')
void recorderTaskCallback() => FlutterForegroundTask.setTaskHandler(_KeepAliveHandler());

class _KeepAliveHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}
  @override
  void onRepeatEvent(DateTime timestamp) {}
  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();
}
