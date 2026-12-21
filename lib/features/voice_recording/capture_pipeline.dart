import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/services/settings_service.dart';
import '../../data/database/app_database.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/organizer_contract.dart';
import '../ai_assistant/ai_engines.dart';
import '../notifications/notification_service.dart';

/// Persistent, resumable processing queue for voice captures:
///
///   recorded → transcribing → transcribed → analyzing → completed
///
/// Each step is persisted before and after it runs, so if the OS kills the
/// app at any point the capture resumes from the last completed step on the
/// next launch. The audio file is never deleted by the pipeline.
class CapturePipeline extends GetxService {
  CapturePipeline({required this.transcriber, required this.organizer});
  final Transcriber transcriber;
  final Organizer organizer;

  final CaptureRepository _captures = sl<CaptureRepository>();
  final busyId = RxnString();
  final progress = 0.obs;
  bool _running = false;

  static const maxAttempts = 3;

  /// Processes everything pending, one capture at a time.
  Future<void> kick() async {
    if (_running) return;
    _running = true;
    try {
      while (true) {
        final pending = (await _captures.pending()).where((c) => c.attempts < maxAttempts).toList();
        if (pending.isEmpty) break;
        try {
          await _process(pending.first);
        } on AiUnavailable {
          // Not enough free memory right now: leave the queue intact and
          // try again on the next kick (app resume / next capture).
          break;
        }
      }
    } finally {
      _running = false;
      busyId.value = null;
    }
  }

  Future<void> retry(String id) async {
    final c = await _captures.get(id);
    if (c == null) return;
    // Needs-model / failed captures restart from the last completed step.
    final next = (c.transcript?.isNotEmpty ?? false) ? CaptureStatus.transcribed : CaptureStatus.recorded;
    await _captures.update(id, status: next, clearError: true);
    await _resetAttempts(id);
    unawaited(kick());
  }

  /// Re-queues captures that were waiting for a model (called after a
  /// model finishes installing).
  Future<void> resumeWaiting() async {
    for (final c in await _captures.watchRecent(limit: 50).first) {
      if (c.status == CaptureStatus.needsModel) await retry(c.id);
    }
  }

  Future<void> _resetAttempts(String id) =>
      sl<AppDatabase>().customStatement('UPDATE captures SET attempts = 0 WHERE id = ?', [id]);

  Future<void> _process(VoiceCapture c) async {
    busyId.value = c.id;
    progress.value = 0;
    await _captures.update(c.id, incrementAttempts: true);
    var transcript = c.transcript;
    try {
      if (transcript == null ||
          transcript.isEmpty ||
          c.status == CaptureStatus.recorded ||
          c.status == CaptureStatus.transcribing) {
        await _captures.update(c.id, status: CaptureStatus.transcribing);
        final dir = await sl<FileStorage>().recordingsDir();
        final path = FileStorage.resolveInside(dir.path, c.audioPath);
        if (!await File(path).exists()) throw const FileSystemException('Recording missing');
        final lang = Get.find<SettingsService>().captureLanguage.value;
        final r = await transcriber.transcribe(path, language: lang, onProgress: (p) => progress.value = p);
        transcript = r.text;
        await _captures.update(c.id, status: CaptureStatus.transcribed, transcript: transcript, language: r.language);
      }
      if (transcript.trim().isEmpty) {
        await _captures.update(c.id, status: CaptureStatus.completed, resultJson: jsonEncode({'items': []}));
        return;
      }

      await _captures.update(c.id, status: CaptureStatus.analyzing);
      final items = await organizer.organize(transcript, LocalDate.today());
      final created = await createEntries(c.id, items);
      await _captures.update(
        c.id,
        status: CaptureStatus.completed,
        resultJson: jsonEncode({'items': created}),
        clearError: true,
      );
      await _notify(c.id, 'notif_capture_done_title'.tr, 'notif_capture_done_body'.trWith({'count': created.length}));
    } on AiUnavailable catch (e) {
      switch (e.reason) {
        case AiUnavailableReason.noSpeechModel:
          await _captures.update(c.id, status: CaptureStatus.needsModel, error: 'speech');
        case AiUnavailableReason.noOrganizerModel:
          await _captures.update(c.id, status: CaptureStatus.needsModel, error: 'organizer');
          await _notify(c.id, 'notif_capture_done_title'.tr, 'notif_capture_needs_model'.tr);
        case AiUnavailableReason.insufficientMemory:
          // Not the capture's fault: keep it pending for a later attempt.
          await _captures.update(
            c.id,
            status: transcript == null ? CaptureStatus.recorded : CaptureStatus.transcribed,
            error: 'memory',
          );
          await _resetAttempts(c.id);
          rethrow;
      }
    } catch (e, st) {
      if (kDebugMode) debugPrint('capture ${c.id} failed: $e\n$st');
      final fresh = await _captures.get(c.id);
      final exhausted = (fresh?.attempts ?? maxAttempts) >= maxAttempts;
      await _captures.update(
        c.id,
        status: exhausted
            ? CaptureStatus.failed
            : (transcript == null ? CaptureStatus.recorded : CaptureStatus.transcribed),
        // Store the error type only — never transcript content — in logs/DB.
        error: e.runtimeType.toString(),
      );
      if (exhausted) await _notify(c.id, 'capture_failed'.tr, '');
    }
  }

