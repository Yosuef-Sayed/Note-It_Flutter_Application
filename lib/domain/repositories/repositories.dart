import '../entities/entities.dart';
import '../entities/flashcards.dart';

enum NoteSort { updated, created, title, custom }

class NoteQuery {
  const NoteQuery({
    this.folderId,
    this.tagIds = const {},
    this.archived = false,
    this.trashed = false,
    this.favoritesOnly = false,
    this.sort = NoteSort.updated,
    this.limit,
    this.private = false,
  });

  /// Locked and hidden notes instead of the ordinary ones.
  final bool private;

  /// Page size (null = all). Lists grow it as the user scrolls.
  final int? limit;
  final String? folderId;

  /// Notes that carry *at least one* of these tags. Empty = any note.
  final Set<String> tagIds;
  final bool archived;
  final bool trashed;
  final bool favoritesOnly;
  final NoteSort sort;
}

/// How several picked tags work together, everywhere in the app: an entry is
/// shown when it has at least one of them. No tag picked means no restriction.
/// Tags, favourites and the folder narrow each other down.
bool hasAnyTag(Iterable<String> tagsOfEntry, Iterable<String> picked) =>
    picked.isEmpty || picked.any(tagsOfEntry.contains);

/// The notes of the ordinary list, grouped by everything one can filter by,
/// so any filter can say how many notes it would show.
class NoteCounts {
  const NoteCounts(this._groups);
  final List<({String? folderId, bool favorite, List<String> tagIds, int count})> _groups;

  int count({String? folderId, bool favorite = false, Iterable<String> tagIds = const []}) => _groups
      .where((g) => folderId == null || g.folderId == folderId)
      .where((g) => !favorite || g.favorite)
      .where((g) => hasAnyTag(g.tagIds, tagIds))
      .fold(0, (n, g) => n + g.count);
}

abstract interface class NoteRepository {
  /// Live list of note *previews* (see [Note.isPreview]): cheap to load and
  /// keep in memory even with thousands of long notes.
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
    NoteKind kind = NoteKind.rich,
    String? codeLanguage,
    String? sourceCaptureId,
  });
  Future<void> save(Note note);

  /// Locks, hides or unlocks a note. Its text, history and attachments are
  /// encrypted (or restored) in place. The private space must be open.
  Future<void> setLock(String id, LockLevel level);

  /// The same for every note in a folder, and for notes added to it later.
  Future<void> setFolderLock(String folderId, LockLevel level);

  /// Moves one note between two neighbours of the custom order (null = the
  /// edge of the list). Touches a single row in the common case. [from] is
  /// the sort the user was looking at: anything but custom is first frozen as
  /// the starting custom order, so only the dragged note changes place.
  Future<void> moveBetween(String id, {String? above, String? below, NoteSort from = NoteSort.custom});
  Stream<List<Note>> watchByIds(List<String> ids);
  Future<List<Note>> byCapture(String captureId);
  Future<void> setPinned(String id, bool value);
  Future<void> setFavorite(String id, bool value);
  Future<void> setArchived(String id, bool value);

  /// When to be reminded of it; null = not at all.
  Future<void> setReminder(String id, DateTime? at);
  Stream<List<Note>> watchReminders();
  Future<void> trash(String id);
  Future<void> restore(String id);
  Future<void> deleteForever(String id);
  Future<int> emptyTrash();
  Future<List<NoteRevision>> revisions(String noteId);

  /// Saves the current content as a history entry right now (before a
  /// destructive edit such as an AI rewrite).
  Future<void> snapshot(String noteId);
  Future<List<Note>> byIds(List<String> ids);
  Stream<int> watchCount();
  Stream<NoteCounts> watchCounts();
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
    TaskKind kind = TaskKind.task,
    Urgency urgency = Urgency.auto,
    DateTime? remindAt,
    bool isDeadline = false,
    String? whenPhrase,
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
  Stream<List<TaskItem>> watchByIds(List<String> ids);
  Future<List<TaskItem>> byCapture(String captureId);

  /// Persists a manual drag order for top-level tasks.
  /// Manual order within a list (top-level tasks) or a parent (subtasks).
  Future<void> moveBetween(String id, {String? above, String? below});
}

abstract interface class OrganizationRepository {
  Stream<List<Folder>> watchFolders();
  Stream<List<Tag>> watchTags();
  Future<List<Folder>> folders();
  Future<List<Tag>> tags();
  Future<Folder> createFolder(String name, int color, {String icon = 'folder', FolderKind kind = FolderKind.both});
  Future<void> saveFolder(Folder folder);
  Future<void> deleteFolder(String id);
  Future<void> moveFolder(String id, {String? above, String? below});
  Future<void> moveTag(String id, {String? above, String? below});
  Future<Tag> createTag(String name, int color);
  Future<Tag> ensureTag(String name);
  Future<void> renameTag(String id, String name, int color);
  Future<void> deleteTag(String id);

  /// Live usage counts for the Folders & Tags page, keyed by id.
  Stream<Map<String, ({int notes, int tasks})>> watchFolderUsage();
  Stream<Map<String, ({int notes, int tasks})>> watchTagUsage();
}

/// The file is on another device or in the cloud and can't be had right now.
class FileElsewhere implements Exception {
  const FileElsewhere();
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

  /// Where the file can be read. Files of locked notes are first decrypted
  /// into a folder that is emptied when the private space closes. A file
  /// that is only in the cloud is fetched; throws [FileElsewhere] when that
  /// isn't possible.
  Future<String> absolutePath(Attachment a);

  /// Makes sure every file of [ownerId] is on this device.
  Future<void> bringHere(AttachmentOwner owner, String ownerId);

  /// Encrypts (or restores) the stored files of one note.
  Future<void> setEncrypted(String noteId, {required bool encrypted});
  Future<void> attach(String id, AttachmentOwner owner, String? ownerId);
  Future<void> delete(String id);

  /// With the item they belong to.
  Future<void> deleteOf(AttachmentOwner owner, Iterable<String> ownerIds);

  /// Encrypts files whose note was locked on another device, and decrypts
  /// those whose note was opened there. Does nothing while the private space
  /// is closed.
  Future<void> matchLocks();

  /// Moves/resizes an attachment on the note canvas.
  Future<void> setLayout(String id, {required int x, required int y, required int w, required int h});

  /// Saves a whole canvas layout in one transaction (a move can shift
  /// several tiles; all of them change together or none does).
  Future<void> setLayouts(Map<String, ({int x, int y, int w, int h})> layout);
  Future<void> reorder(List<String> orderedIds);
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
    String? quality,
    bool clearQuality = false,
    bool clearError = false,
    bool incrementAttempts = false,
  });
  Future<List<VoiceCapture>> pending();
  Future<void> delete(String id);
}

class SearchHit {
  const SearchHit.note(Note this.note) : task = null, card = null;
  const SearchHit.task(TaskItem this.task) : note = null, card = null;
  const SearchHit.card(Flashcard this.card) : note = null, task = null;
  final Note? note;
  final TaskItem? task;
  final Flashcard? card;
}

abstract interface class SearchRepository {
  Future<List<SearchHit>> search(String query);
}
