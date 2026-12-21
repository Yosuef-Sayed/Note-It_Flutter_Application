import '../entities/entities.dart';

enum NoteSort { updated, created, title }

class NoteQuery {
  const NoteQuery({
    this.folderId,
    this.tagId,
    this.archived = false,
    this.trashed = false,
    this.favoritesOnly = false,
    this.sort = NoteSort.updated,
  });
  final String? folderId;
  final String? tagId;
  final bool archived;
  final bool trashed;
  final bool favoritesOnly;
  final NoteSort sort;
}

abstract interface class NoteRepository {
  Stream<List<Note>> watchNotes(NoteQuery query);
  Stream<Note?> watchNote(String id);
  Future<Note?> getNote(String id);
  Future<Note> create({
    String title = '',
    String body = '',
    String plainText = '',
    String? folderId,
    List<String> tagIds = const [],
    NoteSource source = NoteSource.manual,
  });
  Future<void> save(Note note);
  Future<void> setPinned(String id, bool value);
  Future<void> setFavorite(String id, bool value);
  Future<void> setArchived(String id, bool value);
  Future<void> trash(String id);
  Future<void> restore(String id);
  Future<void> deleteForever(String id);
  Future<int> emptyTrash();
  Future<List<NoteRevision>> revisions(String noteId);
  Future<List<Note>> byIds(List<String> ids);
  Stream<int> watchCount();
}

class NoteRevision {
  const NoteRevision({
    required this.id,
    required this.noteId,
    required this.title,
    required this.body,
    required this.plainText,
    required this.createdAt,
  });
  final int id;
  final String noteId;
  final String title;
  final String body;
  final String plainText;
  final DateTime createdAt;
}

abstract interface class TaskRepository {
  /// All live (not trashed) top-level tasks, done or not.
  Stream<List<TaskItem>> watchTopLevel();
  Stream<List<TaskItem>> watchSubtasks(String parentId);
  Stream<TaskItem?> watchTask(String id);
  Future<TaskItem?> getTask(String id);
  Future<List<TaskItem>> allActive();
  Future<TaskItem> create({
    required String title,
    String notes = '',
    TaskPriority priority = TaskPriority.none,
    LocalDate? dueDate,
    int? dueMinute,
    int? reminderMinutesBefore,
    String? folderId,
    List<String> tagIds = const [],
    String? parentId,
    RecurrenceRule? recurrence,
    LocalDate? plannedFor,
    String? sourceCaptureId,
  });
  Future<void> save(TaskItem task);
  Future<void> setDone(String id, bool done);
  Future<void> trash(String id);
  Future<void> restore(String id);
  Future<void> deleteForever(String id);

  /// Completion log of recurring tasks.
  Stream<List<OccurrenceCompletion>> watchCompletions({String? taskId, LocalDate? from, LocalDate? to});
  Future<void> setOccurrenceDone(String taskId, LocalDate date, bool done);
  Future<List<TaskItem>> byIds(List<String> ids);
}

abstract interface class OrganizationRepository {
  Stream<List<Folder>> watchFolders();
  Stream<List<Tag>> watchTags();
  Future<List<Folder>> folders();
  Future<List<Tag>> tags();
  Future<Folder> createFolder(String name, int color, {String icon = 'folder', FolderKind kind = FolderKind.both});
  Future<void> saveFolder(Folder folder);
  Future<void> deleteFolder(String id);
  Future<Tag> createTag(String name, int color);
  Future<Tag> ensureTag(String name);
  Future<void> renameTag(String id, String name, int color);
  Future<void> deleteTag(String id);
}

abstract interface class AttachmentRepository {
  Stream<List<Attachment>> watchFor(AttachmentOwner owner, String? ownerId);
  Stream<List<Attachment>> watchAll();
  Future<Attachment> importFile(
    String sourcePath, {
    required String fileName,
    AttachmentOwner owner = AttachmentOwner.none,
    String? ownerId,
  });
  Future<String> absolutePath(Attachment a);
  Future<void> attach(String id, AttachmentOwner owner, String? ownerId);
  Future<void> delete(String id);
  Stream<int> watchTotalBytes();
}

abstract interface class CaptureRepository {
  Stream<List<VoiceCapture>> watchRecent({int limit = 30});
  Stream<VoiceCapture?> watchCapture(String id);
  Future<VoiceCapture?> get(String id);
  Future<VoiceCapture> create({required String audioPath, int durationMs = 0});
  Future<void> update(
    String id, {
    CaptureStatus? status,
    int? durationMs,
    String? transcript,
    String? language,
    String? resultJson,
    String? error,
    bool clearError = false,
    bool incrementAttempts = false,
  });
  Future<List<VoiceCapture>> pending();
  Future<void> delete(String id);
}

class SearchHit {
  const SearchHit.note(Note this.note) : task = null;
  const SearchHit.task(TaskItem this.task) : note = null;
  final Note? note;
  final TaskItem? task;
}

abstract interface class SearchRepository {
  Future<List<SearchHit>> search(String query);
}