  /// Creates notes/tasks atomically: either every item of a capture is
  /// saved, or none is (so a crash can't produce half results or
  /// duplicates on retry).
  Future<List<Map<String, String>>> createEntries(
    String captureId,
    List<OrganizedItem> items, {
    bool replacePrevious = true,
  }) async {
    final db = sl<AppDatabase>();
    final notes = sl<NoteRepository>();
    final tasks = sl<TaskRepository>();
    final org = sl<OrganizationRepository>();
    final created = <Map<String, String>>[];
    await db.transaction(() async {
      // Idempotency: remove tasks left by an earlier interrupted attempt of
      // the same capture (never for repeated note extractions).
      if (replacePrevious) {
        for (final t in await (db.select(db.tasks)..where((x) => x.sourceCaptureId.equals(captureId))).get()) {
          await tasks.deleteForever(t.id);
        }
      }
      for (final item in items) {
        final tagIds = <String>[for (final name in item.tags) (await org.ensureTag(name)).id];
        if (item.kind == OrganizedKind.task) {
          final t = await tasks.create(
            title: item.title,
            notes: item.details,
            priority: item.priority,
            dueDate: item.date,
            dueMinute: item.minute,
            reminderMinutesBefore: item.date != null ? (Get.find<SettingsService>().defaultReminder.value) : null,
            tagIds: tagIds,
            sourceCaptureId: captureId,
          );
          created.add({'type': 'task', 'id': t.id});
        } else {
          final n = await notes.create(
            title: item.title,
            plainText: item.details.isEmpty ? item.title : item.details,
            tagIds: tagIds,
            source: NoteSource.voice,
          );
          created.add({'type': 'note', 'id': n.id});
        }
      }
    });
    if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
    return created;
  }

  /// "Save as note" when the user doesn't want to install an organizer.
  Future<void> saveTranscriptAsNote(String captureId) async {
    final c = await _captures.get(captureId);
    final t = c?.transcript;
    if (c == null || t == null || t.isEmpty) return;
    final created = await createEntries(captureId, [OrganizerValidator.fallbackNote(t)]);
    await _captures.update(
      captureId,
      status: CaptureStatus.completed,
      resultJson: jsonEncode({'items': created}),
      clearError: true,
    );
  }

  Future<void> _notify(String id, String title, String body) async {
    if (!Get.isRegistered<NotificationService>()) return;
    // Don't notify about the capture the user is currently looking at.
    if (Get.currentRoute.startsWith('/capture') && Get.arguments == id) return;
    await Get.find<NotificationService>().showCaptureResult(id, title: title, body: body);
  }
}
