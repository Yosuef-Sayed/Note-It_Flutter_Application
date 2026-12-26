import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/services/settings_service.dart';
import '../../core/utils/text_normalizer.dart';
import '../../data/database/app_database.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/organizer_contract.dart';
import '../ai_assistant/ai_engines.dart';
import '../ai_assistant/translation.dart';
import '../notifications/notification_service.dart';

/// What to remove when a capture is deleted.
enum CaptureDeleteMode { audioOnly, everything, selected }

/// Persistent, resumable processing queue for voice captures:
///
///   recorded → transcribing → awaitingReview → (user edits / confirms)
///            → transcribed → analyzing → completed
///
/// Every step is persisted before and after it runs, so if the OS kills the
/// app the capture resumes from the last completed step on the next launch.
/// The audio file is never deleted by the pipeline.
class CapturePipeline extends GetxService {
  CapturePipeline({required this.transcriber, required this.organizer, Translator? translator})
    : translator = translator ?? _NoTranslator();
  final Transcriber transcriber;
  final Organizer organizer;
  final Translator translator;

  final CaptureRepository _captures = sl<CaptureRepository>();
  final busyId = RxnString();
  final progress = 0.obs;
  final stage = Rxn<CaptureStatus>();
  bool _running = false;

  static const maxAttempts = 3;

