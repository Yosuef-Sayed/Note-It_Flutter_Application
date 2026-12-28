import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../domain/entities/entities.dart';
import '../notes/notes_view.dart';
import '../../domain/repositories/repositories.dart';
import '../privacy/unlock_panel.dart';
import '../shared/stores.dart';
import '../shell/home_shell.dart';
import 'pickers.dart';

typedef _Usage = Map<String, ({int notes, int tasks})>;

/// Folders & Tags: what exists, how much is in each, and every action one
/// press-and-hold away.
class OrganizeView extends StatefulWidget {
  const OrganizeView({super.key});
  @override
  State<OrganizeView> createState() => _OrganizeViewState();
}

class _OrganizeViewState extends State<OrganizeView> {
  int _tab = Get.arguments == 'tags' ? 1 : 0;
  final org = Get.find<OrganizationStore>();
  late final _folderUsage = org.repo.watchFolderUsage().asBroadcastStream();
  late final _tagUsage = org.repo.watchTagUsage().asBroadcastStream();

  Future<void> _newTag() async {
    final n = await Dialogs.prompt(title: 'new_tag'.tr, hint: 'tag_name'.tr, maxLength: 40);
    if (n != null) await org.repo.ensureTag(n);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('organize'.tr)),
      floatingActionButton: AboveToast(
        child: FloatingActionButton.extended(
          onPressed: _tab == 0 ? FolderEditor.create : _newTag,
          backgroundColor: t.ink,
          foregroundColor: t.paper,
          icon: Icon(_tab == 0 ? Icons.create_new_folder_rounded : Icons.new_label_rounded),
          label: Text(_tab == 0 ? 'new_folder'.tr : 'new_tag'.tr),
        ),
      ),
      body: DotGrid(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xs, Gap.xl, Gap.md),
              child: Obx(
                () => InkSegmented<int>(
                  value: _tab,
                  options: [
                    Option(0, '${'folders'.tr} · ${org.folders.length}', icon: Icons.folder_rounded),
                    Option(1, '${'tags'.tr} · ${org.tags.length}', icon: Icons.sell_rounded),
                  ],
                  onChanged: (v) => setState(() => _tab = v),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<_Usage>(
                key: ValueKey(_tab),
                stream: _tab == 0 ? _folderUsage : _tagUsage,
                builder: (context, s) {
                  final usage = s.data ?? const {};
                  return Obx(() => _tab == 0 ? _folders(context, usage) : _tags(context, usage));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folders(BuildContext context, _Usage usage) {
    final list = org.folders.toList();
    if (list.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(illustration: Illustration.folders, title: 'folders_empty_title'.tr, body: 'no_folders'.tr),
        ),
      );
    }
    final width = MediaQuery.sizeOf(context).width;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 120),
          sliver: SliverDragReorder<Folder>(
            items: list,
            idOf: (f) => f.id,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: width > 700 ? 4 : 2,
              mainAxisSpacing: Gap.md,
              crossAxisSpacing: Gap.md,
              childAspectRatio: 1.18,
            ),
            itemBuilder: (_, f) => _FolderCard(folder: f, usage: usage[f.id] ?? (notes: 0, tasks: 0)),
            onMenu: _folderMenu,
            onMove: (f, above, below) => org.repo.moveFolder(f.id, above: above?.id, below: below?.id),
          ),
        ),
      ],
    );
  }

  Widget _tags(BuildContext context, _Usage usage) {
    final list = org.tags.toList();
    if (list.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(illustration: Illustration.folders, title: 'tags_empty_title'.tr, body: 'no_tags'.tr),
        ),
      );
    }
    var max = 1;
    for (final u in usage.values) {
      if (u.notes + u.tasks > max) max = u.notes + u.tasks;
    }
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 120),
          sliver: SliverDragReorder<Tag>(
            items: list,
            idOf: (g) => g.id,
            spacing: Gap.sm,
            itemBuilder: (_, g) => _TagRow(tag: g, usage: usage[g.id] ?? (notes: 0, tasks: 0), max: max),
            onMenu: _tagMenu,
            onMove: (g, above, below) => org.repo.moveTag(g.id, above: above?.id, below: below?.id),
          ),
        ),
      ],
    );
  }

  void _folderMenu(Folder f) => Dialogs.sheet<void>(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(FolderEditor.icon(f.icon), color: Color(f.color)),
            title: Text(f.name, style: context.text.titleLarge),
          ),
          SheetAction(
            icon: Icons.edit_outlined,
            label: 'edit'.tr,
            onTap: () {
              Get.back();
              FolderEditor.edit(f);
            },
          ),
          for (final (level, icon, label) in [
            if (f.lock != LockLevel.locked) (LockLevel.locked, Icons.lock_outline_rounded, 'lock_folder'.tr),
            if (f.lock != LockLevel.hidden) (LockLevel.hidden, Icons.visibility_off_outlined, 'hide_folder'.tr),
            if (f.lock != LockLevel.open) (LockLevel.open, Icons.lock_open_rounded, 'unlock_folder'.tr),
          ])
            SheetAction(
              icon: icon,
              label: label,
              onTap: () {
                Get.back();
                _lockFolder(f, level);
              },
            ),
          SheetAction(
            icon: Icons.delete_outline_rounded,
            label: 'delete'.tr,
            danger: true,
            onTap: () async {
              Get.back();
              if (await Dialogs.confirm(title: 'delete'.tr, message: 'delete_folder_confirm'.tr, destructive: true)) {
                await org.repo.deleteFolder(f.id);
              }
            },
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );

  Future<void> _lockFolder(Folder f, LockLevel level) async {
    final open = level == LockLevel.open;
    final ok = await Dialogs.confirm(
      title: open ? 'unlock_folder'.tr : 'lock_folder'.tr,
      message: (open ? 'unlock_folder_body' : 'lock_folder_body').trWith({'name': f.name}),
    );
    if (!ok || !await PrivacyGate.ensure()) return;
    try {
      await sl<NoteRepository>().setFolderLock(f.id, level);
    } on FileElsewhere {
      return Toast.error('files_elsewhere_lock'.tr);
    }
    Toast.success(
      open ? 'note_unlocked'.tr : 'folder_locked'.tr,
      icon: open ? Icons.lock_open_rounded : Icons.lock_rounded,
    );
  }

  void _tagMenu(Tag g) => Dialogs.sheet<void>(
    Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: Icon(Icons.sell_rounded, color: Color(g.color)),
            title: Text(tagLabel(g.name), style: context.text.titleLarge),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.sm),
            child: Wrap(
              spacing: Gap.sm,
              children: [
                for (final c in AppColors.labelColors)
                  InkResponse(
                    radius: 22,
                    onTap: () {
                      Get.back();
                      org.repo.renameTag(g.id, g.name, c.toARGB32());
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: c,
                        child: c.toARGB32() == g.color ? Icon(Icons.check_rounded, size: 16, color: onColor(c)) : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SheetAction(
            icon: Icons.edit_outlined,
            label: 'rename'.tr,
            onTap: () async {
              Get.back();
              final n = await Dialogs.prompt(title: 'rename'.tr, initial: g.name, maxLength: 40);
              if (n != null) await org.repo.renameTag(g.id, n, g.color);
            },
          ),
          SheetAction(
            icon: Icons.delete_outline_rounded,
            label: 'delete'.tr,
            danger: true,
            onTap: () async {
              Get.back();
              if (await Dialogs.confirm(title: 'delete'.tr, message: 'delete_tag_confirm'.tr, destructive: true)) {
                await org.repo.deleteTag(g.id);
              }
            },
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    ),
  );
}

/// Opens the Notes tab filtered to a folder or tag.
void _openNotes({String? folder, String? tag}) {
  Get.until((r) => r.isFirst);
  Get.find<ShellController>().go(1);
  // The tab may be opening for the first time.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!Get.isRegistered<NotesController>()) return;
    Get.find<NotesController>()
      ..selectAll()
      ..folderId.value = folder;
    if (tag != null) Get.find<NotesController>().tagIds.add(tag);
  });
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({required this.folder, required this.usage});
  final Folder folder;
  final ({int notes, int tasks}) usage;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = Color(folder.color);
    return Pressable(
      onTap: () => _openNotes(folder: folder.id),
      child: CustomPaint(
        painter: _FolderPainter(
          back: Color.lerp(t.raised, color, t.isDark ? 0.34 : 0.3)!,
          front: Color.lerp(t.raised, color, t.isDark ? 0.14 : 0.1)!,
          line: color.withValues(alpha: 0.35),
          rtl: context.isRtl,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 30, Gap.lg, Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(FolderEditor.icon(folder.icon), color: color, size: 26),
                  if (folder.lock != LockLevel.open) ...[
                    const SizedBox(width: Gap.xs),
                    Icon(Icons.lock_rounded, color: t.inkSoft, size: 16),
                  ],
                ],
              ),
              const Spacer(),
              AutoDirText(folder.name, maxLines: 1, style: context.text.titleMedium),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  ['n_notes'.trCount(usage.notes), if (usage.tasks > 0) 'n_tasks'.trCount(usage.tasks)].join(' · '),
                  style: context.text.labelSmall?.copyWith(color: t.inkSoft),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FolderPainter extends CustomPainter {
  _FolderPainter({required this.back, required this.front, required this.line, required this.rtl});
  final Color back, front, line;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    const r = 16.0;
    final w = size.width, h = size.height, tab = w * 0.42;
    final behind = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(tab - r, 0)
      ..quadraticBezierTo(tab, 0, tab + 8, 12)
      ..lineTo(w - r, 12)
      ..quadraticBezierTo(w, 12, w, 12 + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();
    canvas.drawPath(behind, Paint()..color = back);
    final face = RRect.fromLTRBR(0, 20, w, h, const Radius.circular(r));
    canvas.drawRRect(face, Paint()..color = front);
    canvas.drawRRect(
      face,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_FolderPainter o) => o.back != back || o.front != front || o.line != line || o.rtl != rtl;
}

class _TagRow extends StatelessWidget {
  const _TagRow({required this.tag, required this.usage, required this.max});
  final Tag tag;
  final ({int notes, int tasks}) usage;
  final int max;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = Color(tag.color);
    final total = usage.notes + usage.tasks;
    return MarginCard(
      railColor: color,
      onTap: () => _openNotes(tag: tag.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: AutoDirText(tagLabel(tag.name), maxLines: 1, style: context.text.titleMedium)),
              Text(
                [
                  if (usage.notes > 0) 'n_notes'.trCount(usage.notes),
                  if (usage.tasks > 0) 'n_tasks'.trCount(usage.tasks),
                  if (total == 0) 'unused'.tr,
                ].join(' · '),
                style: context.text.labelSmall?.copyWith(color: t.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: total / max, minHeight: 5, color: color, backgroundColor: t.sunken),
          ),
        ],
      ),
    );
  }
}
