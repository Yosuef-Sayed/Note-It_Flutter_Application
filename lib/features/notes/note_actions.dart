import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../organization/pickers.dart';
import 'export/export_files.dart';
import 'note_export.dart';

/// Long-press / overflow actions shared by the notes list and editor.
abstract final class NoteActions {
  static NoteRepository get _repo => sl<NoteRepository>();

  static Future<void> sheet(Note note, {bool fromEditor = false}) => Dialogs.sheet(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TintRow(note: note),
          SheetAction(
            icon: note.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
            label: note.isPinned ? 'unpin'.tr : 'pin'.tr,
            onTap: () {
              Get.back();
              _repo.setPinned(note.id, !note.isPinned);
            },
          ),
          SheetAction(
            icon: note.isFavorite ? Icons.star_outline_rounded : Icons.star_rounded,
            label: note.isFavorite ? 'unfavorite'.tr : 'favorite'.tr,
            onTap: () {
              Get.back();
              _repo.setFavorite(note.id, !note.isFavorite);
            },
          ),
          SheetAction(
            icon: Icons.drive_file_move_outline,
            label: 'move_to_folder'.tr,
            onTap: () async {
              Get.back();
              final picked = await FolderPicker.show(current: note.folderId);
              if (picked == null) return;
              final fresh = await _repo.getNote(note.id);
              if (fresh == null) return;
              await _repo.save(picked.isEmpty ? fresh.copyWith(clearFolder: true) : fresh.copyWith(folderId: picked));
            },
          ),
          SheetAction(
            icon: Icons.sell_outlined,
            label: 'add_tags'.tr,
            onTap: () async {
              Get.back();
              final picked = await TagPicker.show(selected: note.tagIds);
              if (picked == null) return;
              final fresh = await _repo.getNote(note.id);
              if (fresh != null) await _repo.save(fresh.copyWith(tagIds: picked));
            },
          ),
          SheetAction(
            icon: Icons.ios_share_rounded,
            label: 'export_note'.tr,
            onTap: () {
              Get.back();
              exportNote(note);
            },
          ),
          SheetAction(
            icon: note.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
            label: note.isArchived ? 'unarchive'.tr : 'archive'.tr,
            onTap: () {
              Get.back();
              _repo.setArchived(note.id, !note.isArchived);
              if (fromEditor) Get.back();
            },
          ),
          SheetAction(
            icon: Icons.delete_outline_rounded,
            label: 'trash'.tr,
            danger: true,
            onTap: () {
              Get.back();
              _repo.trash(note.id);
              if (fromEditor) Get.back();
              Toast.show('moved_to_trash'.tr, actionLabel: 'undo'.tr, onAction: () => _repo.restore(note.id));
            },
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );
}

class _TintRow extends StatelessWidget {
  const _TintRow({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('note_color'.tr, style: context.text.labelMedium),
          const SizedBox(height: Gap.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < AppColors.noteTints.length; i++)
                Semantics(
                  button: true,
                  selected: note.tint == i,
                  label: '${'note_color'.tr} ${i + 1}',
                  child: GestureDetector(
                    onTap: () async {
                      Get.back();
                      final fresh = await sl<NoteRepository>().getNote(note.id);
                      if (fresh != null) await sl<NoteRepository>().save(fresh.copyWith(tint: i));
                    },
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: i == 0 ? t.raised : t.noteTint(i),
                        shape: BoxShape.circle,
                        border: Border.all(color: note.tint == i ? t.accent : t.line, width: note.tint == i ? 2.5 : 1),
                      ),
                      child: i == 0 ? Icon(Icons.format_color_reset_outlined, size: 16, color: t.inkFaint) : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Choose a format, then hand the file to the system share sheet (save to
/// Files/Drive, email, another app…). Nothing is uploaded by Note It!.
Future<void> exportNote(Note note) async {
  if (note.isCode) return _shareExport(note, (full) => NoteExporter.writeSource(full, sl<FileStorage>()));
  final f = await Dialogs.sheet<NoteExportFormat>(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text('export_note'.tr, style: context.text.titleLarge),
            subtitle: Text('export_note_desc'.tr),
          ),
          for (final (fmt, icon, label) in [
            (NoteExportFormat.pdf, Icons.picture_as_pdf_outlined, 'export_pdf'.tr),
            (NoteExportFormat.docx, Icons.description_outlined, 'export_docx'.tr),
            (NoteExportFormat.md, Icons.tag_rounded, 'export_md'.tr),
            (NoteExportFormat.txt, Icons.notes_rounded, 'export_txt'.tr),
          ])
            SheetAction(
              icon: icon,
              label: label,
              onTap: () => Get.back(result: fmt),
            ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );
  if (f == null) return;
  await _shareExport(note, (full) async {
    final repo = sl<AttachmentRepository>();
    final files = await ExportFile.prepare(
      await repo.watchFor(AttachmentOwner.note, full.id).first,
      repo.absolutePath,
      withImages: f == NoteExportFormat.pdf || f == NoteExportFormat.docx,
    );
    return NoteExporter.write(full, f, sl<FileStorage>(), files: files);
  });
}

Future<void> _shareExport(Note note, Future<File> Function(Note full) write) async {
  try {
    // List cards hold only an excerpt; export the complete note.
    final full = await sl<NoteRepository>().getNote(note.id);
    if (full == null) return;
    final file = await write(full);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: note.title));
  } catch (_) {
    Toast.error('export_failed'.tr);
  }
}