  SettingsService get _settings => Get.find<SettingsService>();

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
          // Not enough free memory right now: keep the queue, retry later.
          break;
        }
      }
    } finally {
      _running = false;
      busyId.value = null;
      stage.value = null;
      await _progressDone();
    }
  }

  /// The user confirmed (and possibly edited) the transcript: analyze it.
  Future<void> analyze(String id, String transcript) async {
    final text = transcript.trim();
    if (text.isEmpty) return;
    await _captures.update(id, transcript: text, status: CaptureStatus.transcribed, clearError: true);
    await _resetAttempts(id);
    unawaited(kick());
  }

  Future<void> retry(String id) async {
    final c = await _captures.get(id);
    if (c == null) return;
    final hasText = c.transcript?.isNotEmpty ?? false;
    await _captures.update(id, status: hasText ? CaptureStatus.transcribed : CaptureStatus.recorded, clearError: true);
    await _resetAttempts(id);
    unawaited(kick());
  }

  /// Re-queues captures waiting for a model (after a model installs).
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
      final needsTranscription =
          transcript == null || c.status == CaptureStatus.recorded || c.status == CaptureStatus.transcribing;
      if (needsTranscription) {
        stage.value = CaptureStatus.transcribing;
        await _progress(c.id, 'step_transcribing'.tr);
        await _captures.update(c.id, status: CaptureStatus.transcribing);
        final dir = await sl<FileStorage>().recordingsDir();
        final path = FileStorage.resolveInside(dir.path, c.audioPath);
        if (!await File(path).exists()) throw const FileSystemException('Recording missing');
        final lang = _settings.captureLanguage.value;
        final r = await transcriber.transcribe(path, language: lang, onProgress: (p) => progress.value = p);
        transcript = r.text;
        await sl<AppDatabase>().customStatement('UPDATE captures SET original_transcript = ? WHERE id = ?', [
          r.text,
          c.id,
        ]);
        if (transcript.trim().isEmpty) {
          await _captures.update(
            c.id,
            status: CaptureStatus.completed,
            transcript: '',
            resultJson: jsonEncode({'items': []}),
          );
          return;
        }
        if (!_settings.autoAnalyze.value) {
          // Stop here: the person reviews/edits before anything is created.
          await _captures.update(
            c.id,
            status: CaptureStatus.awaitingReview,
            transcript: transcript,
            language: r.language,
          );
          await _notify(c.id, 'notif_transcript_ready'.tr, transcript);
          return;
        }
        await _captures.update(c.id, status: CaptureStatus.transcribed, transcript: transcript, language: r.language);
      }

      stage.value = CaptureStatus.analyzing;
      await _progress(c.id, 'step_understanding'.tr);
      await _captures.update(c.id, status: CaptureStatus.analyzing);
      final items = await organizeText(transcript);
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
        case AiUnavailableReason.noTranslatorModel:
          // Translation is an optimization; organizeText falls back without it.
          await _captures.update(c.id, status: CaptureStatus.transcribed);
        case AiUnavailableReason.insufficientMemory:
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
        // Error *type* only — never transcript content — in the DB/logs.
        error: e.runtimeType.toString(),
      );
      if (exhausted) await _notify(c.id, 'capture_failed'.tr, '');
    }
  }

  /// Organizes [text]. Arabic text is translated to English for the
  /// organizer (which is stronger in English) and the results translated
  /// back, so items are saved in the person's language. The translation is
  /// internal; the original transcript is always kept on the capture.
  Future<List<OrganizedItem>> organizeText(String text) async {
    final today = LocalDate.today();
    final weekStart = _settings.weekStart.value;
    final arabic = Lang.detect(text) == 'ar';
    if (!arabic || !translator.available) {
      return organizer.organize(text, today, reminderSource: text, weekStart: weekStart);
    }
    List<String> english;
    try {
      english = await translator.translateAll([text], from: 'ar', to: 'en');
    } on AiUnavailable {
      return organizer.organize(text, today, reminderSource: text, weekStart: weekStart);
    }
    final items = await organizer.organize(english.first, today, reminderSource: text, weekStart: weekStart);
    // Translate user-visible text back in one batch, preserving order.
    final fields = <String>[];
    for (final i in items) {
      fields
        ..add(i.title)
        ..add(i.details)
        ..addAll(i.subtasks);
    }
    final back = await translator.translateAll(fields, from: 'en', to: 'ar');
    var k = 0;
    return [
      for (final i in items)
        i.copyWith(
          title: back[k++],
          details: back[k++],
          subtasks: [for (var s = 0; s < i.subtasks.length; s++) back[k++]],
        ),
    ];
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
    final folders = await org.folders();
    final created = <Map<String, String>>[];
    final defaultReminder = _settings.defaultReminder.value ?? 0;
    await db.transaction(() async {
      if (replacePrevious) {
        for (final t in await tasks.byCapture(captureId)) {
          await tasks.deleteForever(t.id);
        }
        for (final n in await notes.byCapture(captureId)) {
          await notes.deleteForever(n.id);
        }
      }
      for (final item in items) {
        final tagIds = <String>[for (final name in item.tags) (await org.ensureTag(name)).id];
        // Category maps to an existing folder with the same name, if any.
        final norm = TextNormalizer.normalize(item.category);
        final folderId = norm.isEmpty
            ? null
            : folders.where((f) => TextNormalizer.normalize(f.name) == norm).firstOrNull?.id;
        if (item.kind == OrganizedKind.task) {
          final details = [
            item.details,
            if (item.hasUnresolvedTiming) '⏱ ${item.whenPhrase}',
          ].where((s) => s.trim().isNotEmpty).join('\n');
          final t = await tasks.create(
            title: item.title,
            notes: details,
            priority: item.priority,
            dueDate: item.date,
            dueMinute: item.minute,
            reminderMinutesBefore: item.remind ? defaultReminder : null,
            folderId: folderId,
            tagIds: tagIds,
            sourceCaptureId: captureId,
          );
          if (item.urgent) await tasks.save(t.copyWith(urgency: Urgency.urgent));
          for (final s in item.subtasks) {
            await tasks.create(title: s, parentId: t.id, sourceCaptureId: captureId);
          }
          created.add({'type': 'task', 'id': t.id});
        } else {
          final n = await notes.create(
            title: item.title,
            plainText: item.details.isEmpty ? item.title : item.details,
            tagIds: tagIds,
            folderId: folderId,
            source: NoteSource.voice,
            sourceCaptureId: captureId,
          );
          created.add({'type': 'note', 'id': n.id});
        }
      }
    });
    if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
    return created;
  }

  Future<String> assist(AssistAction action, String text) => organizer.assist(action, text);

  /// Creates tasks found in a piece of text; returns how many.
  Future<int> tasksFromText(String sourceId, String text) async {
    final tasks = (await organizeText(text)).where((i) => i.kind == OrganizedKind.task).toList();
    if (tasks.isEmpty) return 0;
    return (await createEntries(sourceId, tasks, replacePrevious: false)).length;
  }

  /// "Save as note" without an organizer model.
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

  /// Deletes a capture. Generated items are kept, deleted, or deleted
  /// selectively. Item deletion goes to Trash (recoverable).
  Future<void> deleteCapture(String id, CaptureDeleteMode mode, {Set<String> deleteItemIds = const {}}) async {
    final c = await _captures.get(id);
    if (c == null) return;
    final notes = sl<NoteRepository>();
    final tasks = sl<TaskRepository>();
    await sl<AppDatabase>().transaction(() async {
      if (mode != CaptureDeleteMode.audioOnly) {
        for (final t in await tasks.byCapture(id)) {
          if (t.isSubtask) continue;
          if (mode == CaptureDeleteMode.everything || deleteItemIds.contains(t.id)) await tasks.trash(t.id);
        }
        for (final n in await notes.byCapture(id)) {
          if (mode == CaptureDeleteMode.everything || deleteItemIds.contains(n.id)) await notes.trash(n.id);
        }
      }
      await _captures.delete(id);
    });
    try {
      final dir = await sl<FileStorage>().recordingsDir();
      final f = File(FileStorage.resolveInside(dir.path, c.audioPath));
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // The row is gone; a stray file does no harm.
    }
  }

  Future<void> _progress(String id, String text) async {
    if (!Get.isRegistered<NotificationService>()) return;
    await Get.find<NotificationService>().showProcessing(id, text);
  }

  Future<void> _progressDone() async {
    if (!Get.isRegistered<NotificationService>()) return;
    await Get.find<NotificationService>().clearProcessing();
  }

  Future<void> _notify(String id, String title, String body) async {
    if (!Get.isRegistered<NotificationService>()) return;
    if (Get.currentRoute.startsWith('/capture') && Get.arguments == id) return;
    await Get.find<NotificationService>().showCaptureResult(id, title: title, body: body);
  }
}

class _NoTranslator implements Translator {
  @override
  bool get available => false;
  @override
  Future<List<String>> translateAll(List<String> texts, {required String from, required String to}) async => texts;
}
