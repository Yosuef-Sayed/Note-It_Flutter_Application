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
}

@DataClassName('TagRow')
class Tags extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get color => integer()();
}

@DataClassName('NoteRow')
@TableIndex(name: 'idx_notes_list', columns: {#deletedAt, #isArchived, #isPinned, #updatedAt})
@TableIndex(name: 'idx_notes_folder', columns: {#folderId})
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
