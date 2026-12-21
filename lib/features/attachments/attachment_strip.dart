import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import 'attachment_preview.dart';

/// Horizontal strip of attachments for a note or task, with an add tile.
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({super.key, required this.owner, required this.ownerId});
  final AttachmentOwner owner;
  final String ownerId;

  /// Picks one or more files with the system picker and copies them into
  /// private storage. Files are never uploaded by this flow.
  static Future<int> pickAndAttach(AttachmentOwner owner, String? ownerId) async {
    final files = await FilePicker.pickFiles(dialogTitle: 'attach_file'.tr);
    if (files.isEmpty) return 0;
    final repo = sl<AttachmentRepository>();
    var count = 0;
    for (final f in files) {
      try {
        final path = await _localPath(f);
        await repo.importFile(path, fileName: f.name, owner: owner, ownerId: ownerId);
        count++;
      } on FileSystemException catch (e) {
        Toast.show(e.message.contains('large') ? 'file_too_large'.tr : 'something_wrong'.tr);
      }
    }
    if (count > 1) Toast.show('files_imported'.trWith({'count': count}));
    return count;
  }

  /// Some pickers hand back content URIs; stream those into a temp file.
  static Future<String> _localPath(PlatformFile f) async {
    final direct = f.path;
    if (direct != null && await File(direct).exists()) return direct;
    final tmp = await sl<FileStorage>().tempDir();
    final dest = p.join(tmp.path, '${DateTime.now().microsecondsSinceEpoch}_${FileStorage.sanitizeFileName(f.name)}');
    await f.xFile.saveTo(dest);
    return dest;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Attachment>>(
      stream: sl<AttachmentRepository>().watchFor(owner, ownerId),
      builder: (context, snap) {
        final items = snap.data ?? const <Attachment>[];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('attachments'.tr, style: context.text.labelMedium),
            const SizedBox(height: Gap.sm),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
                itemBuilder: (_, i) => i == items.length
                    ? _AddTile(onTap: () => pickAndAttach(owner, ownerId))
                    : AttachmentTile(attachment: items[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.md),
      child: Container(
        width: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: t.line, width: 1.4),
        ),
        child: Icon(Icons.add_rounded, color: t.inkSoft),
      ),
    );
  }
}

IconData iconForMime(String mime) {
  if (mime.startsWith('image/')) return Icons.image_outlined;
  if (mime.startsWith('audio/')) return Icons.graphic_eq_rounded;
  if (mime.startsWith('video/')) return Icons.movie_outlined;
  if (mime == 'application/pdf') return Icons.picture_as_pdf_outlined;
  if (mime.startsWith('text/') || mime.contains('json') || mime.contains('xml')) return Icons.description_outlined;
  if (mime.contains('zip') || mime.contains('compressed') || mime.contains('tar')) return Icons.folder_zip_outlined;
  if (mime.contains('sheet') || mime.contains('excel') || mime.contains('csv')) return Icons.table_chart_outlined;
  if (mime.contains('word') || mime.contains('document')) return Icons.article_outlined;
  return Icons.insert_drive_file_outlined;
}

class AttachmentTile extends StatelessWidget {
  const AttachmentTile({super.key, required this.attachment});
  final Attachment attachment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = attachment;
    return InkWell(
      onTap: () => AttachmentPreview.open(a),
      onLongPress: () => AttachmentActions.sheet(a),
      borderRadius: BorderRadius.circular(Radii.md),
      child: Container(
        width: 96,
        decoration: BoxDecoration(
          color: t.sunken,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: t.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: a.isImage
            ? FutureBuilder<String>(
                future: sl<AttachmentRepository>().absolutePath(a),
                builder: (_, s) => s.hasData
                    ? Image.file(
                        File(s.data!),
                        fit: BoxFit.cover,
                        cacheWidth: 240,
                        errorBuilder: (_, _, _) => _fileFace(context),
                      )
                    : const SizedBox.shrink(),
              )
            : _fileFace(context),
      ),
    );
  }

  Widget _fileFace(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Gap.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(iconForMime(attachment.mimeType), color: context.tokens.accent),
        const Spacer(),
        Text(
          attachment.fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.text.labelSmall?.copyWith(color: context.tokens.ink),
        ),
        Text(Fmt.bytes(attachment.sizeBytes), style: context.text.labelSmall),
      ],
    ),
  );
}

abstract final class AttachmentActions {
  static Future<void> openExternal(Attachment a) async {
    final path = await sl<AttachmentRepository>().absolutePath(a);
    final r = await OpenFilex.open(path, type: a.mimeType);
    if (r.type != ResultType.done) Toast.show(r.message.isEmpty ? 'file_no_preview'.tr : r.message);
  }

  static Future<void> share(Attachment a) async {
    final path = await sl<AttachmentRepository>().absolutePath(a);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: a.mimeType, name: a.fileName)],
        fileNameOverrides: [a.fileName],
      ),
    );
  }

  static Future<void> sheet(Attachment a) => Dialogs.sheet(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: Icon(iconForMime(a.mimeType)),
          title: Text(a.fileName, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text('${Fmt.bytes(a.sizeBytes)} · ${a.mimeType}'),
        ),
        const Divider(),
        SheetAction(
          icon: Icons.open_in_new_rounded,
          label: 'file_open_external'.tr,
          onTap: () {
            Get.back();
            openExternal(a);
          },
        ),
        SheetAction(
          icon: Icons.ios_share_rounded,
          label: 'share'.tr,
          onTap: () {
            Get.back();
            share(a);
          },
        ),
        SheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'delete'.tr,
          danger: true,
          onTap: () async {
            Get.back();
            if (await Dialogs.confirm(title: 'delete'.tr, message: 'delete_forever_confirm'.tr, destructive: true)) {
              await sl<AttachmentRepository>().delete(a.id);
            }
          },
        ),
        const SizedBox(height: Gap.md),
      ],
    ),
  );
}
