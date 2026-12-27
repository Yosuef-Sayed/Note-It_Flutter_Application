import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/organizer_contract.dart';
import '../../routes/app_routes.dart';
import '../ai_assistant/ai_engines.dart';
import '../voice_recording/capture_pipeline.dart';
import '../voice_recording/capture_result_view.dart';

/// What a scanned page asks for: tasks, events, shopping, notes. Nothing is
/// saved until the person has chosen.
class ScanSortView extends StatefulWidget {
  const ScanSortView({super.key, required this.text, required this.saveText, required this.onSaved});
  final String text;

  /// Saves the page itself as a note.
  final Future<void> Function() saveText;
  final VoidCallback onSaved;

  @override
  State<ScanSortView> createState() => _ScanSortViewState();
}

class _ScanSortViewState extends State<ScanSortView> {
  List<OrganizedItem>? _items;
  final _off = <int>{};
  AiUnavailable? _missing;
  bool _failed = false, _saving = false, _withText = true;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    setState(() {
      _missing = null;
      _failed = false;
    });
    try {
      final r = await Get.find<CapturePipeline>().propose(widget.text);
      if (mounted) setState(() => _items = r.items);
    } on AiUnavailable catch (e) {
      if (mounted) setState(() => _missing = e);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _save() async {
    final chosen = [
      for (final (i, item) in (_items ?? const <OrganizedItem>[]).indexed)
        if (!_off.contains(i)) item,
    ];
    if (chosen.isEmpty && !_withText) return Toast.show('scan_nothing_chosen'.tr);
    setState(() => _saving = true);
    try {
      if (chosen.isNotEmpty) {
        await Get.find<CapturePipeline>().createEntries(
          'scan:${const Uuid().v4()}',
          chosen,
          replacePrevious: false,
          source: NoteSource.ai,
        );
      }
      if (_withText) await widget.saveText();
      Toast.success('scan_saved'.tr);
      widget.onSaved();
    } on Exception {
      Toast.error('something_wrong'.tr);
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = _items;
    if (_missing != null || _failed) {
      final memory = _missing?.reason == AiUnavailableReason.insufficientMemory;
      return ListView(
        padding: const EdgeInsets.all(Gap.xl),
        children: [
          MarginCard(
            railColor: t.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_missing?.message ?? 'something_wrong'.tr, style: context.text.titleMedium),
                const SizedBox(height: Gap.md),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    if (_missing != null && !memory)
                      FilledButton(
                        onPressed: () async {
                          await Get.toNamed<void>(Routes.models);
                          await _find();
                        },
                        child: Text('go_to_models'.tr),
                      )
                    else
                      FilledButton(onPressed: _find, child: Text('retry'.tr)),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }
    if (items == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Gap.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: Gap.lg),
              Text('scan_sorting'.tr, style: context.text.titleMedium, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
      children: [
        Text(
          (items.isEmpty ? 'scan_sort_nothing' : 'scan_sort_hint').tr,
          style: context.text.bodyMedium?.copyWith(color: t.inkSoft),
        ),
        const SizedBox(height: Gap.md),
        for (final (i, item) in items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: _Proposal(
              item: item,
              chosen: !_off.contains(i),
              onChosen: (v) => setState(() => v ? _off.remove(i) : _off.add(i)),
              onChanged: (v) => setState(() => items[i] = v),
            ),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _withText,
          onChanged: (v) => setState(() => _withText = v),
          title: Text('scan_sort_text'.tr),
        ),
        const SizedBox(height: Gap.sm),
        FilledButton(onPressed: _saving ? null : _save, child: Text('save'.tr)),
      ],
    );
  }
}

class _Proposal extends StatelessWidget {
  const _Proposal({required this.item, required this.chosen, required this.onChosen, required this.onChanged});
  final OrganizedItem item;
  final bool chosen;
  final ValueChanged<bool> onChosen;
  final ValueChanged<OrganizedItem> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final when = [
      if (item.date case final d?) Fmt.relativeDate(d),
      if (item.minute case final m?) Fmt.minuteOfDay(m),
    ].join(' ');
    final meta = [
      'item_${item.kind.name}'.tr,
      if (item.date case final d? when item.isDeadline) Fmt.by(d, minute: item.minute) else if (when.isNotEmpty) when,
      if (item.repeat case final r?) Fmt.recurrence(r),
      if (item.priority != TaskPriority.none) 'priority_${item.priority.name}'.tr,
    ];
    return MarginCard(
      railColor: chosen ? (item.kind.isNote ? t.warning : t.accent) : t.line,
      padding: const EdgeInsetsDirectional.fromSTEB(Gap.sm, Gap.sm, Gap.md, Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(value: chosen, onChanged: (v) => onChosen(v ?? false), semanticLabel: item.title),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Gap.sm),
                Text(meta.join(' · '), style: context.text.labelSmall),
                InkWell(
                  onTap: () async {
                    final title = await Dialogs.prompt(title: 'edit'.tr, initial: item.title);
                    if (title != null) onChanged(item.copyWith(title: title.trim()));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                    child: AutoDirText(item.title, style: context.text.titleMedium),
                  ),
                ),
                if (item.steps.isNotEmpty) AutoDirText(item.steps.join('، '), style: context.text.bodySmall),
                if (item.quote.trim() != item.title.trim())
                  AutoDirText('scan_written'.trWith({'quote': item.quote}), maxLines: 3, style: context.text.bodySmall),
                for (final question in item.clarify)
                  ClarifyQuestion(question: question, onAnswer: (o) => onChanged(item.answered(question, o))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
