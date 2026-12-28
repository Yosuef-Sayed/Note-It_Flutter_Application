import 'package:flutter/foundation.dart';

import 'local_date.dart';
import 'recurrence.dart';

export 'local_date.dart';
export 'note_table.dart';
export 'recurrence.dart';

enum NoteSource { manual, voice, import, ai }

enum NoteKind { rich, code }

enum Urgency { auto, urgent, notUrgent }

enum TaskKind { task, event }

/// How private a note or folder is.
enum LockLevel {
  open,

  /// Listed without its contents; opens after unlocking.
  locked,

  /// Not listed anywhere outside the private space.
  hidden;

  static LockLevel fromIndex(int? i) => (i != null && i >= 0 && i < values.length) ? values[i] : open;
}

enum TaskPriority {
  none,
  low,
  medium,
  high;

  static TaskPriority fromIndex(int? i) => (i != null && i >= 0 && i < values.length) ? values[i] : none;
}

@immutable
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.plainText,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
    this.tagIds = const [],
    this.tint = 0,
    this.isPinned = false,
    this.isFavorite = false,
    this.isArchived = false,
    this.source = NoteSource.manual,
    this.trashedAt,
    this.kind = NoteKind.rich,
    this.codeLanguage,
    this.fontSize,
    this.sortOrder = 0,
    this.sourceCaptureId,
    this.isPreview = false,
    this.cardStyle,
    this.cardColor,
    this.lock = LockLevel.open,
    this.isSealed = false,
    this.remindAt,
  });

  final String id;
  final String title;
  final NoteKind kind;

  /// True for list rows: [body] is empty and [plainText] is only an excerpt.
  /// Repositories never write those two fields back from a preview.
  final bool isPreview;

  /// Language id for code notes (e.g. 'python'); null = auto/plain.
  final String? codeLanguage;

  /// Per-note editor font size; null = app default.
  final double? fontSize;
  final int sortOrder;
  final String? sourceCaptureId;

  /// Card edge style id and custom colour; null = app default.
  final String? cardStyle;
  final int? cardColor;

  final LockLevel lock;

  /// The contents are encrypted: [title], [body] and [plainText] are empty
  /// until the note is unlocked.
  final bool isSealed;

  /// Local wall-clock time to be reminded of it.
  final DateTime? remindAt;

  bool get isLocked => lock != LockLevel.open;
  bool get isCode => kind == NoteKind.code;

  /// Rich text as a Quill Delta JSON string. Empty string = empty doc.
  final String body;

  /// Plain-text projection of [body] used for previews and search.
  final String plainText;
  final String? folderId;
  final List<String> tagIds;
  final int tint;
  final bool isPinned;
  final bool isFavorite;
  final bool isArchived;
  final NoteSource source;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// User-visible trash (restorable). Permanent deletes are sync tombstones
  /// handled by the data layer and never surface as entities.
  final DateTime? trashedAt;

  bool get isTrashed => trashedAt != null;
  bool get isEmpty => !isSealed && title.trim().isEmpty && plainText.trim().isEmpty;

  Note copyWith({
    String? title,
    String? body,
    String? plainText,
    String? folderId,
    bool clearFolder = false,
    List<String>? tagIds,
    int? tint,
    bool? isPinned,
    bool? isFavorite,
    bool? isArchived,
    NoteSource? source,
    DateTime? updatedAt,
    DateTime? trashedAt,
    bool restore = false,
    NoteKind? kind,
    String? codeLanguage,
    double? fontSize,
    bool clearFontSize = false,
    int? sortOrder,
    String? cardStyle,
    bool clearCardStyle = false,
    int? cardColor,
    bool clearCardColor = false,
    LockLevel? lock,
    bool? isSealed,
  }) => Note(
    id: id,
    kind: kind ?? this.kind,
    codeLanguage: codeLanguage ?? this.codeLanguage,
    fontSize: clearFontSize ? null : (fontSize ?? this.fontSize),
    sortOrder: sortOrder ?? this.sortOrder,
    sourceCaptureId: sourceCaptureId,
    isPreview: isPreview,
    cardStyle: clearCardStyle ? null : (cardStyle ?? this.cardStyle),
    cardColor: clearCardColor ? null : (cardColor ?? this.cardColor),
    lock: lock ?? this.lock,
    isSealed: isSealed ?? this.isSealed,
    remindAt: remindAt,
    title: title ?? this.title,
    body: body ?? this.body,
    plainText: plainText ?? this.plainText,
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    tagIds: tagIds ?? this.tagIds,
    tint: tint ?? this.tint,
    isPinned: isPinned ?? this.isPinned,
    isFavorite: isFavorite ?? this.isFavorite,
    isArchived: isArchived ?? this.isArchived,
    source: source ?? this.source,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    trashedAt: restore ? null : (trashedAt ?? this.trashedAt),
  );
}

