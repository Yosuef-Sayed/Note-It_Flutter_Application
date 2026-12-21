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
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../attachments/attachment_preview.dart';
import '../dashboard/today_view.dart' show CaptureRow;
import 'capture_pipeline.dart';

/// IDs of items a capture produced (from its result JSON).
List<(String, String)> captureItems(VoiceCapture c) {
  try {
    final j = jsonDecode(c.resultJson ?? '{}');
    final items = j is Map ? j['items'] : null;
    if (items is! List) return const [];
    return [
      for (final i in items.whereType<Map>())
        if (i['type'] is String && i['id'] is String) (i['type'] as String, i['id'] as String),
    ];
  } catch (_) {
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
            title: Text('processing'.tr),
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
                    _Steps(capture: c),
                    if (c.status.isWorking ||
                        c.status == CaptureStatus.recorded ||
                        c.status == CaptureStatus.transcribed)
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.md),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 18, color: t.inkSoft),
                            const SizedBox(width: Gap.sm),
                            Expanded(child: Text('processing_leave_hint'.tr, style: context.text.bodySmall)),
                          ],
                        ),
                      ),
                    const SizedBox(height: Gap.xl),
                    if (c.status == CaptureStatus.awaitingReview) _ReviewTranscript(capture: c),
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
  const _ReviewTranscript({required this.capture});
  final VoiceCapture capture;
  @override
  State<_ReviewTranscript> createState() => _ReviewTranscriptState();
}

class _ReviewTranscriptState extends State<_ReviewTranscript> {
  late final _ctrl = TextEditingController(text: widget.capture.transcript ?? '');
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
        const SizedBox(height: Gap.md),
        ValueListenableBuilder(
          valueListenable: _ctrl,
          builder: (context, v, _) => TextField(
            controller: _ctrl,
            minLines: 4,
            maxLines: 14,
            textDirection: detectDirection(v.text),
            style: context.text.bodyLarge?.copyWith(height: 1.6),
          ),
        ),
        if (original != null && original != _ctrl.text)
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
                onPressed: _busy || _ctrl.text.trim().isEmpty
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        await Get.find<CapturePipeline>().analyze(widget.capture.id, _ctrl.text);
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
    final items = captureItems(capture);
    final noteIds = [
      for (final i in items)
        if (i.$1 == 'note') i.$2,
    ];
    final taskIds = [
      for (final i in items)
        if (i.$1 == 'task') i.$2,
    ];
    return StreamBuilder<List<TaskItem>>(
      stream: sl<TaskRepository>().watchByIds(taskIds),
      builder: (context, ts) => StreamBuilder<List<Note>>(
        stream: sl<NoteRepository>().watchByIds(noteIds),
        builder: (context, ns) {
          final tasks = ts.data ?? const <TaskItem>[];
          final notes = ns.data ?? const <Note>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HighlightTitle('capture_result_title'.tr, style: context.text.headlineSmall),
              const SizedBox(height: Gap.xs),
              Text(
                'capture_result_items'.trWith({'count': notes.length + tasks.length}),
                style: context.text.bodySmall,
              ),
              const SizedBox(height: Gap.lg),
              AnimatedSize(
                duration: Motion.medium,
                curve: Motion.stroke,
                child: Column(
                  children: [
                    for (final task in tasks) _ResultCard.task(task, key: ValueKey(task.id)),
                    for (final note in notes) _ResultCard.note(note, key: ValueKey(note.id)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard.task(TaskItem this.task, {super.key}) : note = null;
  const _ResultCard.note(Note this.note, {super.key}) : task = null;
  final TaskItem? task;
  final Note? note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isTask = task != null;
    final title = isTask ? task!.title : note!.title;
    final meta = <String>[
      if (isTask && task!.dueDate != null) Fmt.due(task!),
      if (isTask && task!.priority != TaskPriority.none) 'priority_${task!.priority.name}'.tr,
      if (isTask && task!.hasReminder) '🔔',
    ];
    final sub = isTask ? task!.notes : note!.plainText;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: MarginCard(
        railColor: isTask ? t.accent : t.warning,
        padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.xs, Gap.md),
        onTap: () => Get.toNamed(isTask ? Routes.task : Routes.note, arguments: isTask ? task!.id : note!.id),
        child: Row(
          children: [
            Icon(
              isTask ? Icons.check_circle_outline_rounded : Icons.sticky_note_2_outlined,
              color: isTask ? t.accent : t.warning,
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text([(isTask ? 'item_task' : 'item_note').tr, ...meta].join(' · '), style: context.text.labelSmall),
                  const SizedBox(height: 2),
                  AutoDirText(title, maxLines: 2, style: context.text.titleMedium),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    AutoDirText(sub, maxLines: 2, style: context.text.bodySmall),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'undo_item'.tr,
              icon: Icon(Icons.close_rounded, color: t.inkFaint),
              onPressed: () async {
                isTask ? await sl<TaskRepository>().trash(task!.id) : await sl<NoteRepository>().trash(note!.id);
                Toast.show(
                  'moved_to_trash'.tr,
                  actionLabel: 'undo'.tr,
                  onAction: () =>
                      isTask ? sl<TaskRepository>().restore(task!.id) : sl<NoteRepository>().restore(note!.id),
                );
              },
            ),
          ],
        ),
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
        final list = snap.data ?? const <VoiceCapture>[];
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
