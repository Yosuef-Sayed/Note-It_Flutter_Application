import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/note_tasks.dart';
import '../../routes/app_routes.dart';
import '../model_management/model_catalog.dart';
import '../model_management/model_manager.dart';
import '../notes/note_editor_controller.dart';
import '../voice_recording/capture_pipeline.dart';
import 'ai_engines.dart';
import 'note_tasks_sheet.dart';

/// Offline AI actions for the note being edited, shown above the keyboard.
/// Works on the selected text, or the whole note when nothing is selected.
/// Results are previewed; the person chooses to replace, insert or copy - a
/// history version is saved before any replacement.
class EditorAiPanel extends StatefulWidget {
  const EditorAiPanel({super.key, required this.controller});
  final NoteEditorController controller;
  @override
  State<EditorAiPanel> createState() => _EditorAiPanelState();
}

class _EditorAiPanelState extends State<EditorAiPanel> {
  bool _busy = false;
  String? _result;

  /// The answer so far, shown while it is written.
  String _writing = '';

  /// Selection the result belongs to; captured before the job runs.
  TextSelection? _range;

  static const _actions = <(IconData, String, AssistAction?)>[
    (Icons.short_text_rounded, 'summarize', AssistAction.summarize),
    (Icons.edit_note_rounded, 'ai_rewrite', AssistAction.rewrite),
    (Icons.unfold_more_rounded, 'ai_expand', AssistAction.expand),
    (Icons.spellcheck_rounded, 'ai_fix_grammar', AssistAction.fixGrammar),
    (Icons.lightbulb_outline_rounded, 'ai_clarify', AssistAction.clarify),
    (Icons.checklist_rtl_rounded, 'note_to_tasks', null),
  ];

  q.QuillController get _quill => widget.controller.quill;

  String get _selected {
    final s = _quill.selection;
    return s.isValid && !s.isCollapsed ? _quill.document.getPlainText(s.start, s.end - s.start).trim() : '';
  }

  /// The selected part of the note, or all of it. A note that is only a title
  /// is read by its title.
  List<Object?> get _ops {
    final s = _quill.selection;
    if (widget.controller.plainText.trim().isEmpty) {
      return [
        {'insert': '${widget.controller.title.text}\n'},
      ];
    }
    final all = _quill.document.toDelta();
    return (_selected.isEmpty ? all : all.slice(s.start, s.end)).toJson();
  }

  Future<void> _run(AssistAction? action) async {
    if (_busy) return;
    // A checklist can be read without a model.
    final needsModel = action != null || NoteTasks.read(_ops).open.isEmpty;
    if (needsModel && Get.find<ModelManager>().active(ModelKind.organizer) == null) {
      final go = await Dialogs.confirm(
        title: 'capture_need_llm'.tr,
        message: 'capture_need_llm_body'.tr,
        confirmLabel: 'go_to_models'.tr,
      );
      if (go) await Get.toNamed(Routes.models);
      return;
    }
    final c = widget.controller;
    final selected = _selected;
    final input = selected.isNotEmpty
        ? selected
        : [c.title.text, c.plainText].where((s) => s.trim().isNotEmpty).join('\n');
    if (input.trim().isEmpty) {
      Toast.show('ai_nothing'.tr);
      return;
    }
    _range = selected.isNotEmpty ? _quill.selection : null;
    setState(() {
      _busy = true;
      _result = null;
    });
    final pipeline = Get.find<CapturePipeline>();
    try {
      if (action == null) {
        final n = await c.ensureNote();
        final found = await pipeline.proposeFromNote(_ops);
        if (!mounted) return;
        found.isEmpty
            ? Toast.show('no_tasks_found'.tr)
            : unawaited(Dialogs.sheet<void>(NoteTasksSheet(noteId: n.id, items: found)));
      } else {
        final out = (await pipeline.assist(
          action,
          input,
          onText: (soFar) {
            if (mounted && soFar.isNotEmpty) setState(() => _writing = soFar);
          },
        )).trim();
        if (!mounted) return;
        if (out.isEmpty) {
          Toast.show('ai_no_result'.tr);
        } else {
          setState(() => _result = out);
        }
      }
    } on AiUnavailable catch (e) {
      Toast.error(e.message);
    } catch (e) {
      Toast.error('ai_failed'.tr);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _writing = '';
        });
      }
    }
  }

  Future<void> _apply({required bool replace}) async {
    final text = _result!;
    final n = await widget.controller.ensureNote();
    final r = _range;
    if (replace) {
      await sl<NoteRepository>().snapshot(n.id);
      final start = r?.start ?? 0;
      final len = r == null ? _quill.document.length - 1 : r.end - r.start;
      _quill.replaceText(start, len, text, TextSelection.collapsed(offset: start + text.length));
      Toast.show('ai_replaced'.tr, actionLabel: 'undo'.tr, onAction: _quill.undo);
    } else {
      final end = (r?.end ?? _quill.document.length - 1).clamp(0, _quill.document.length - 1);
      final insert = '\n$text\n';
      _quill.replaceText(end, 0, insert, TextSelection.collapsed(offset: end + insert.length));
    }
    widget.controller.panel.value = EditorPanel.none;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (_busy) {
      return Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)),
            const SizedBox(width: Gap.md),
            Expanded(
              child: _writing.isEmpty
                  ? Text('ai_working'.tr, style: context.text.bodyMedium)
                  : ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.2),
                      child: SingleChildScrollView(
                        reverse: true,
                        child: AutoDirText(_writing, style: context.text.bodyMedium),
                      ),
                    ),
            ),
          ],
        ),
      );
    }
    final result = _result;
    if (result != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.24),
              child: Container(
                padding: const EdgeInsets.all(Gap.md),
                decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.md)),
                child: SingleChildScrollView(child: AutoDirText(result, style: context.text.bodyMedium)),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  TextButton.icon(
                    onPressed: () => _apply(replace: true),
                    icon: const Icon(Icons.find_replace_rounded, size: 18),
                    label: Text(_range != null ? 'ai_replace_selection'.tr : 'ai_replace_note'.tr),
                  ),
                  TextButton.icon(
                    onPressed: () => _apply(replace: false),
                    icon: const Icon(Icons.playlist_add_rounded, size: 18),
                    label: Text('ai_insert_below'.tr),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: result));
                      Toast.success('copied'.tr, icon: Icons.copy_rounded);
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text('copy'.tr),
                  ),
                  IconButton(
                    tooltip: 'close'.tr,
                    onPressed: () => setState(() => _result = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
        children: [
          for (final (icon, label, action) in _actions)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: Gap.sm),
              child: ActionChip(
                avatar: Icon(icon, size: 16, color: t.accent),
                label: Text(label.tr),
                onPressed: () => _run(action),
              ),
            ),
        ],
      ),
    );
  }
}
