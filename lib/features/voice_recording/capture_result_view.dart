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
    return Scaffold(
      appBar: AppBar(
        title: Text('processing'.tr),
        actions: [
          IconButton(
            tooltip: 'delete'.tr,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              if (await Dialogs.confirm(title: 'delete'.tr, message: 'delete_forever_confirm'.tr, destructive: true)) {
                await sl<CaptureRepository>().delete(id);
                Get.back();
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<VoiceCapture?>(
        stream: sl<CaptureRepository>().watchCapture(id),
        builder: (context, snap) {
          final c = snap.data;
          if (c == null) return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
            children: [
              _Steps(capture: c),
              const SizedBox(height: Gap.xl),
              if (c.status == CaptureStatus.needsModel) _NeedsModel(capture: c),
              if (c.status == CaptureStatus.failed)
                MarginCard(
                  railColor: t.danger,
                  child: Row(
                    children: [
                      Expanded(child: Text('capture_failed'.tr, style: context.text.titleMedium)),
                      FilledButton(onPressed: () => Get.find<CapturePipeline>().retry(c.id), child: Text('retry'.tr)),
                    ],
                  ),
                ),
              if (c.status == CaptureStatus.completed) _Results(capture: c),
              if (c.transcript?.isNotEmpty ?? false) ...[
                const SizedBox(height: Gap.xl),
                SectionHeader(
                  'transcript'.tr,
                  trailing: IconButton(
                    tooltip: 'copy'.tr,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: c.transcript!));
                      Toast.show('copied'.tr);
                    },
                  ),
                ),
                Container(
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
          );
        },
      ),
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
    int reached = switch (s) {
      CaptureStatus.recording || CaptureStatus.recorded => 0,
      CaptureStatus.transcribing => 1,
      CaptureStatus.transcribed || CaptureStatus.analyzing => 2,
      CaptureStatus.completed => 4,
      CaptureStatus.needsModel => (capture.transcript?.isNotEmpty ?? false) ? 2 : 1,
      CaptureStatus.failed => (capture.transcript?.isNotEmpty ?? false) ? 2 : 1,
    };
    final steps = ['step_saved', 'step_transcribing', 'step_understanding', 'step_done'];
    final pipeline = Get.find<CapturePipeline>();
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
                      color: i < reached ? t.accent : (i == reached && !s.isTerminal ? t.accentSoft : t.sunken),
                    ),
                    child: i < reached
                        ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                        : (i == reached && !s.isTerminal
                              ? Padding(
                                  padding: const EdgeInsets.all(7),
                                  child: CircularProgressIndicator(strokeWidth: 2, color: t.accent),
                                )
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

class _Results extends StatelessWidget {
  const _Results({required this.capture});
  final VoiceCapture capture;

  List<Map<String, dynamic>> get _items {
    try {
      final j = jsonDecode(capture.resultJson ?? '{}');
      final items = j is Map ? j['items'] : null;
      return items is List ? items.whereType<Map<String, dynamic>>().toList() : const [];
    } catch (_) {
      return const [];
    }
  }

  static Future<(List<Note>, List<TaskItem>)> _load(List<String> noteIds, List<String> taskIds) async =>
      (await sl<NoteRepository>().byIds(noteIds), await sl<TaskRepository>().byIds(taskIds));

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final noteIds = [
      for (final i in items)
        if (i['type'] == 'note') i['id'] as String,
    ];
    final taskIds = [
      for (final i in items)
        if (i['type'] == 'task') i['id'] as String,
    ];
    return FutureBuilder<(List<Note>, List<TaskItem>)>(
      future: _load(noteIds, taskIds),
      builder: (context, snap) {
        final notes = snap.data?.$1 ?? const <Note>[];
        final tasks = snap.data?.$2 ?? const <TaskItem>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HighlightTitle('capture_result_title'.tr, style: context.text.headlineSmall),
            const SizedBox(height: Gap.xs),
            Text('capture_result_items'.trWith({'count': notes.length + tasks.length}), style: context.text.bodySmall),
            const SizedBox(height: Gap.lg),
            for (final task in tasks) _ResultCard.task(task),
            for (final note in notes) _ResultCard.note(note),
          ],
        );
      },
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard.task(TaskItem this.task) : note = null;
  const _ResultCard.note(Note this.note) : task = null;
  final TaskItem? task;
  final Note? note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isTask = task != null;
    final title = isTask ? task!.title : note!.title;
    final sub = isTask ? (task!.dueDate != null ? Fmt.due(task!) : '') : note!.plainText;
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
                  Text(
                    (isTask ? 'item_task' : 'item_note').tr.toUpperCase(),
                    style: context.text.labelSmall?.copyWith(letterSpacing: 1),
                  ),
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
                  onAction: () {
                    isTask ? sl<TaskRepository>().restore(task!.id) : sl<NoteRepository>().restore(note!.id);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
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
          itemBuilder: (_, i) => CaptureRow(capture: list[i]),
        );
      },
    ),
  );
}
