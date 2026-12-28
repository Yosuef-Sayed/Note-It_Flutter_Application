import 'package:drift/drift.dart';

/// Columns shared by every row that participates in cloud sync.
///
/// * `id` is a client-generated UUID v4, so rows created offline on several
///   devices never collide and pushes are idempotent.
/// * `rev` is the server revision last seen for this row (0 = never synced).
/// * `deletedAt` is a tombstone; rows are hard-deleted only after the delete
///   has been confirmed by the server (or immediately if sync is off).
mixin SyncColumns on Table {
  TextColumn get id => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get rev => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('FolderRow')
class Folders extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get color => integer()();
  TextColumn get icon => text().withDefault(const Constant('folder'))();
  IntColumn get kind => integer().withDefault(const Constant(2))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  // v3
  /// 0 = open, 1 = locked, 2 = locked and hidden. Notes inside follow it.
  IntColumn get lock => integer().withDefault(const Constant(0))();
}

@DataClassName('TagRow')
class Tags extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get color => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('NoteRow')
@TableIndex(name: 'idx_notes_list', columns: {#deletedAt, #isArchived, #isPinned, #updatedAt})
@TableIndex(name: 'idx_notes_folder', columns: {#folderId})
@TableIndex(name: 'idx_notes_remind', columns: {#remindAt})
class Notes extends Table with SyncColumns {
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get plainText => text().withDefault(const Constant(''))();
  TextColumn get folderId => text().nullable()();

  /// JSON array of tag ids (kept on the row so sync stays row-level).
  TextColumn get tagIds => text().withDefault(const Constant('[]'))();
  IntColumn get tint => integer().withDefault(const Constant(0))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get source => integer().withDefault(const Constant(0))();
  DateTimeColumn get trashedAt => dateTime().nullable()();

  // v2
  /// 0 = rich text, 1 = code.
  IntColumn get kind => integer().withDefault(const Constant(0))();
  TextColumn get codeLanguage => text().nullable()();

  /// Per-note editor font size (null = app default).
  RealColumn get fontSize => real().nullable()();

  /// Manual (drag) order; lower first. 0 = never reordered.
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get sourceCaptureId => text().nullable()();

  // v3
  /// Card edge style and colour chosen for this note; null = app default.
  TextColumn get cardStyle => text().nullable()();
  IntColumn get cardColor => integer().nullable()();

  /// 0 = open, 1 = locked, 2 = locked and hidden.
  IntColumn get lock => integer().withDefault(const Constant(0))();

  /// Encrypted title, body and text of a locked note. While this is set,
  /// those three columns are empty.
  TextColumn get cipher => text().nullable()();

  // v4
  /// Floating yyyy-MM-ddTHH:mm at which to be reminded of the note.
  TextColumn get remindAt => text().nullable()();
}

/// Local-only edit history (not synced): snapshots taken when a note is
/// edited after a quiet period.
@DataClassName('NoteRevisionRow')
@TableIndex(name: 'idx_rev_note', columns: {#noteId, #createdAt})
class NoteRevisions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get noteId => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get plainText => text()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('TaskRow')
@TableIndex(name: 'idx_tasks_due', columns: {#deletedAt, #isDone, #dueDate})
@TableIndex(name: 'idx_tasks_parent', columns: {#parentId})
@TableIndex(name: 'idx_tasks_planned', columns: {#plannedFor})
class Tasks extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get priority => integer().withDefault(const Constant(0))();

  /// Floating date key yyyy-MM-dd (sortable as text).
  TextColumn get dueDate => text().nullable()();
  IntColumn get dueMinute => integer().nullable()();
  IntColumn get reminderMinutesBefore => integer().nullable()();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get folderId => text().nullable()();
  TextColumn get tagIds => text().withDefault(const Constant('[]'))();
  TextColumn get parentId => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// Encoded [RecurrenceRule] JSON, null for one-off tasks.
  TextColumn get recurrence => text().nullable()();
  TextColumn get plannedFor => text().nullable()();
  TextColumn get sourceCaptureId => text().nullable()();
  DateTimeColumn get trashedAt => dateTime().nullable()();

  // v2: Eisenhower urgency override (0 = derive from due date, 1 = urgent, 2 = not urgent).
  IntColumn get urgency => integer().withDefault(const Constant(0))();

  // v3
  /// 0 = task, 1 = event (takes place at its date; nothing to tick off).
  IntColumn get kind => integer().withDefault(const Constant(0))();

  /// Floating yyyy-MM-ddTHH:mm of a reminder asked for at its own time,
  /// apart from the due date ("due Thursday, remind me tomorrow at 8").
  TextColumn get remindAt => text().nullable()();

  /// The date is the latest day ("by Friday"), not the day itself.
  BoolColumn get isDeadline => boolean().withDefault(const Constant(false))();

  /// The person's own words for the date, e.g. "بعد ٣ أيام".
  TextColumn get whenPhrase => text().nullable()();
}

@DataClassName('CompletionRow')
@TableIndex(name: 'idx_completion_task_date', columns: {#taskId, #occurrenceDate}, unique: true)
class TaskCompletions extends Table with SyncColumns {
  TextColumn get taskId => text()();
  TextColumn get occurrenceDate => text()();
  DateTimeColumn get completedAt => dateTime()();
}

@DataClassName('AttachmentRow')
@TableIndex(name: 'idx_attach_owner', columns: {#ownerType, #ownerId})
class Attachments extends Table with SyncColumns {
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get sha256 => text()();
  TextColumn get relativePath => text()();
  IntColumn get ownerType => integer().withDefault(const Constant(2))();
  TextColumn get ownerId => text().nullable()();

  /// Cloud object key once uploaded via paid media sync.
  TextColumn get remoteKey => text().nullable()();

  // v2: position on the note's attachment canvas (grid cells).
  IntColumn get gridX => integer().nullable()();
  IntColumn get gridY => integer().nullable()();
  IntColumn get gridW => integer().withDefault(const Constant(2))();
  IntColumn get gridH => integer().withDefault(const Constant(2))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  // v3: the stored file is encrypted (it belongs to a locked note).
  BoolColumn get isEncrypted => boolean().withDefault(const Constant(false))();
}

/// The persistent, resumable voice-capture processing queue.
@DataClassName('CaptureRow')
@TableIndex(name: 'idx_capture_status', columns: {#status})
class Captures extends Table {
  TextColumn get id => text()();
  TextColumn get audioPath => text()();
  IntColumn get status => integer()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  TextColumn get transcript => text().nullable()();
  TextColumn get language => text().nullable()();
  TextColumn get resultJson => text().nullable()();
  TextColumn get error => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  // v2: the untouched transcript (the user may edit `transcript`).
  TextColumn get originalTranscript => text().nullable()();

  // v3: why a transcript can't be used, or "doubtful" (see TranscriptGate).
  TextColumn get quality => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Outbox for cloud sync. One row per (entity, id); repeated edits coalesce
/// into the same row, and the payload is read fresh at push time.
@DataClassName('OutboxRow')
@TableIndex(name: 'idx_outbox_entity', columns: {#entity, #entityId}, unique: true)
class SyncOutbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  DateTimeColumn get enqueuedAt => dateTime()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
}

/// Every notification we schedule, so they can be rebuilt after reboot,
/// timezone change, permission grant or restore.
@DataClassName('ScheduledNotificationRow')
class ScheduledNotifications extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  TextColumn get entityId => text().nullable()();
  DateTimeColumn get fireAt => dateTime()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get payload => text().nullable()();
}

@DataClassName('ModelInstallRow')
class ModelInstalls extends Table {
  TextColumn get modelId => text()();
  TextColumn get status => text()();
  TextColumn get fileName => text()();
  IntColumn get bytes => integer().withDefault(const Constant(0))();
  TextColumn get taskId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {modelId};
}

@DataClassName('KvRow')
class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

// ------------------------------------------------------------------ v2 tables

@DataClassName('DeckRow')
class Decks extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get color => integer()();
  TextColumn get icon => text().withDefault(const Constant('style'))();
  TextColumn get folderId => text().nullable()();
  TextColumn get tagIds => text().withDefault(const Constant('[]'))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get newPerDay => integer().withDefault(const Constant(20))();
}

/// A flashcard and its FSRS scheduling state.
@DataClassName('CardRow')
@TableIndex(name: 'idx_cards_deck', columns: {#deckId, #sortOrder})
@TableIndex(name: 'idx_cards_due', columns: {#deletedAt, #isSuspended, #due})
class Cards extends Table with SyncColumns {
  TextColumn get deckId => text()();
  TextColumn get front => text()();
  TextColumn get back => text()();
  TextColumn get tagIds => text().withDefault(const Constant('[]'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isSuspended => boolean().withDefault(const Constant(false))();

  /// FSRS: 1 learning, 2 review, 3 relearning. New = never reviewed.
  IntColumn get fsrsState => integer().withDefault(const Constant(1))();
  IntColumn get step => integer().nullable()();
  RealColumn get stability => real().nullable()();
  RealColumn get difficulty => real().nullable()();
  DateTimeColumn get due => dateTime()();
  DateTimeColumn get lastReview => dateTime().nullable()();
  IntColumn get reps => integer().withDefault(const Constant(0))();
  IntColumn get lapses => integer().withDefault(const Constant(0))();
  IntColumn get correct => integer().withDefault(const Constant(0))();
  IntColumn get incorrect => integer().withDefault(const Constant(0))();
}

@DataClassName('CardReviewRow')
@TableIndex(name: 'idx_reviews_card', columns: {#cardId, #reviewedAt})
class CardReviews extends Table with SyncColumns {
  TextColumn get cardId => text()();
  TextColumn get deckId => text()();
  IntColumn get rating => integer()();
  IntColumn get stateBefore => integer()();
  DateTimeColumn get reviewedAt => dateTime()();
  DateTimeColumn get dueAfter => dateTime()();
  IntColumn get durationMs => integer().nullable()();
}

/// Device-local alarms (scheduled natively).
@DataClassName('AlarmRow')
class Alarms extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get label => text().withDefault(const Constant(''))();
  IntColumn get minute => integer()();

  /// JSON list of ISO weekdays; empty = one-shot.
  TextColumn get weekdays => text().withDefault(const Constant('[]'))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get sound => text().withDefault(const Constant('dawn'))();
  BoolColumn get vibrate => boolean().withDefault(const Constant(true))();
  IntColumn get snoozeMinutes => integer().withDefault(const Constant(10))();
  BoolColumn get gradualVolume => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('PomodoroSessionRow')
@TableIndex(name: 'idx_pomodoro_started', columns: {#startedAt})
class PomodoroSessions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 0 focus, 1 short break, 2 long break.
  IntColumn get kind => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  IntColumn get plannedSeconds => integer()();
  IntColumn get actualSeconds => integer()();
  BoolColumn get completed => boolean()();
  TextColumn get taskId => text().nullable()();
}

@DataClassName('CounterRow')
class Counters extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get icon => text().withDefault(const Constant('touch_app'))();
  IntColumn get color => integer()();
  IntColumn get target => integer().nullable()();
  IntColumn get count => integer().withDefault(const Constant(0))();
  IntColumn get step => integer().withDefault(const Constant(1))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DataClassName('CounterEventRow')
@TableIndex(name: 'idx_counter_events', columns: {#counterId, #at})
class CounterEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get counterId => text()();
  IntColumn get delta => integer()();
  IntColumn get valueAfter => integer()();
  DateTimeColumn get at => dateTime()();
}

/// Personal bilingual glossary used to pin translations of names/terms.
@DataClassName('GlossaryRow')
class GlossaryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get arabic => text()();
  TextColumn get english => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
}
