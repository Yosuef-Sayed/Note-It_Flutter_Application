import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/organizer_contract.dart';
import '../voice_recording/capture_pipeline.dart';
import 'proposal_card.dart';

/// The tasks found in a note. Nothing is saved until the person has chosen,
/// and saving can be undone.
class NoteTasksSheet extends StatefulWidget {
  const NoteTasksSheet({super.key, required this.noteId, required this.items});
  final String noteId;
  final List<OrganizedItem> items;

  @override
  State<NoteTasksSheet> createState() => _NoteTasksSheetState();
}

class _NoteTasksSheetState extends State<NoteTasksSheet> {
  late final _items = [...widget.items];
  final _off = <int>{};
  bool _saving = false;

  Future<void> _save() async {
    final chosen = [
      for (final (i, item) in _items.indexed)
        if (!_off.contains(i)) item,
    ];
    if (chosen.isEmpty) return Toast.show('scan_nothing_chosen'.tr);
    setState(() => _saving = true);
    try {
      final saved = await Get.find<CapturePipeline>().createEntries(
        'note:${widget.noteId}',
        chosen,
        replacePrevious: false,
      );
      final added = [
        for (final r in saved)
          if (r['existing'] != true) r['id']! as String,
      ];
      if (mounted) Navigator.pop(context);
      added.isEmpty
          ? Toast.show('capture_already'.tr)
          : Toast.show(
              'tasks_extracted'.trWith({'count': added.length}),
              actionLabel: 'undo'.tr,
              onAction: () => unawaited(_undo(added)),
            );
    } on Exception {
      Toast.error('something_wrong'.tr);
      if (mounted) setState(() => _saving = false);
    }
  }

  static Future<void> _undo(List<String> ids) async {
    for (final id in ids) {
      await sl<TaskRepository>().trash(id);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('note_to_tasks'.tr, style: context.text.headlineSmall),
        const SizedBox(height: Gap.xs),
        Text('scan_sort_hint'.tr, style: context.text.bodyMedium?.copyWith(color: context.tokens.inkSoft)),
        const SizedBox(height: Gap.md),
        for (final (i, item) in _items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: ProposalCard(
              item: item,
              chosen: !_off.contains(i),
              onChosen: (v) => setState(() => v ? _off.remove(i) : _off.add(i)),
              onChanged: (v) => setState(() => _items[i] = v),
            ),
          ),
        const SizedBox(height: Gap.sm),
        FilledButton(onPressed: _saving ? null : _save, child: Text('save'.tr)),
      ],
    ),
  );
}
