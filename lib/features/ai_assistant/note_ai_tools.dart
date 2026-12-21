import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/organizer_contract.dart';
import '../../routes/app_routes.dart';
import '../model_management/model_manager.dart';
import '../voice_recording/capture_pipeline.dart';
import 'ai_engines.dart';

enum _Kind { assist, translateToEn, translateToAr, extractTasks }

/// Offline AI actions for a note. Works on the selected text, or the whole
/// note when nothing is selected. Results are previewed first; the person
/// chooses to replace, insert or copy — the original is never overwritten
/// silently (a history snapshot is saved before any replacement).
abstract final class NoteAiTools {
  static Future<void> sheet(Note note, {q.QuillController? quill}) {
    final sel = quill?.selection;
    final selectedText = (quill != null && sel != null && !sel.isCollapsed)
        ? quill.document.getPlainText(sel.start, sel.end - sel.start).trim()
        : '';
    final scope = selectedText.isNotEmpty ? 'ai_scope_selection'.tr : 'ai_scope_note'.tr;
    final actions = <(IconData, String, _Kind, AssistAction?)>[
      (Icons.short_text_rounded, 'summarize'.tr, _Kind.assist, AssistAction.summarize),
      (Icons.edit_note_rounded, 'ai_rewrite'.tr, _Kind.assist, AssistAction.rewrite),
      (Icons.unfold_more_rounded, 'ai_expand'.tr, _Kind.assist, AssistAction.expand),
      (Icons.spellcheck_rounded, 'ai_fix_grammar'.tr, _Kind.assist, AssistAction.fixGrammar),
      (Icons.lightbulb_outline_rounded, 'ai_clarify'.tr, _Kind.assist, AssistAction.clarify),
      (Icons.translate_rounded, 'ai_translate_en'.tr, _Kind.translateToEn, null),
      (Icons.translate_rounded, 'ai_translate_ar'.tr, _Kind.translateToAr, null),
      (Icons.checklist_rtl_rounded, 'note_to_tasks'.tr, _Kind.extractTasks, null),
    ];
    return Dialogs.sheet(
      Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('ai_tools'.tr, style: context.text.titleLarge),
              subtitle: Text('$scope · ${'ai_offline'.tr}', style: context.text.bodySmall),
            ),
            for (final (icon, label, kind, action) in actions)
              SheetAction(
                icon: icon,
                label: label,
                onTap: () {
                  Get.back();
                  _run(note, quill, selectedText, kind, action);
                },
              ),
            const SizedBox(height: Gap.md),
          ],
        ),
      ),
    );
  }

  static bool _ensure({bool translator = false}) {
    final m = Get.find<ModelManager>();
    final missing = translator ? m.activeTranslator == null : m.activeOrganizer == null;
    if (!missing) return true;
    Dialogs.confirm(
      title: translator ? 'ai_need_translator'.tr : 'capture_need_llm'.tr,
      message: translator ? 'ai_need_translator_body'.tr : 'models_organizer_desc'.tr,
      confirmLabel: 'go_to_models'.tr,
    ).then((ok) {
      if (ok) Get.toNamed(Routes.models);
    });
    return false;
  }

  static Future<T?> _withProgress<T>(Future<T> Function() job) async {
    Get.dialog(
      PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(Gap.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [const CircularProgressIndicator(), const SizedBox(height: Gap.lg), Text('step_understanding'.tr)],
              ),
            ),
          ),
        ),
      ),
      barrierDismissible: false,
    );
    try {
      return await job();
    } on AiUnavailable catch (e) {
      Toast.error(e.reason == AiUnavailableReason.insufficientMemory ? 'ai_low_memory'.tr : 'capture_need_llm'.tr);
      return null;
    } catch (_) {
      Toast.error('something_wrong'.tr);
      return null;
    } finally {
      if (Get.isDialogOpen ?? false) Get.back();
    }
  }

  static Future<void> _run(Note note, q.QuillController? quill, String selected, _Kind kind, AssistAction? action) async {
    final input = selected.isNotEmpty
        ? selected
        : [note.title, note.plainText].where((s) => s.trim().isNotEmpty).join('\n');
    if (input.trim().isEmpty) {
      Toast.show('ai_nothing'.tr);
      return;
    }
    final pipeline = Get.find<CapturePipeline>();
    switch (kind) {
      case _Kind.extractTasks:
        if (!_ensure()) return;
        final items = await _withProgress(() => pipeline.organizeText(input));
        if (items == null) return;
        final tasks = items.where((i) => i.kind == OrganizedKind.task).toList();
        if (tasks.isEmpty) {
          Toast.show('no_tasks_found'.tr);
          return;
        }
        final created = await pipeline.createEntries('note:${note.id}', tasks, replacePrevious: false);
        Toast.success('tasks_extracted'.trWith({'count': created.length}), icon: Icons.auto_awesome_rounded);
      case _Kind.translateToEn || _Kind.translateToAr:
        if (!_ensure(translator: true)) return;
        final to = kind == _Kind.translateToEn ? 'en' : 'ar';
        final out = await _withProgress(
          () => pipeline.translator.translateAll([input], from: to == 'en' ? 'ar' : 'en', to: to),
        );
        if (out != null && out.first.trim().isNotEmpty) await _preview(note, quill, selected.isNotEmpty, out.first);
      case _Kind.assist:
        if (!_ensure()) return;
        final out = await _withProgress(() => pipeline.organizer.assist(action!, input));
        if (out != null && out.trim().isNotEmpty) await _preview(note, quill, selected.isNotEmpty, out);
    }
  }

  static Future<void> _preview(Note note, q.QuillController? quill, bool hasSelection, String result) => Dialogs.sheet(
    Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: context.tokens.accent),
                const SizedBox(width: Gap.sm),
                Text('ai_result'.tr, style: context.text.titleLarge),
              ],
            ),
            const SizedBox(height: Gap.md),
            Container(
              padding: const EdgeInsets.all(Gap.lg),
              decoration: BoxDecoration(color: context.tokens.sunken, borderRadius: BorderRadius.circular(Radii.lg)),
              child: AutoDirText(result, style: context.text.bodyLarge?.copyWith(height: 1.6)),
            ),
            const SizedBox(height: Gap.lg),
            if (quill != null) ...[
              FilledButton.icon(
                onPressed: () async {
                  Get.back();
                  await sl<NoteRepository>().snapshot(note.id);
                  _replace(quill, hasSelection, result);
                  Toast.show('ai_replaced'.tr, actionLabel: 'undo'.tr, onAction: quill.undo);
                },
                icon: const Icon(Icons.find_replace_rounded),
                label: Text(hasSelection ? 'ai_replace_selection'.tr : 'ai_replace_note'.tr),
              ),
              const SizedBox(height: Gap.sm),
              OutlinedButton.icon(
                onPressed: () {
                  Get.back();
                  _insertBelow(quill, result);
                },
                icon: const Icon(Icons.playlist_add_rounded),
                label: Text('ai_insert_below'.tr),
              ),
              const SizedBox(height: Gap.sm),
            ],
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: result));
                Toast.success('copied'.tr, icon: Icons.copy_rounded);
              },
              icon: const Icon(Icons.copy_rounded),
              label: Text('copy'.tr),
            ),
          ],
        ),
      ),
    ),
  );

  static void _replace(q.QuillController quill, bool hasSelection, String text) {
    final sel = quill.selection;
    if (hasSelection && !sel.isCollapsed) {
      quill.replaceText(sel.start, sel.end - sel.start, text, TextSelection.collapsed(offset: sel.start + text.length));
    } else {
      final len = quill.document.length - 1;
      quill.replaceText(0, len, text, TextSelection.collapsed(offset: text.length));
    }
  }

  static void _insertBelow(q.QuillController quill, String text) {
    final sel = quill.selection;
    final end = (sel.isValid ? sel.end : quill.document.length - 1).clamp(0, quill.document.length - 1);
    final insert = '\n$text\n';
    quill.replaceText(end, 0, insert, TextSelection.collapsed(offset: end + insert.length));
  }
}
