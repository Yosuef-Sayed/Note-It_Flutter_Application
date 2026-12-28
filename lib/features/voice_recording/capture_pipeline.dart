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
import '../../domain/services/evidence.dart';
import '../../domain/services/note_tasks.dart';
import '../../domain/services/organizer_contract.dart';
import '../../domain/services/transcript_gate.dart';
import '../ai_assistant/ai_engines.dart';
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
  CapturePipeline({required this.transcriber, required this.organizer});
  final Transcriber transcriber;
  final Organizer organizer;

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

  /// The person confirmed (and possibly edited) the transcript: analyze it.
  /// Returns why that isn't possible, or null when it has started.
  Future<TranscriptProblem?> analyze(String id, String transcript) async {
    final check = TranscriptGate.check(transcript);
    if (!check.usable) return check.problem;
    await _captures.update(
      id,
      transcript: transcript.trim(),
      status: CaptureStatus.transcribed,
      clearError: true,
      clearQuality: true,
    );
    await _resetAttempts(id);
    unawaited(kick());
    return null;
  }

  /// [fromAudio] listens to the recording again, e.g. with another model or
  /// language.
  Future<void> retry(String id, {bool fromAudio = false}) async {
    final c = await _captures.get(id);
    if (c == null) return;
    final hasText = !fromAudio && (c.transcript?.isNotEmpty ?? false);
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
        final raw = await transcriber.transcribe(path, language: lang, onProgress: (p) => progress.value = p);
        await sl<AppDatabase>().customStatement('UPDATE captures SET original_transcript = ? WHERE id = ?', [
          raw.trim(),
          c.id,
        ]);
        final check = TranscriptGate.check(raw, audio: Duration(milliseconds: c.durationMs));
        transcript = check.usable ? check.text : raw.trim();
        // A recording nobody could make out is never organized: the person
        // is told, and can listen, try again or write it down. A doubtful one
        // is always shown first, even when analysis is automatic.
        final review = !check.usable || check.doubtful || !_settings.autoAnalyze.value;
        await _captures.update(
          c.id,
          status: review ? CaptureStatus.awaitingReview : CaptureStatus.transcribed,
          transcript: transcript,
          language: check.language.name,
          quality: check.problem?.name ?? (check.doubtful ? 'doubtful' : null),
          clearQuality: check.usable && !check.doubtful,
        );
        if (review) {
          check.usable
              ? await _notify(c.id, 'notif_transcript_ready'.tr, transcript)
              : await _notify(c.id, 'capture_unclear'.tr, 'capture_unclear_body'.tr);
          return;
        }
      }

      stage.value = CaptureStatus.analyzing;
      await _progress(c.id, 'step_understanding'.tr);
      await _captures.update(c.id, status: CaptureStatus.analyzing);
      final check = TranscriptGate.check(transcript);
      if (!check.usable) {
        await _captures.update(c.id, status: CaptureStatus.awaitingReview, quality: check.problem!.name);
        return;
      }
      final result = await organizer.organize(check, await _context(c.createdAt));
      final created = await createEntries(c.id, result.items);
      await _captures.update(
        c.id,
        status: CaptureStatus.completed,
        resultJson: jsonEncode({'items': created, 'leftover': result.leftover}),
        clearError: true,
      );
      await _notify(
        c.id,
        'notif_capture_done_title'.tr,
        created.isEmpty ? 'capture_nothing_found'.tr : 'notif_capture_done_body'.trWith({'count': created.length}),
      );
    } on AiUnavailable catch (e) {
      switch (e.reason) {
        case AiUnavailableReason.noSpeechModel:
          await _captures.update(c.id, status: CaptureStatus.needsModel, error: 'speech');
        case AiUnavailableReason.noOrganizerModel:
          await _captures.update(c.id, status: CaptureStatus.needsModel, error: 'organizer');
          await _notify(c.id, 'notif_capture_done_title'.tr, 'notif_capture_needs_model'.tr);
        case AiUnavailableReason.noScannerModel:
          break; // not part of this queue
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
        // Error *type* only - never transcript content - in the DB/logs.
        error: e.runtimeType.toString(),
      );
      if (exhausted) await _notify(c.id, 'capture_failed'.tr, '');
    }
  }

  Future<OrganizerContext> _context(DateTime recordedAt) async {
    final org = sl<OrganizationRepository>();
    return OrganizerContext(
      recordedAt: recordedAt.toLocal(),
      weekStart: _settings.weekStart.value,
      // Nothing can be filed in a locked folder without unlocking it.
      folders: (await org.folders()).where((f) => f.lock == LockLevel.open).toList(),
      tags: await org.watchTags().first,
    );
  }

  /// Saves what was found, all of it or nothing (so a crash can't leave half
  /// a result, or two of everything after a retry). Returns one record per
  /// entry for the result screen.
  Future<List<Map<String, Object?>>> createEntries(
    String captureId,
    List<OrganizedItem> items, {
    bool replacePrevious = true,
    NoteSource source = NoteSource.voice,
  }) async {
    final db = sl<AppDatabase>();
    final notes = sl<NoteRepository>();
    final tasks = sl<TaskRepository>();
    final org = sl<OrganizationRepository>();
    final created = <Map<String, Object?>>[];
    await db.transaction(() async {
      if (replacePrevious) {
        for (final t in await tasks.byCapture(captureId)) {
          await tasks.deleteForever(t.id);
        }
        for (final n in await notes.byCapture(captureId)) {
          await notes.deleteForever(n.id);
        }
      }
      final open = (await tasks.allActive()).where((t) => !t.isDone && !t.isSubtask).toList();
      for (final item in items) {
        var folderId = item.folderId;
        if (item.newFolder case final name?) folderId = (await org.createFolder(name, 0)).id;
        final record = <String, Object?>{
          'quote': item.quote,
          if (item.whenPhrase.isNotEmpty) 'when': item.whenPhrase,
          if (item.clarify.isNotEmpty) 'ask': [for (final c in item.clarify) c.toJson()],
        };
        if (item.kind.isNote) {
          final n = await notes.create(
            title: item.title,
            plainText: item.details.isEmpty ? item.quote : item.details,
            tagIds: item.tagIds,
            folderId: folderId,
            source: source,
            sourceCaptureId: captureId,
          );
          final related = await _relatedNote(n.id, item.quote);
          created.add({
            ...record,
            'type': 'note',
            'id': n.id,
            if (item.kind == OrganizedKind.idea) 'kind': 'idea',
            if (related != null) 'related': {'id': related.id, 'title': related.title},
          });
          continue;
        }
        final same = _sameTask(open, item);
        if (same != null) {
          created.add({...record, 'type': 'task', 'id': same.id, 'existing': true}..remove('ask'));
          continue;
        }
        final t = await tasks.create(
          title: item.title,
          notes: item.details,
          kind: item.kind == OrganizedKind.event ? TaskKind.event : TaskKind.task,
          priority: item.priority,
          urgency: item.urgent ? Urgency.urgent : Urgency.auto,
          dueDate: item.date,
          dueMinute: item.minute,
          isDeadline: item.isDeadline,
          whenPhrase: item.whenPhrase.isEmpty ? null : item.whenPhrase,
          remindAt: _remindAt(item),
          reminderMinutesBefore: item.remind ? item.remindLead ?? _settings.defaultReminder.value ?? 0 : null,
          recurrence: item.repeat,
          folderId: folderId,
          tagIds: item.tagIds,
          sourceCaptureId: captureId,
        );
        for (final s in item.steps) {
          await tasks.create(title: s, parentId: t.id, sourceCaptureId: captureId);
        }
        created.add({
          ...record,
          'type': 'task',
          'id': t.id,
          if (item.kind == OrganizedKind.shopping) 'kind': 'shopping',
          if (item.kind == OrganizedKind.event) 'kind': 'event',
        });
      }
    });
    _remindersChanged();
    return created;
  }

  void _remindersChanged() {
    if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
  }

  /// A reminder that was asked for at a moment of its own.
  static DateTime? _remindAt(OrganizedItem item) {
    final day = item.remindDate ?? (item.remindMinute == null ? null : item.date);
    // Without a time, the hour every reminder without a time uses.
    return !item.remind || day == null ? null : day.atMinute(item.remindMinute ?? 9 * 60);
  }

  /// The same thing said twice should not be on the list twice.
  static TaskItem? _sameTask(List<TaskItem> open, OrganizedItem item) {
    final title = TextNormalizer.normalize(item.title);
    return open
        .where(
          (t) =>
              TextNormalizer.normalize(t.title) == title &&
              t.dueDate == item.date &&
              t.dueMinute == item.minute &&
              t.isRecurring == (item.repeat != null),
        )
        .firstOrNull;
  }

  /// An existing note this thought may belong to: every word of its title was
  /// said. It is only ever offered; nothing is added without a tap.
  Future<Note?> _relatedNote(String newId, String quote) async {
    final said = Evidence(quote);
    final words = {for (final t in said.tokens) t.stem};
    for (final n in await sl<NoteRepository>().watchNotes(const NoteQuery()).first) {
      if (n.id == newId || n.isLocked || n.isCode) continue;
      final title = Evidence(n.title);
      if (title.contentWords(0, n.title.length) == 0) continue;
      if (title.tokens.every((t) => words.contains(t.stem))) return n;
    }
    return null;
  }

  // ------------------------------------------------- after the result

  List<Map<String, Object?>> _records(VoiceCapture c) {
    final j = jsonDecode(c.resultJson ?? '{}');
    final items = j is Map ? j['items'] : null;
    return [
      if (items is List)
        for (final i in items.whereType<Map>()) i.cast<String, Object?>(),
    ];
  }

  Future<void> _saveRecords(VoiceCapture c, List<Map<String, Object?>> items) async {
    final j = (jsonDecode(c.resultJson ?? '{}') as Map).cast<String, Object?>();
    await _captures.update(c.id, resultJson: jsonEncode({...j, 'items': items}));
  }

  /// The person answered a question about a date or time. [option] null means
  /// "leave it open".
  Future<void> answer(String captureId, String itemId, Clarification asked, (LocalDate?, int?)? option) async {
    final c = await _captures.get(captureId);
    if (c == null) return;
    final tasks = sl<TaskRepository>();
    await sl<AppDatabase>().transaction(() async {
      final t = await tasks.getTask(itemId);
      if (t != null && option != null) {
        final (date, minute) = option;
        await tasks.save(t.copyWith(dueDate: date ?? t.dueDate, dueMinute: minute ?? t.dueMinute));
      }
      final items = _records(c);
      for (final i in items) {
        if (i['id'] != itemId) continue;
        final left = [
          for (final a in (i['ask'] as List? ?? const []))
            if (Clarification.fromJson(a) case final q? when q.kind != asked.kind || q.phrase != asked.phrase) a,
        ];
        left.isEmpty ? i.remove('ask') : i['ask'] = left;
      }
      await _saveRecords(c, items);
    });
    _remindersChanged();
  }

  /// Keeps a part of the transcript that no entry covered.
  Future<void> keepLeftover(String captureId, String text) async {
    final c = await _captures.get(captureId);
    if (c == null) return;
    final created = await createEntries(captureId, [OrganizerValidator.wholeNote(text)], replacePrevious: false);
    final j = (jsonDecode(c.resultJson ?? '{}') as Map).cast<String, Object?>();
    await _captures.update(
      captureId,
      resultJson: jsonEncode({
        'items': [..._records(c), ...created],
        'leftover': [...?(j['leftover'] as List?)?.whereType<String>().where((s) => s != text)],
      }),
    );
  }

  /// Moves a thought into the note it belongs to.
  Future<void> addToNote(String captureId, String newNoteId, String targetId) async {
    final c = await _captures.get(captureId);
    final notes = sl<NoteRepository>();
    final from = await notes.getNote(newNoteId);
    final to = await notes.getNote(targetId);
    if (c == null || from == null || to == null || to.isLocked) return;
    await sl<AppDatabase>().transaction(() async {
      await notes.snapshot(to.id);
      final text = from.plainText.trim();
      await notes.save(
        to.copyWith(
          body: appendToDelta(to.body, to.plainText, text),
          plainText: '${to.plainText.trimRight()}\n\n$text'.trim(),
        ),
      );
      await notes.trash(newNoteId);
      await _saveRecords(c, [
        for (final i in _records(c))
          if (i['id'] == newNoteId) ({...i, 'id': targetId, 'existing': true}..remove('related')) else i,
      ]);
    });
  }

  /// Adds a paragraph at the end of a rich text document without touching
  /// what is there.
  static String appendToDelta(String body, String plain, String text) {
    var ops = <Object?>[];
    try {
      if (jsonDecode(body) case final List<Object?> j) ops = [...j];
    } on FormatException {
      // Not rich text yet.
    }
    if (ops.isEmpty && plain.isNotEmpty) ops.add({'insert': '$plain\n'});
    ops.add({'insert': '\n$text\n'});
    return jsonEncode(ops);
  }

  Future<String> assist(AssistAction action, String text, {void Function(String)? onText}) =>
      organizer.assist(action, text, onText: onText);

  /// What a piece of text contains, for the person to choose from. Nothing is
  /// saved.
  Future<OrganizerResult> propose(String text) async {
    final check = TranscriptGate.check(text);
    if (!check.usable) return OrganizerResult(check: check);
    return organizer.organize(check, await _context(DateTime.now()));
  }

  /// What a note asks for, for the person to choose from. Open boxes are taken
  /// as they are written; only other text goes to the model. Nothing is saved.
  Future<List<OrganizedItem>> proposeFromNote(List<Object?> ops) async {
    final note = NoteTasks.read(ops);
    final context = await _context(DateTime.now());
    final boxes = [for (final line in note.open) NoteTasks.fromLine(line, context)];
    final check = TranscriptGate.check(note.prose);
    if (!check.usable) return boxes;
    try {
      final found = (await organizer.organize(check, context)).items.where((i) => !i.kind.isNote).toList();
      return [...boxes, ...NoteTasks.withoutRepeats(boxes, found)];
    } on AiUnavailable {
      // The checklist needs no model.
      if (boxes.isEmpty) rethrow;
      return boxes;
    }
  }

  /// "Save as note" without an organizer model.
  Future<void> saveTranscriptAsNote(String captureId) async {
    final c = await _captures.get(captureId);
    final t = c?.transcript;
    if (c == null || t == null || t.isEmpty) return;
    final created = await createEntries(captureId, [OrganizerValidator.wholeNote(t)]);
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
