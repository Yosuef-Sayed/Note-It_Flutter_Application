import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/organizer_contract.dart';
import '../../routes/app_routes.dart';
import '../model_management/model_manager.dart';
import '../voice_recording/capture_pipeline.dart';
import 'ai_engines.dart';

/// Practical on-device AI actions for an existing note:
/// * extract the tasks hidden in a paragraph into real tasks;
/// * summarize a long note.
abstract final class NoteAiTools {
  static Future<void> sheet(Note note) => Dialogs.sheet(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text('ai_tools'.tr, style: context.text.titleLarge),
            subtitle: Text('models_subtitle'.tr, style: context.text.bodySmall),
          ),
          SheetAction(
            icon: Icons.checklist_rtl_rounded,
            label: 'note_to_tasks'.tr,
            onTap: () {
              Get.back();
              extractTasks(note);
            },
          ),
          SheetAction(
            icon: Icons.short_text_rounded,
            label: 'summarize'.tr,
            onTap: () {
              Get.back();
              summarize(note);
            },
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );

  static bool _ensureModel() {
    if (Get.find<ModelManager>().activeOrganizer != null) return true;
    Dialogs.confirm(
      title: 'capture_need_llm'.tr,
      message: 'models_organizer_desc'.tr,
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
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: Gap.lg),
                  Text('step_understanding'.tr),
                ],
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
      Toast.show(
        e.reason == AiUnavailableReason.insufficientMemory ? 'model_not_compatible'.tr : 'capture_need_llm'.tr,
      );
      return null;
    } catch (_) {
      Toast.show('something_wrong'.tr);
      return null;
    } finally {
      if (Get.isDialogOpen ?? false) Get.back();
    }
  }

  static Future<void> extractTasks(Note note) async {
    if (!_ensureModel()) return;
    final text = [note.title, note.plainText].where((s) => s.trim().isNotEmpty).join('\n');
    final items = await _withProgress(() => Get.find<CapturePipeline>().organizer.organize(text, LocalDate.today()));
    if (items == null) return;
    final tasks = items.where((i) => i.kind == OrganizedKind.task).toList();
    if (tasks.isEmpty) {
      Toast.show('no_tasks_found'.tr);
      return;
    }
    final created = await Get.find<CapturePipeline>().createEntries('note:${note.id}', tasks, replacePrevious: false);
    Toast.show('tasks_extracted'.trWith({'count': created.length}), icon: Icons.auto_awesome_rounded);
  }

  static Future<void> summarize(Note note) async {
    if (!_ensureModel()) return;
    final summary = await _withProgress(
      () => Get.find<CapturePipeline>().organizer.summarize('${note.title}\n${note.plainText}'),
    );
    if (summary == null || summary.isEmpty) return;
    await Dialogs.sheet(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: context.tokens.accent),
                  const SizedBox(width: Gap.sm),
                  Text('summary'.tr, style: context.text.titleLarge),
                ],
              ),
              const SizedBox(height: Gap.md),
              AutoDirText(summary, style: context.text.bodyLarge?.copyWith(height: 1.6)),
              const SizedBox(height: Gap.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: summary));
                      Toast.show('copied'.tr);
                    },
                    child: Text('copy'.tr),
                  ),
                  FilledButton(onPressed: Get.back, child: Text('done'.tr)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
