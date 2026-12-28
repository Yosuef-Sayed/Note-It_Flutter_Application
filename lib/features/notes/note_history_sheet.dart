import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/common.dart';
import '../../domain/repositories/repositories.dart';

/// Local edit history: snapshots taken at most every 10 minutes of editing.
abstract final class NoteHistorySheet {
  static Future<void> show(String noteId, Future<void> Function(NoteRevision) onRestore) => Dialogs.sheet(
    FutureBuilder<List<NoteRevision>>(
      future: sl<NoteRepository>().revisions(noteId),
      builder: (context, snap) {
        final t = context.tokens;
        final revs = snap.data ?? const <NoteRevision>[];
        return Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('history'.tr, style: context.text.titleLarge),
              const SizedBox(height: Gap.xs),
              Text('history_explain'.tr, style: context.text.bodySmall),
              const SizedBox(height: Gap.md),
              if (!snap.hasData)
                const BrandLoader()
              else if (revs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Text('history_empty'.tr, style: context.text.bodySmall),
                )
              else
                for (final r in revs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Container(
                      padding: const EdgeInsets.all(Gap.md),
                      decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.md)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${Fmt.fullDate(r.createdAt.toLocal())} · ${Fmt.time(r.createdAt.toLocal())}',
                                  style: context.text.labelMedium,
                                ),
                                const SizedBox(height: 4),
                                AutoDirText(
                                  [
                                    r.title,
                                    r.plainText.characters.take(200).string,
                                  ].where((s) => s.trim().isNotEmpty).join(' - '),
                                  maxLines: 2,
                                  style: context.text.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              Get.back();
                              await onRestore(r);
                            },
                            child: Text('restore'.tr),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    ),
  );
}
