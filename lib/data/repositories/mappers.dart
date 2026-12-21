import 'dart:convert';

import '../../domain/entities/entities.dart';
import '../database/app_database.dart';

List<String> decodeIds(String raw) {
  try {
    final v = jsonDecode(raw);
    if (v is List) return v.whereType<String>().toList(growable: false);
  } catch (_) {}
  return const [];
}

String encodeIds(List<String> ids) => jsonEncode(ids.toSet().toList());

extension NoteRowX on NoteRow {
  Note toEntity() => Note(
    id: id,
    title: title,
    body: body,
    plainText: plainText,
    folderId: folderId,
    tagIds: decodeIds(tagIds),
    tint: tint,
    isPinned: isPinned,
    isFavorite: isFavorite,
    isArchived: isArchived,
    source: NoteSource.values[source.clamp(0, NoteSource.values.length - 1)],
    createdAt: createdAt,
    updatedAt: updatedAt,
    trashedAt: trashedAt,
    kind: NoteKind.values[kind.clamp(0, NoteKind.values.length - 1)],
    codeLanguage: codeLanguage,
    fontSize: fontSize,
    sortOrder: sortOrder,
    sourceCaptureId: sourceCaptureId,
  );
}

extension TaskRowX on TaskRow {
  TaskItem toEntity() => TaskItem(
    id: id,
    title: title,
    notes: notes,
    priority: TaskPriority.fromIndex(priority),
    dueDate: LocalDate.tryParse(dueDate),
    dueMinute: dueMinute,
    reminderMinutesBefore: reminderMinutesBefore,
    isDone: isDone,
    completedAt: completedAt,
    folderId: folderId,
    tagIds: decodeIds(tagIds),
    parentId: parentId,
    sortOrder: sortOrder,
    recurrence: RecurrenceRule.tryDecode(recurrence),
    plannedFor: LocalDate.tryParse(plannedFor),
    sourceCaptureId: sourceCaptureId,
    createdAt: createdAt,
    updatedAt: updatedAt,
    trashedAt: trashedAt,
    urgency: Urgency.values[urgency.clamp(0, Urgency.values.length - 1)],
  );
}

extension FolderRowX on FolderRow {
  Folder toEntity() => Folder(
    id: id,
    name: name,
    color: color,
    icon: icon,
    kind: FolderKind.values[kind.clamp(0, FolderKind.values.length - 1)],
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

extension TagRowX on TagRow {
  Tag toEntity() => Tag(id: id, name: name, color: color, createdAt: createdAt, updatedAt: updatedAt);
}

extension AttachmentRowX on AttachmentRow {
  Attachment toEntity() => Attachment(
    id: id,
    fileName: fileName,
    mimeType: mimeType,
    sizeBytes: sizeBytes,
    sha256: sha256,
    relativePath: relativePath,
    ownerType: AttachmentOwner.values[ownerType.clamp(0, AttachmentOwner.values.length - 1)],
    ownerId: ownerId,
    createdAt: createdAt,
    gridX: gridX,
    gridY: gridY,
    gridW: gridW,
    gridH: gridH,
    sortOrder: sortOrder,
  );
}

extension CaptureRowX on CaptureRow {
  VoiceCapture toEntity() => VoiceCapture(
    id: id,
    audioPath: audioPath,
    status: CaptureStatus.values[status.clamp(0, CaptureStatus.values.length - 1)],
    durationMs: durationMs,
    transcript: transcript,
    language: language,
    resultJson: resultJson,
    error: error,
    attempts: attempts,
    originalTranscript: originalTranscript,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
