import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Value;

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/mappers.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import 'widgets/note_card.dart';

class ArchiveView extends StatelessWidget {
  const ArchiveView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('archive'.tr)),
    body: StreamBuilder<List<Note>>(
      stream: sl<NoteRepository>().watchNotes(const NoteQuery(archived: true)),
      builder: (context, snap) {
        final notes = snap.data ?? const <Note>[];
        if (snap.hasData && notes.isEmpty) {
          return EmptyState(
            illustration: Illustration.notes,
            title: 'archive'.tr,
            body: '',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(Gap.xl),
          itemCount: notes.length,
          separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
          itemBuilder: (_, i) => NoteCard(
            note: notes[i],
            list: true,
            onLongPress: () =>
                sl<NoteRepository>().setArchived(notes[i].id, false),
          ),
        );
      },
    ),
  );
}

/// Trash for both notes and tasks. Items stay restorable until emptied.
class TrashView extends StatelessWidget {
  const TrashView({super.key});

  Stream<List<TaskItem>> _trashedTasks() {
    final db = sl<AppDatabase>();
    return (db.select(db.tasks)..where(
          (t) =>
              t.trashedAt.isNotNull() &
              t.deletedAt.isNull() &
              t.parentId.isNull(),
        ))
        .watch()
        .map((r) => r.map((e) => e.toEntity()).toList());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final notes = sl<NoteRepository>();
    final tasks = sl<TaskRepository>();
    return StreamBuilder<List<Note>>(
      stream: notes.watchNotes(const NoteQuery(trashed: true)),
      builder: (context, ns) => StreamBuilder<List<TaskItem>>(
        stream: _trashedTasks(),
        builder: (context, ts) {
          final n = ns.data ?? const <Note>[];
          final tk = ts.data ?? const <TaskItem>[];
          final total = n.length + tk.length;
          return Scaffold(
            appBar: AppBar(
              title: Text('trash'.tr),
              actions: [
                if (total > 0)
                  TextButton(
                    onPressed: () async {
                      if (await Dialogs.confirm(
                        title: 'empty_trash'.tr,
                        message: 'empty_trash_confirm'.trWith({'count': total}),
                        confirmLabel: 'delete_forever'.tr,
                        destructive: true,
                      )) {
                        await notes.emptyTrash();
                        for (final x in tk) {
                          await tasks.deleteForever(x.id);
                        }
                      }
                    },
                    child: Text(
                      'empty_trash'.tr,
                      style: TextStyle(color: t.danger),
                    ),
                  ),
              ],
            ),
            body: total == 0 && ns.hasData && ts.hasData
                ? EmptyState(
                    illustration: Illustration.trash,
                    title: 'trash_empty'.tr,
                    body: '',
                  )
                : ListView(
                    padding: const EdgeInsets.all(Gap.xl),
                    children: [
                      for (final note in n)
                        _TrashRow(
                          icon: Icons.sticky_note_2_outlined,
                          title: note.title.isEmpty
                              ? (note.plainText.isEmpty
                                    ? 'untitled'.tr
                                    : note.plainText)
                              : note.title,
                          when: note.trashedAt,
                          onRestore: () => notes.restore(note.id),
                          onDelete: () => notes.deleteForever(note.id),
                        ),
                      for (final task in tk)
                        _TrashRow(
                          icon: Icons.check_circle_outline_rounded,
                          title: task.title,
                          when: task.trashedAt,
                          onRestore: () => tasks.restore(task.id),
                          onDelete: () => tasks.deleteForever(task.id),
                        ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _TrashRow extends StatelessWidget {
  const _TrashRow({
    required this.icon,
    required this.title,
    required this.when,
    required this.onRestore,
    required this.onDelete,
  });
  final IconData icon;
  final String title;
  final DateTime? when;
  final VoidCallback onRestore;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: Gap.sm),
      padding: const EdgeInsetsDirectional.fromSTEB(
        Gap.lg,
        Gap.sm,
        Gap.xs,
        Gap.sm,
      ),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: t.line),
      ),
      child: Row(
        children: [
          Icon(icon, color: t.inkFaint),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoDirText(title, maxLines: 1, style: context.text.bodyLarge),
                if (when != null)
                  Text(Fmt.ago(when!), style: context.text.labelSmall),
              ],
            ),
          ),
          IconButton(
            tooltip: 'restore'.tr,
            icon: const Icon(Icons.restore_rounded),
            onPressed: onRestore,
          ),
          IconButton(
            tooltip: 'delete_forever'.tr,
            icon: Icon(Icons.delete_forever_outlined, color: t.danger),
            onPressed: () async {
              if (await Dialogs.confirm(
                title: 'delete_forever'.tr,
                message: 'delete_forever_confirm'.tr,
                destructive: true,
              )) {
                await onDelete();
              }
            },
          ),
        ],
      ),
    );
  }
}
