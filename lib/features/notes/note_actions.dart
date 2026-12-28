import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/errand.dart';
import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../organization/pickers.dart';
import '../privacy/unlock_panel.dart';
import '../shared/stores.dart';
import 'appearance_sheet.dart';
import 'export/export_files.dart';
import 'note_reminder.dart';
import 'note_export.dart';

/// Long-press / overflow actions shared by the notes list and editor.
abstract final class NoteActions {
  static NoteRepository get _repo => sl<NoteRepository>();

  /// Opens a note, asking for the lock first when it has one.
  static Future<void> open(Note note) async {
    if (note.isLocked && !await PrivacyGate.ensure()) return;
    await Get.toNamed(Routes.note, arguments: note.id);
  }

  /// Locks, hides or unlocks a note after opening the private space.
  static Future<void> setLock(Note note, LockLevel level, {bool fromEditor = false}) async {
    if (!await PrivacyGate.ensure()) return;
    final fresh = await _repo.getNote(note.id);
    if (fresh == null) return;
    final folder = Get.find<OrganizationStore>().folder(fresh.folderId);
    if (folder != null && folder.lock.index > level.index) return Toast.show('in_locked_folder'.tr);
    try {
      await _repo.setLock(note.id, level);
    } on FileElsewhere {
      return Toast.error('files_elsewhere_lock'.tr);
    }
    if (fromEditor) Get.back();
    final message = switch (level) {
      LockLevel.open => 'note_unlocked'.tr,
      LockLevel.locked => 'note_locked'.tr,
      LockLevel.hidden => 'note_hidden'.tr,
    };
    // The words are also in the recording they came from.
    final copy = level != LockLevel.open && fresh.sourceCaptureId != null ? '\n${'voice_copy_kept'.tr}' : '';
    Toast.show('$message$copy', icon: level == LockLevel.open ? Icons.lock_open_rounded : Icons.lock_rounded);
  }

  static Future<void> sheet(Note note, {bool fromEditor = false}) async {
    // What a locked note is called or filed under is private too.
    if (note.isLocked && !await PrivacyGate.ensure()) return;
    await _sheet(note, fromEditor: fromEditor);
  }

  static Future<void> _sheet(Note note, {required bool fromEditor}) => Dialogs.sheet(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetAction(
            icon: Icons.palette_outlined,
            label: 'appearance'.tr,
            onTap: () async {
              Get.back();
              await AppearanceSheet.show(note);
            },
          ),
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
              final target = Get.find<OrganizationStore>().folder(picked);
              if (target != null && target.lock != LockLevel.open && !await PrivacyGate.ensure()) return;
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
            icon: NoteReminder.isSet(note) ? Icons.notifications_active_rounded : Icons.notification_add_outlined,
            label: 'remind_me'.tr,
            trailing: NoteReminder.isSet(note) ? Text(NoteReminder.describe(note.remindAt!)) : null,
            onTap: () async {
              Get.back();
              final fresh = await _repo.getNote(note.id);
              if (fresh != null) await NoteReminder.choose(fresh);
            },
          ),
          for (final (level, icon, label) in [
            if (note.lock != LockLevel.locked)
              (
                LockLevel.locked,
                Icons.lock_outline_rounded,
                note.lock == LockLevel.hidden ? 'unhide_note'.tr : 'lock_note'.tr,
              ),
            if (note.lock != LockLevel.hidden) (LockLevel.hidden, Icons.visibility_off_outlined, 'hide_note'.tr),
            if (note.isLocked) (LockLevel.open, Icons.lock_open_rounded, 'unlock_note'.tr),
          ])
            SheetAction(
              icon: icon,
              label: label,
              onTap: () {
                Get.back();
                setLock(note, level, fromEditor: fromEditor);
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
            label: note.lock == LockLevel.hidden ? 'delete'.tr : 'trash'.tr,
            danger: true,
            onTap: () async {
              Get.back();
              if (note.lock == LockLevel.hidden) {
                // Listing it in Trash would give it away.
                if (!await Dialogs.confirm(
                  title: 'delete'.tr,
                  message: 'delete_private_body'.tr,
                  confirmLabel: 'delete'.tr,
                  destructive: true,
                )) {
                  return;
                }
                if (fromEditor) Get.back();
                return _repo.deleteForever(note.id);
              }
              await _repo.trash(note.id);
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

/// Choose a format, then hand the file to the system share sheet (save to
/// Files/Drive, email, another app…). Nothing is uploaded by Nauta.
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
          ListTile(
            leading: const Icon(Icons.move_to_inbox_outlined),
            title: Text('export_package'.tr, style: context.text.bodyLarge),
            subtitle: Text('export_package_desc'.tr),
            onTap: () => Get.back(result: NoteExportFormat.package),
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );
  if (f == null) return;
  final repo = sl<AttachmentRepository>();
  final attached = await repo.watchFor(AttachmentOwner.note, note.id).first;
  var files = <ExportFile>[];
  var separate = false;
  if (attached.isNotEmpty) {
    try {
      files = await Dialogs.during(
        ExportFile.prepare(attached, repo.absolutePath, withImages: f.showsPictures),
        'preparing'.tr,
      );
    } catch (_) {
      return Toast.error('export_failed'.tr);
    }
    // The app's own format always takes everything.
    if (files.isNotEmpty && f != NoteExportFormat.package) {
      final choice = await _howToExport(f, files);
      if (choice == null) return;
      separate = choice;
    }
  }
  await _shareExport(
    note,
    (full) => NoteExporter.write(full, f, sl<FileStorage>(), files: files, separate: separate),
    missing: attached.length - files.length,
  );
}

/// One document, or the document and the original files in a zip.
Future<bool?> _howToExport(NoteExportFormat f, List<ExportFile> files) {
  final one = NoteExporter.fitsInOne(f, files);
  final name = switch (f) {
    NoteExportFormat.pdf => 'PDF',
    NoteExportFormat.docx => 'Word',
    NoteExportFormat.md => 'Markdown',
    _ => 'TXT',
  };
  return Dialogs.sheet<bool>(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text('export_files_title'.tr, style: context.text.titleLarge),
            subtitle: Text('export_files_count'.trWith({'count': files.length})),
          ),
          ListTile(
            enabled: one,
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: Text('export_one'.tr),
            subtitle: Text(one ? 'export_one_${f.name}'.tr : 'export_one_too_big'.tr),
            onTap: () => Get.back(result: false),
          ),
          ListTile(
            leading: const Icon(Icons.folder_zip_outlined),
            title: Text('export_separate'.tr),
            subtitle: Text('export_separate_desc'.trWith({'format': name})),
            onTap: () => Get.back(result: true),
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );
}

Future<void> _shareExport(Note note, Future<File> Function(Note full) write, {int missing = 0}) async {
  File? file;
  try {
    // List cards hold only an excerpt; export the complete note.
    final full = await sl<NoteRepository>().getNote(note.id);
    if (full == null) return;
    file = await Dialogs.during(write(full), 'preparing'.tr);
    if (missing > 0) Toast.show('export_missing'.trWith({'count': missing}));
    await Errand.run(() => SharePlus.instance.share(ShareParams(files: [XFile(file!.path)], subject: note.title)));
  } catch (_) {
    Toast.error('export_failed'.tr);
  } finally {
    // The share sheet has made its own copy for the app that was chosen.
    try {
      await file?.delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
