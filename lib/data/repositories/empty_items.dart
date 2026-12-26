import 'package:drift/drift.dart';

import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../database/app_database.dart';
import 'flashcard_repository.dart';

/// Clears out notes, tasks and flashcards that hold nothing at all, for
/// example a note that was open and still blank when the system closed the
/// app. Screens already do this when they close; this catches the rest.
///
/// "Nothing" is strict: no title, no text, no attachment, no earlier version,
/// no subtask, and untouched for a while, so drafts are never removed.
class EmptyItems {
  EmptyItems(this._db, this._notes, this._tasks, this._cards);
  final AppDatabase _db;
  final NoteRepository _notes;
  final TaskRepository _tasks;
  final FlashcardRepository _cards;

  static const _grace = Duration(hours: 1);

  Future<int> sweep({DateTime? now}) async {
    final before = Variable<DateTime>((now ?? DateTime.now()).toUtc().subtract(_grace));
    String noFiles(AttachmentOwner o) =>
        'NOT EXISTS (SELECT 1 FROM attachments a WHERE a.owner_id = x.id '
        'AND a.owner_type = ${o.index} AND a.deleted_at IS NULL)';
    Future<List<String>> ids(String sql) async =>
        (await _db.customSelect(sql, variables: [before]).get()).map((r) => r.read<String>('id')).toList();

    final notes = await ids(
      "SELECT x.id FROM notes x WHERE x.deleted_at IS NULL AND trim(x.title) = '' AND trim(x.plain_text) = '' "
      "AND x.updated_at < ? AND ${noFiles(AttachmentOwner.note)} "
      'AND NOT EXISTS (SELECT 1 FROM note_revisions r WHERE r.note_id = x.id)',
    );
    final tasks = await ids(
      "SELECT x.id FROM tasks x WHERE x.deleted_at IS NULL AND trim(x.title) = '' AND trim(x.notes) = '' "
      "AND x.updated_at < ? AND ${noFiles(AttachmentOwner.task)} "
      'AND NOT EXISTS (SELECT 1 FROM tasks s WHERE s.parent_id = x.id AND s.deleted_at IS NULL)',
    );
    final cards = await ids(
      "SELECT x.id FROM cards x WHERE x.deleted_at IS NULL AND trim(x.front) = '' AND trim(x.back) = '' "
      'AND x.updated_at < ? AND ${noFiles(AttachmentOwner.card)}',
    );
    for (final id in notes) {
      await _notes.deleteForever(id);
    }
    for (final id in tasks) {
      await _tasks.deleteForever(id);
    }
    for (final id in cards) {
      await _cards.deleteCard(id);
    }
    return notes.length + tasks.length + cards.length;
  }
}