@immutable
class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.notes = '',
    this.priority = TaskPriority.none,
    this.dueDate,
    this.dueMinute,
    this.reminderMinutesBefore,
    this.isDone = false,
    this.completedAt,
    this.folderId,
    this.tagIds = const [],
    this.parentId,
    this.sortOrder = 0,
    this.recurrence,
    this.plannedFor,
    this.sourceCaptureId,
    this.trashedAt,
    this.urgency = Urgency.auto,
    this.kind = TaskKind.task,
    this.remindAt,
    this.isDeadline = false,
    this.whenPhrase,
  });

  final String id;
  final String title;
  final String notes;

  /// Eisenhower urgency override; [Urgency.auto] derives it from the due date.
  final Urgency urgency;
  final TaskPriority priority;

  /// Floating due date. For recurring tasks this is unused; the rule's
  /// occurrences are the due dates.
  final LocalDate? dueDate;

  /// Optional wall-clock minute of day (0..1439) for due time.
  final int? dueMinute;

  /// Reminder offset before due time; null = no reminder.
  final int? reminderMinutesBefore;
  final bool isDone;
  final DateTime? completedAt;
  final String? folderId;
  final List<String> tagIds;
  final String? parentId;
  final int sortOrder;
  final RecurrenceRule? recurrence;

  /// "Plan for day" - puts a task on a daily list without a hard deadline.
  final LocalDate? plannedFor;
  final String? sourceCaptureId;
  final TaskKind kind;

  /// Local wall-clock time of a reminder that has its own moment, apart from
  /// the due date. Takes the place of [reminderMinutesBefore].
  final DateTime? remindAt;

  /// "By Friday" rather than "on Friday".
  final bool isDeadline;

  /// The words the date was understood from.
  final String? whenPhrase;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? trashedAt;

  bool get isEvent => kind == TaskKind.event;
  bool get isTrashed => trashedAt != null;
  bool get isRecurring => recurrence != null;
  bool get isSubtask => parentId != null;

  /// [reminderMinutesBefore] value for "never remind me", as opposed to null:
  /// nothing chosen, so automatic reminders may apply.
  static const noReminder = -1;

  bool get hasReminder => remindAt != null || ((reminderMinutesBefore ?? noReminder) >= 0 && dueDate != null);

  /// Local due DateTime (end of day when no time is set).
  DateTime? get dueDateTime {
    final d = dueDate;
    if (d == null) return null;
    return d.atMinute(dueMinute ?? (23 * 60 + 59));
  }

  /// An event whose day has gone by. It is over, not late.
  bool isPastEvent(LocalDate today) => isEvent && !isRecurring && dueDate != null && dueDate!.isBefore(today);

  bool isOverdue(DateTime now) {
    if (isDone || isRecurring || isEvent) return false;
    final due = dueDateTime;
    return due != null && due.isBefore(now);
  }

  TaskItem copyWith({
    String? title,
    String? notes,
    TaskPriority? priority,
    LocalDate? dueDate,
    bool clearDue = false,
    int? dueMinute,
    bool clearDueMinute = false,
    int? reminderMinutesBefore,
    bool clearReminder = false,
    bool? isDone,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? folderId,
    bool clearFolder = false,
    List<String>? tagIds,
    String? parentId,
    int? sortOrder,
    RecurrenceRule? recurrence,
    bool clearRecurrence = false,
    LocalDate? plannedFor,
    bool clearPlanned = false,
    DateTime? updatedAt,
    DateTime? trashedAt,
    bool restore = false,
    Urgency? urgency,
    TaskKind? kind,
    DateTime? remindAt,
    bool clearRemindAt = false,
    bool? isDeadline,
    String? whenPhrase,
    bool clearWhenPhrase = false,
  }) => TaskItem(
    id: id,
    urgency: urgency ?? this.urgency,
    kind: kind ?? this.kind,
    remindAt: clearRemindAt ? null : (remindAt ?? this.remindAt),
    isDeadline: clearDue ? false : (isDeadline ?? this.isDeadline),
    whenPhrase: (clearDue || clearWhenPhrase) ? null : (whenPhrase ?? this.whenPhrase),
    title: title ?? this.title,
    notes: notes ?? this.notes,
    priority: priority ?? this.priority,
    dueDate: clearDue ? null : (dueDate ?? this.dueDate),
    dueMinute: (clearDue || clearDueMinute) ? null : (dueMinute ?? this.dueMinute),
    reminderMinutesBefore: clearReminder ? null : (reminderMinutesBefore ?? this.reminderMinutesBefore),
    isDone: isDone ?? this.isDone,
    completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    tagIds: tagIds ?? this.tagIds,
    parentId: parentId ?? this.parentId,
    sortOrder: sortOrder ?? this.sortOrder,
    recurrence: clearRecurrence ? null : (recurrence ?? this.recurrence),
    plannedFor: clearPlanned ? null : (plannedFor ?? this.plannedFor),
    sourceCaptureId: sourceCaptureId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    trashedAt: restore ? null : (trashedAt ?? this.trashedAt),
  );
}

