import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/organizer_contract.dart';
import '../../domain/services/transcript_gate.dart';
import '../../routes/app_routes.dart';
import '../attachments/attachment_preview.dart';
import '../dashboard/today_view.dart' show CaptureRow;
import '../tasks/widgets/task_pickers.dart';
import 'capture_pipeline.dart';

/// One entry a recording produced, as stored with the recording.
class CaptureEntry {
  const CaptureEntry(this.json);
  final Map<String, Object?> json;

  String get id => json['id']! as String;
  bool get isNote => json['type'] == 'note';

  /// The person's own words this entry comes from.
  String get quote => json['quote'] as String? ?? '';

  /// It was on the list before; nothing new was created.
  bool get existing => json['existing'] == true;
  String? get kind => json['kind'] as String?;

  /// Questions about a date or time that could be read more than one way.
  List<Clarification> get ask => [
    if (json['ask'] case final List<Object?> l)
      for (final q in l)
        if (Clarification.fromJson(q) case final c?) c,
  ];

  ({String id, String title})? get related => switch (json['related']) {
    {'id': final String id, 'title': final String title} => (id: id, title: title),
    _ => null,
  };
}

List<CaptureEntry> captureItems(VoiceCapture c) => [
  for (final i in _resultList(c, 'items').whereType<Map<String, Object?>>())
    if (i['type'] is String && i['id'] is String) CaptureEntry(i),
];

/// What was said but fits none of the entries.
List<String> captureLeftover(VoiceCapture c) => _resultList(c, 'leftover').whereType<String>().toList();

List<Object?> _resultList(VoiceCapture c, String key) {
  try {
    final j = jsonDecode(c.resultJson ?? '{}');
    return j is Map && j[key] is List ? j[key] as List<Object?> : const [];
  } on FormatException {
    return const [];
  }
}

class CaptureResultView extends StatefulWidget {
  const CaptureResultView({super.key});
  @override
  State<CaptureResultView> createState() => _CaptureResultViewState();
}

