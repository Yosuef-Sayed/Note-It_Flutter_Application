import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/organizer_contract.dart';
import '../voice_recording/capture_result_view.dart';

/// Something that was found in a text, to take or leave. The title can be
/// changed before anything is saved.
class ProposalCard extends StatelessWidget {
  const ProposalCard({
    super.key,
    required this.item,
    required this.chosen,
    required this.onChosen,
    required this.onChanged,
  });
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
