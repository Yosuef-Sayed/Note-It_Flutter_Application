import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import 'attachment_preview.dart';
import 'attachment_strip.dart';

/// Library of every file stored in Note It!, filterable by type.
class FilesView extends StatefulWidget {
  const FilesView({super.key});
  @override
  State<FilesView> createState() => _FilesViewState();
}

class _FilesViewState extends State<FilesView> {
  String _filter = 'all';

  bool _match(Attachment a) => switch (_filter) {
    'image' => a.isImage,
    'audio' => a.isAudio,
    'video' => a.isVideo,
    'doc' =>
      a.isPdf ||
          a.isText ||
          a.mimeType.contains('document') ||
          a.mimeType.contains('sheet'),
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final repo = sl<AttachmentRepository>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('files'.tr),
            StreamBuilder<int>(
              stream: repo.watchTotalBytes(),
              builder: (_, s) => Text(
                'storage_used'.trWith({'size': Fmt.bytes(s.data ?? 0)}),
                style: context.text.labelSmall,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            AttachmentStrip.pickAndAttach(AttachmentOwner.none, null),
        icon: const Icon(Icons.upload_file_rounded),
        label: Text('import_file'.tr),
      ),
      body: StreamBuilder<List<Attachment>>(
        stream: repo.watchAll(),
        builder: (context, snap) {
          final all = snap.data ?? const <Attachment>[];
          final items = all.where(_match).toList();
          return Column(
            children: [
              SizedBox(
                height: 52,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.xl,
                    vertical: Gap.sm,
                  ),
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in const [
                      ('all', Icons.apps_rounded),
                      ('image', Icons.image_outlined),
                      ('audio', Icons.graphic_eq_rounded),
                      ('video', Icons.movie_outlined),
                      ('doc', Icons.description_outlined),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: Gap.sm),
                        child: ChoiceChip(
                          avatar: Icon(f.$2, size: 16),
                          label: Text(switch (f.$1) {
                            'image' => 'files_images'.tr,
                            'audio' => 'files_audio'.tr,
                            'video' => 'files_video'.tr,
                            'doc' => 'files_docs'.tr,
                            _ => 'all'.tr,
                          }),
                          selected: _filter == f.$1,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _filter = f.$1),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: snap.hasData && all.isEmpty
                    ? EmptyState(
                        illustration: Illustration.files,
                        title: 'files_empty_title'.tr,
                        body: 'files_empty_body'.tr,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.xl,
                          Gap.sm,
                          Gap.xl,
                          120,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: Gap.sm),
                        itemBuilder: (_, i) {
                          final a = items[i];
                          return Material(
                            color: t.raised,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(Radii.md),
                              side: BorderSide(color: t.line),
                            ),
                            child: ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(Radii.md),
                              ),
                              leading: Icon(
                                iconForMime(a.mimeType),
                                color: t.accent,
                              ),
                              title: Text(
                                a.fileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${Fmt.bytes(a.sizeBytes)} · ${Fmt.ago(a.createdAt)}',
                              ),
                              onTap: () => AttachmentPreview.open(a),
                              trailing: IconButton(
                                icon: const Icon(Icons.more_vert_rounded),
                                onPressed: () => AttachmentActions.sheet(a),
                                tooltip: 'more'.tr,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
