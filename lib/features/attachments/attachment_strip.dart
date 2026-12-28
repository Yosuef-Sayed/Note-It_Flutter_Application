import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/utils/errand.dart';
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
  static Future<List<Attachment>> pickAndAttach(AttachmentOwner owner, String? ownerId) async {
    final files = await Errand.run(() => FilePicker.pickFiles(dialogTitle: 'attach_file'.tr));
    if (files.isEmpty) return const [];
    final repo = sl<AttachmentRepository>();
    final added = <Attachment>[];
    for (final f in files) {
      try {
        final path = await _localPath(f);
        added.add(
          await sl<FileStorage>().usePicked(
            path,
            (path) => repo.importFile(path, fileName: f.name, owner: owner, ownerId: ownerId),
          ),
        );
      } on FileSystemException catch (e) {
        Toast.show(e.message.contains('large') ? 'file_too_large'.tr : 'something_wrong'.tr);
      }
    }
    if (added.length > 1) Toast.show('files_imported'.trWith({'count': added.length}));
    return added;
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

/// A cloud for a file that is only on another device.
IconData iconForAttachment(Attachment a) => a.isHere ? iconForMime(a.mimeType) : Icons.cloud_download_outlined;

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

/// The picture itself, at the size it is shown. [otherwise] stands in for one
/// that can't be shown, or that is still only in the cloud: scrolling past
/// must not download anything.
class AttachmentImage extends StatelessWidget {
  const AttachmentImage(this.attachment, {super.key, required this.cacheWidth, required this.otherwise, this.waiting});
  final Attachment attachment;

  /// Full camera photos would take about 50 MB each.
  final int cacheWidth;
  final WidgetBuilder otherwise;
  final Widget? waiting;

  @override
  Widget build(BuildContext context) => !attachment.isHere
      ? otherwise(context)
      : FutureBuilder<String>(
          future: sl<AttachmentRepository>().absolutePath(attachment),
          builder: (context, s) => s.hasData
              ? Image.file(
                  File(s.data!),
                  fit: BoxFit.cover,
                  cacheWidth: cacheWidth,
                  errorBuilder: (context, _, _) => otherwise(context),
                )
              : s.hasError
              ? otherwise(context)
              : waiting ?? const SizedBox.shrink(),
        );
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
        child: a.isImage ? AttachmentImage(a, cacheWidth: 240, otherwise: _fileFace) : _fileFace(context),
      ),
    );
  }

  Widget _fileFace(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Gap.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(iconForAttachment(attachment), color: context.tokens.accent),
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
  /// The file on this device, fetched first when it is only in the cloud.
  /// Null, after saying why, when it can't be had.
  static Future<String?> pathOf(Attachment a) async {
    if (!a.isHere) Toast.show('file_fetching'.tr, icon: Icons.cloud_download_outlined);
    try {
      return await sl<AttachmentRepository>().absolutePath(a);
    } on FileElsewhere {
      Toast.error('files_elsewhere'.tr);
      return null;
    }
  }

  static Future<void> openExternal(Attachment a) async {
    final path = await pathOf(a);
    if (path == null) return;
    final r = await Errand.run(() => OpenFilex.open(path, type: a.mimeType));
    if (r.type != ResultType.done) Toast.show(r.message.isEmpty ? 'file_no_preview'.tr : r.message);
  }

  static Future<void> share(Attachment a) async {
    final path = await pathOf(a);
    if (path == null) return;
    await Errand.run(
      () => SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: a.mimeType, name: a.fileName)],
          fileNameOverrides: [a.fileName],
        ),
      ),
    );
  }

  /// Options for an attachment (long-press anywhere it appears). [extra]
  /// adds context actions such as "place in text"; [onDelete] replaces the
  /// plain delete when the host has to update itself too.
  static Future<void> sheet(Attachment a, {List<Widget> extra = const [], Future<void> Function()? onDelete}) =>
      Dialogs.sheet(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(iconForMime(a.mimeType)),
              title: Text(a.fileName, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${Fmt.bytes(a.sizeBytes)} · ${a.mimeType}'),
            ),
            const Divider(),
            ...extra,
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
                if (await Dialogs.confirm(
                  title: 'delete'.tr,
                  message: 'delete_forever_confirm'.tr,
                  destructive: true,
                )) {
                  onDelete != null ? await onDelete() : await sl<AttachmentRepository>().delete(a.id);
                }
              },
            ),
            const SizedBox(height: Gap.md),
          ],
        ),
      );
}