class _CaptureResultViewState extends State<CaptureResultView> {
  final id = Get.arguments as String;
  final _player = AudioPlayer();
  bool _audioReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(Get.find<CapturePipeline>().kick());
    _loadAudio();
  }

  Future<void> _loadAudio() async {
    final c = await sl<CaptureRepository>().get(id);
    if (c == null) return;
    try {
      final dir = await sl<FileStorage>().recordingsDir();
      await _player.setFilePath(FileStorage.resolveInside(dir.path, c.audioPath));
      if (mounted) setState(() => _audioReady = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return StreamBuilder<VoiceCapture?>(
      stream: sl<CaptureRepository>().watchCapture(id),
      builder: (context, snap) {
        final c = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text((c?.status == CaptureStatus.completed ? 'capture_yours' : 'processing').tr),
            actions: [
              if (c != null)
                IconButton(
                  tooltip: 'delete'.tr,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => CaptureDeleteSheet.show(c),
                ),
            ],
          ),
          body: c == null
              ? Center(
                  child: snap.connectionState == ConnectionState.waiting
                      ? const CircularProgressIndicator()
                      : Text('deleted'.tr),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
                  children: [
                    if (c.status != CaptureStatus.completed) ...[_Steps(capture: c), const SizedBox(height: Gap.md)],
                    if (c.status.isWorking ||
                        c.status == CaptureStatus.recorded ||
                        c.status == CaptureStatus.transcribed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gap.md),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 18, color: t.inkSoft),
                            const SizedBox(width: Gap.sm),
                            Expanded(child: Text('processing_leave_hint'.tr, style: context.text.bodySmall)),
                          ],
                        ),
                      ),
                    const SizedBox(height: Gap.sm),
                    if (c.status == CaptureStatus.awaitingReview)
                      TranscriptProblem.values.any((p) => p.name == c.quality)
                          ? _Unclear(key: ValueKey('unclear-${c.updatedAt}'), capture: c)
                          : _ReviewTranscript(key: ValueKey('review-${c.originalTranscript}'), capture: c),
                    if (c.status == CaptureStatus.needsModel) _NeedsModel(capture: c),
                    if (c.status == CaptureStatus.failed)
                      MarginCard(
                        railColor: t.danger,
                        child: Row(
                          children: [
                            Expanded(child: Text('capture_failed'.tr, style: context.text.titleMedium)),
                            FilledButton(
                              onPressed: () => Get.find<CapturePipeline>().retry(c.id),
                              child: Text('retry'.tr),
                            ),
                          ],
                        ),
                      ),
                    if (c.status == CaptureStatus.completed) _Results(capture: c),
                    if (c.status != CaptureStatus.awaitingReview && (c.transcript?.isNotEmpty ?? false)) ...[
                      const SizedBox(height: Gap.xl),
                      SectionHeader(
                        'transcript'.tr,
                        trailing: IconButton(
                          tooltip: 'copy'.tr,
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: c.transcript!));
                            Toast.success('copied'.tr, icon: Icons.copy_rounded);
                          },
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(Gap.lg),
                        decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.lg)),
                        child: AutoDirText(c.transcript!, style: context.text.bodyMedium?.copyWith(height: 1.6)),
                      ),
                    ],
                    if (_audioReady) ...[
                      const SizedBox(height: Gap.lg),
                      SectionHeader('play_recording'.tr),
                      AudioControls(player: _player),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.capture});
  final VoiceCapture capture;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = capture.status;
    final hasText = capture.transcript?.isNotEmpty ?? false;
    final reached = switch (s) {
      CaptureStatus.recording || CaptureStatus.recorded => 0,
      CaptureStatus.transcribing => 1,
      CaptureStatus.awaitingReview => 2,
      CaptureStatus.transcribed || CaptureStatus.analyzing => 3,
      CaptureStatus.completed => 5,
      CaptureStatus.needsModel || CaptureStatus.failed => hasText ? 3 : 1,
    };
    final steps = ['step_saved', 'step_transcribing', 'step_review', 'step_understanding', 'step_done'];
    final pipeline = Get.find<CapturePipeline>();
    final active = !s.isTerminal || s == CaptureStatus.awaitingReview;
    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(Radii.xl),
        border: Border.all(color: t.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: Motion.medium,
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < reached ? t.accent : (i == reached && active ? t.accentSoft : t.sunken),
                    ),
                    child: i < reached
                        ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                        : (i == reached && active
                              ? (i == 2
                                    ? Icon(Icons.edit_note_rounded, size: 18, color: t.accent)
                                    : Padding(
                                        padding: const EdgeInsets.all(7),
                                        child: CircularProgressIndicator(strokeWidth: 2, color: t.accent),
                                      ))
                              : null),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Text(
                      steps[i].tr,
                      style: context.text.bodyLarge?.copyWith(
                        color: i <= reached ? t.ink : t.inkFaint,
                        fontWeight: i == reached ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                  if (i == 1 && s == CaptureStatus.transcribing)
                    Obx(() => Text('${pipeline.progress.value}%', style: context.text.labelMedium)),
                  if (i == 0)
                    Text(Fmt.duration(Duration(milliseconds: capture.durationMs)), style: context.text.labelMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Lets the person correct the transcript before anything is created.
class _ReviewTranscript extends StatefulWidget {
  const _ReviewTranscript({super.key, required this.capture, this.fromScratch = false});
  final VoiceCapture capture;

  /// Start with an empty field: what was heard is of no use.
  final bool fromScratch;
  @override
  State<_ReviewTranscript> createState() => _ReviewTranscriptState();
}

class _ReviewTranscriptState extends State<_ReviewTranscript> {
  late final _ctrl = TextEditingController(text: widget.fromScratch ? '' : widget.capture.transcript ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final original = widget.capture.originalTranscript;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HighlightTitle('review_transcript'.tr, style: context.text.headlineSmall),
        const SizedBox(height: Gap.xs),
        Text('review_transcript_hint'.tr, style: context.text.bodySmall),
        if (widget.capture.quality == 'doubtful') ...[
          const SizedBox(height: Gap.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.hearing_rounded, size: 18, color: t.warning),
              const SizedBox(width: Gap.sm),
              Expanded(child: Text('capture_doubtful'.tr, style: context.text.bodyMedium)),
            ],
          ),
        ],
        const SizedBox(height: Gap.md),
        ValueListenableBuilder(
          valueListenable: _ctrl,
          builder: (context, v, _) => TextField(
            controller: _ctrl,
            autofocus: widget.fromScratch,
            minLines: 4,
            maxLines: 14,
            textDirection: detectDirection(v.text),
            style: context.text.bodyLarge?.copyWith(height: 1.6),
          ),
        ),
        if (!widget.fromScratch && original != null && original != _ctrl.text)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _ctrl.text = original),
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text('restore_original'.tr),
            ),
          ),
        const SizedBox(height: Gap.md),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () async {
                        if (_ctrl.text.trim().isEmpty) return Toast.show('capture_too_little'.tr);
                        final p = Get.find<CapturePipeline>();
                        await sl<CaptureRepository>().update(widget.capture.id, transcript: _ctrl.text.trim());
                        await p.saveTranscriptAsNote(widget.capture.id);
                      },
                child: Text('capture_save_as_note'.tr, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: t.accent),
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        final problem = await Get.find<CapturePipeline>().analyze(widget.capture.id, _ctrl.text);
                        if (problem == null || !mounted) return;
                        setState(() => _busy = false);
                        Toast.show('capture_too_little'.tr);
                      },
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text('analyze'.tr),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The recording couldn't be understood. Nothing has been created from it;
/// the person can listen, try again or write it down.
class _Unclear extends StatefulWidget {
  const _Unclear({super.key, required this.capture});
  final VoiceCapture capture;
  @override
  State<_Unclear> createState() => _UnclearState();
}