/// A completion record for one occurrence of a recurring task.
@immutable
class OccurrenceCompletion {
  const OccurrenceCompletion({required this.id, required this.taskId, required this.date, required this.completedAt});
  final String id;
  final String taskId;
  final LocalDate date;
  final DateTime completedAt;
}

enum FolderKind { notes, tasks, both }

@immutable
class Folder {
  const Folder({
    required this.id,
    required this.name,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.icon = 'folder',
    this.kind = FolderKind.both,
    this.sortOrder = 0,
    this.lock = LockLevel.open,
  });

  final String id;
  final String name;
  final int color;
  final String icon;
  final FolderKind kind;
  final int sortOrder;
  final LockLevel lock;
  final DateTime createdAt;
  final DateTime updatedAt;

  Folder copyWith({
    String? name,
    int? color,
    String? icon,
    FolderKind? kind,
    int? sortOrder,
    LockLevel? lock,
    DateTime? updatedAt,
  }) => Folder(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    icon: icon ?? this.icon,
    kind: kind ?? this.kind,
    sortOrder: sortOrder ?? this.sortOrder,
    lock: lock ?? this.lock,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

@immutable
class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
  });
  final String id;
  final String name;
  final int color;
  final DateTime createdAt;
  final DateTime updatedAt;
}

enum AttachmentOwner { note, task, none, card }

@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.sha256,
    required this.relativePath,
    required this.createdAt,
    this.ownerType = AttachmentOwner.none,
    this.ownerId,
    this.gridX,
    this.gridY,
    this.gridW = 2,
    this.gridH = 2,
    this.sortOrder = 0,
    this.isEncrypted = false,
  });

  /// The stored file is encrypted: it belongs to a locked note.
  final bool isEncrypted;

  /// Placement on the note's attachment canvas (null = auto-placed).
  final int? gridX;
  final int? gridY;
  final int gridW;
  final int gridH;
  final int sortOrder;

  final String id;

  /// Original file name, preserved exactly for export/share.
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String sha256;

  /// Path relative to the app's private attachment directory. Never absolute,
  /// so a backup can be restored on another device.
  final String relativePath;

  /// False for a file that so far is only on another device or in the cloud.
  bool get isHere => relativePath.isNotEmpty;
  final AttachmentOwner ownerType;
  final String? ownerId;
  final DateTime createdAt;

  Attachment copyWith({String? fileName}) => Attachment(
    id: id,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType,
    sizeBytes: sizeBytes,
    sha256: sha256,
    relativePath: relativePath,
    ownerType: ownerType,
    ownerId: ownerId,
    createdAt: createdAt,
    gridX: gridX,
    gridY: gridY,
    gridW: gridW,
    gridH: gridH,
    sortOrder: sortOrder,
    isEncrypted: isEncrypted,
  );

  bool get isImage => mimeType.startsWith('image/');
  bool get isAudio => mimeType.startsWith('audio/');
  bool get isVideo => mimeType.startsWith('video/');
  bool get isPdf => mimeType == 'application/pdf';
  bool get isText => mimeType.startsWith('text/') || mimeType == 'application/json' || mimeType == 'application/xml';
}

/// State machine of a voice capture through the offline AI pipeline.
/// Persisted so a capture survives app termination at any step.
enum CaptureStatus {
  recording,
  recorded,
  transcribing,
  transcribed,
  analyzing,
  completed,
  needsModel,
  failed,

  /// Transcribed; waiting for the user to review/edit before analysis.
  awaitingReview;

  bool get isTerminal => this == completed || this == failed || this == needsModel || this == awaitingReview;
  bool get isWorking => this == transcribing || this == analyzing;
}

@immutable
class VoiceCapture {
  const VoiceCapture({
    required this.id,
    required this.audioPath,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.durationMs = 0,
    this.transcript,
    this.language,
    this.resultJson,
    this.error,
    this.attempts = 0,
    this.originalTranscript,
    this.quality,
  });

  final String id;

  /// The transcript exactly as whisper produced it (kept for review).
  final String? originalTranscript;

  /// Why the transcript can't be used ([TranscriptProblem] name), 'doubtful'
  /// when it should be read before it is trusted, null when it is fine.
  final String? quality;

  /// Relative path within the recordings directory.
  final String audioPath;
  final CaptureStatus status;
  final int durationMs;
  final String? transcript;
  final String? language;

  /// Validated organizer output plus ids of created entries.
  final String? resultJson;
  final String? error;
  final int attempts;
  final DateTime createdAt;
  final DateTime updatedAt;
}