class _UnclearState extends State<_Unclear> {
  bool _typing = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = widget.capture;
    if (_typing) return _ReviewTranscript(capture: c, fromScratch: true);
    final heard = c.originalTranscript?.trim() ?? '';
    return MarginCard(
      railColor: t.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('capture_unclear'.tr, style: context.text.titleMedium),
          const SizedBox(height: Gap.xs),
          Text('capture_problem_${c.quality}'.tr, style: context.text.bodyMedium),
          const SizedBox(height: Gap.xs),
          Text('capture_unclear_body'.tr, style: context.text.bodySmall),
          if (heard.isNotEmpty) ...[
            const SizedBox(height: Gap.md),
            Text('capture_heard'.tr, style: context.text.labelSmall),
            const SizedBox(height: 2),
            AutoDirText(heard, maxLines: 3, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
          ],
          const SizedBox(height: Gap.md),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              FilledButton.icon(
                onPressed: () => Get.find<CapturePipeline>().retry(c.id, fromAudio: true),
                icon: const Icon(Icons.refresh_rounded),
                label: Text('capture_listen_again'.tr),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _typing = true),
                icon: const Icon(Icons.keyboard_outlined),
                label: Text('capture_type_it'.tr),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NeedsModel extends StatelessWidget {
  const _NeedsModel({required this.capture});
  final VoiceCapture capture;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final speech = capture.error == 'speech';
    return MarginCard(
      railColor: t.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(speech ? 'capture_need_whisper'.tr : 'capture_need_llm'.tr, style: context.text.titleMedium),
          const SizedBox(height: Gap.xs),
          Text(speech ? 'capture_need_whisper_body'.tr : 'capture_need_llm_body'.tr, style: context.text.bodySmall),
          const SizedBox(height: Gap.md),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              FilledButton.icon(
                onPressed: () => Get.toNamed(Routes.models),
                icon: const Icon(Icons.download_rounded),
                label: Text('go_to_models'.tr),
              ),
              if (!speech)
                OutlinedButton(
                  onPressed: () => Get.find<CapturePipeline>().saveTranscriptAsNote(capture.id),
                  child: Text('capture_save_as_note'.tr),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Live list of generated items: removing one updates immediately (streams,
/// not one-shot futures).
class _Results extends StatelessWidget {
  const _Results({required this.capture});
  final VoiceCapture capture;

  @override
  Widget build(BuildContext context) {
    final entries = captureItems(capture);
    final leftover = captureLeftover(capture);
    return StreamBuilder<List<TaskItem>>(
      stream: sl<TaskRepository>().watchByIds([
        for (final e in entries)
          if (!e.isNote) e.id,
      ]),
      builder: (context, ts) => StreamBuilder<List<Note>>(
        stream: sl<NoteRepository>().watchByIds([
          for (final e in entries)
            if (e.isNote) e.id,
        ]),
        builder: (context, ns) {
          final tasks = {for (final t in ts.data ?? const <TaskItem>[]) t.id: t};
          final notes = {for (final n in ns.data ?? const <Note>[]) n.id: n};
          final live = entries.where((e) => tasks.containsKey(e.id) || notes.containsKey(e.id)).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entries.isEmpty) ...[
                HighlightTitle('capture_nothing_found'.tr, style: context.text.headlineSmall),
                const SizedBox(height: Gap.xs),
                Text('capture_nothing_found_body'.tr, style: context.text.bodyMedium),
              ] else ...[
                HighlightTitle('capture_result_title'.tr, style: context.text.headlineSmall),
                const SizedBox(height: Gap.xs),
                Text('capture_result_items'.trWith({'count': live.length}), style: context.text.bodySmall),
                const SizedBox(height: Gap.lg),
              ],
              AnimatedSize(
                duration: Motion.medium,
                curve: Motion.stroke,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    // In the order they were said.
                    for (final e in live)
                      _ResultCard(
                        key: ValueKey(e.id),
                        captureId: capture.id,
                        entry: e,
                        task: tasks[e.id],
                        note: notes[e.id],
                      ),
                  ],
                ),
              ),
              if (leftover.isNotEmpty) ...[
                const SizedBox(height: Gap.lg),
                Text('capture_leftover'.tr, style: context.text.titleMedium),
                Text('capture_leftover_desc'.tr, style: context.text.bodySmall),
                const SizedBox(height: Gap.sm),
                for (final text in leftover)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Row(
                      children: [
                        Expanded(child: AutoDirText('“$text”', style: context.text.bodyMedium)),
                        TextButton(
                          onPressed: () => Get.find<CapturePipeline>().keepLeftover(capture.id, text),
                          child: Text('capture_keep'.tr),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({super.key, required this.captureId, required this.entry, this.task, this.note});
  final String captureId;
  final CaptureEntry entry;
  final TaskItem? task;
  final Note? note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final task = this.task;
    final note = this.note;
    final title = task?.title ?? note?.title ?? '';
    final (icon, label) = switch (entry.kind) {
      'event' => (Icons.event_rounded, 'item_event'),
      'shopping' => (Icons.shopping_basket_outlined, 'item_shopping'),
      'idea' => (Icons.lightbulb_outline_rounded, 'item_idea'),
      _ when task != null => (Icons.check_circle_outline_rounded, 'item_task'),
      _ => (Icons.sticky_note_2_outlined, 'item_note'),
    };
    final meta = [
      label.tr,
      if (task != null && (task.dueDate != null || task.isRecurring)) Fmt.due(task),
      if (task != null && task.priority != TaskPriority.none) 'priority_${task.priority.name}'.tr,
    ];
    final color = task != null ? t.accent : t.warning;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: MarginCard(
        railColor: color,
        padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.xs, Gap.md),
        onTap: () => Get.toNamed(task != null ? Routes.task : Routes.note, arguments: entry.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(meta.join(' · '), style: context.text.labelSmall)),
                          if (task?.hasReminder ?? false) ...[
                            const SizedBox(width: Gap.xs),
                            Icon(Icons.notifications_active_outlined, size: 14, color: t.inkSoft),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      AutoDirText(title, maxLines: 2, style: context.text.titleMedium),
                      // Where this comes from, so it can be checked at a glance.
                      if (entry.quote.isNotEmpty && entry.quote.trim() != title.trim()) ...[
                        const SizedBox(height: 2),
                        AutoDirText(
                          'capture_said'.trWith({
                            'quote': entry.quote.replaceFirst(
                              RegExp(r'^(?:and|then|so|but) ', caseSensitive: false),
                              '',
                            ),
                          }),
                          maxLines: 3,
                          style: context.text.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                if (entry.existing)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                    child: MetaPill(label: 'capture_already'.tr, color: t.success),
                  )
                else
                  IconButton(
                    tooltip: 'undo_item'.tr,
                    icon: Icon(Icons.close_rounded, color: t.inkFaint),
                    onPressed: () async {
                      final tasks = sl<TaskRepository>();
                      final notes = sl<NoteRepository>();
                      task != null ? await tasks.trash(entry.id) : await notes.trash(entry.id);
                      Toast.show(
                        'moved_to_trash'.tr,
                        actionLabel: 'undo'.tr,
                        onAction: () => task != null ? tasks.restore(entry.id) : notes.restore(entry.id),
                      );
                    },
                  ),
              ],
            ),
            for (final q in entry.ask)
              ClarifyQuestion(
                question: q,
                onAnswer: (o) => Get.find<CapturePipeline>().answer(captureId, entry.id, q, o),
              ),
            if (entry.related case final r?)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  icon: const Icon(Icons.playlist_add_rounded, size: 18),
                  label: Text(
                    'capture_add_to'.trWith({'title': r.title}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () async {
                    await Get.find<CapturePipeline>().addToNote(captureId, entry.id, r.id);
                    Toast.success('capture_added_to'.tr);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A date or time that can be read in more than one way. The app asks rather
/// than guess; until there is an answer, that part stays empty.
class ClarifyQuestion extends StatelessWidget {
  const ClarifyQuestion({super.key, required this.question, required this.onAnswer});
  final Clarification question;

  /// Null means "leave it open".
  final void Function((LocalDate?, int?)? option) onAnswer;

  static String _label((LocalDate?, int?) o) => switch (o) {
    (final d?, final m?) => '${Fmt.relativeDate(d)} ${Fmt.minuteOfDay(m)}',
    (final d?, null) => Fmt.relativeDate(d),
    (null, final m?) => Fmt.minuteOfDay(m),
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final answer = onAnswer;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: Gap.md, end: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ask_${question.kind.name}'.trWith({'phrase': question.phrase}),
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: Gap.xs),
          Wrap(
            spacing: Gap.xs,
            children: [
              for (final o in question.options) ActionChip(label: Text(_label(o)), onPressed: () => answer(o)),
              if (question.kind != Clarify.halfDay)
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('ask_pick'.tr),
                  onPressed: () async {
                    final d = await TaskPickers.date(context);
                    if (d != null) answer((d, null));
                  },
                ),
              ActionChip(label: Text('ask_leave'.tr), onPressed: () => answer(null)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Deleting a capture that produced items asks what to do with them.
abstract final class CaptureDeleteSheet {
  static Future<void> show(VoiceCapture c) async {
    final notes = (await sl<NoteRepository>().byCapture(c.id)).where((n) => !n.isTrashed).toList();
    final tasks = (await sl<TaskRepository>().byCapture(c.id)).where((t) => !t.isSubtask && !t.isTrashed).toList();
    final pipeline = Get.find<CapturePipeline>();
    if (notes.isEmpty && tasks.isEmpty) {
      if (await Dialogs.confirm(title: 'delete'.tr, message: 'delete_recording_confirm'.tr, destructive: true)) {
        await pipeline.deleteCapture(c.id, CaptureDeleteMode.audioOnly);
        if (Get.currentRoute == Routes.captureResult) Get.back();
      }
      return;
    }
    final selected = <String>{}.obs;
    final mode = CaptureDeleteMode.audioOnly.obs;
    final ok = await Dialogs.sheet<bool>(
      Builder(
        builder: (context) {
          final t = context.tokens;
          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            child: Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('delete_recording'.tr, style: context.text.titleLarge),
                  const SizedBox(height: Gap.xs),
                  Text(
                    'delete_recording_items'.trWith({'count': notes.length + tasks.length}),
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: Gap.md),
                  RadioGroup<CaptureDeleteMode>(
                    groupValue: mode.value,
                    onChanged: (v) => mode.value = v!,
                    child: Column(
                      children: [
                        RadioListTile(
                          value: CaptureDeleteMode.audioOnly,
                          contentPadding: EdgeInsets.zero,
                          title: Text('delete_audio_only'.tr),
                          subtitle: Text('delete_audio_only_desc'.tr),
                        ),
                        RadioListTile(
                          value: CaptureDeleteMode.everything,
                          contentPadding: EdgeInsets.zero,
                          title: Text('delete_everything'.tr),
                          subtitle: Text('delete_everything_desc'.tr),
                        ),
                        RadioListTile(
                          value: CaptureDeleteMode.selected,
                          contentPadding: EdgeInsets.zero,
                          title: Text('delete_choose'.tr),
                        ),
                      ],
                    ),
                  ),
                  if (mode.value == CaptureDeleteMode.selected)
                    Container(
                      decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.md)),
                      child: Column(
                        children: [
                          for (final (id, title, icon) in [
                            for (final x in tasks) (x.id, x.title, Icons.check_circle_outline_rounded),
                            for (final x in notes) (x.id, x.title, Icons.sticky_note_2_outlined),
                          ])
                            CheckboxListTile(
                              value: selected.contains(id),
                              onChanged: (v) => v == true ? selected.add(id) : selected.remove(id),
                              secondary: Icon(icon),
                              title: AutoDirText(title, maxLines: 2),
                              subtitle: Text(selected.contains(id) ? 'will_delete'.tr : 'will_keep'.tr),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: t.danger, foregroundColor: Colors.white),
                    onPressed: () => Get.back(result: true),
                    child: Text('delete'.tr),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok != true) return;
    await pipeline.deleteCapture(c.id, mode.value, deleteItemIds: selected.toSet());
    Toast.show('deleted'.tr, kind: ToastKind.success);
    if (Get.currentRoute == Routes.captureResult) Get.back();
  }
}

/// History of all voice captures.
class CapturesView extends StatelessWidget {
  const CapturesView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('captures'.tr)),
    body: StreamBuilder<List<VoiceCapture>>(
      stream: sl<CaptureRepository>().watchRecent(limit: 200),
      builder: (context, snap) {
        final list = snap.data;
        if (list == null) return const SizedBox.shrink();
        if (list.isEmpty) {
          return EmptyState(
            illustration: Illustration.voice,
            title: 'captures_empty_title'.tr,
            body: 'captures_empty_body'.tr,
            action: FilledButton.icon(
              onPressed: () => Get.toNamed(Routes.capture),
              icon: const Icon(Icons.mic_rounded),
              label: Text('record_now'.tr),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(Gap.xl),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: Gap.sm),
          itemBuilder: (_, i) => Dismissible(
            key: ValueKey(list[i].id),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) async {
              await CaptureDeleteSheet.show(list[i]);
              return false; // the stream removes the row if it was deleted
            },
            background: Container(
              alignment: AlignmentDirectional.centerEnd,
              padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
              child: Icon(Icons.delete_outline_rounded, color: context.tokens.danger),
            ),
            child: CaptureRow(capture: list[i]),
          ),
        );
      },
    ),
  );
}
