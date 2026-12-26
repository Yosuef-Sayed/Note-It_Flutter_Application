import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../shared/stores.dart';

/// Returns null if dismissed, '' for "no folder", otherwise the folder id.
abstract final class FolderPicker {
  static Future<String?> show({String? current, FolderKind? kind}) => Dialogs.sheet<String>(
    Obx(() {
      final org = Get.find<OrganizationStore>();
      final folders = org.folders.where((f) => kind == null || f.kind == kind || f.kind == FolderKind.both);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.sm),
            child: Row(children: [Text('move_to_folder'.tr, style: Get.context!.text.titleLarge)]),
          ),
          ListTile(
            leading: const Icon(Icons.inbox_outlined),
            title: Text('no_folder'.tr),
            trailing: current == null ? const Icon(Icons.check_rounded) : null,
            onTap: () => Get.back(result: ''),
          ),
          for (final f in folders)
            ListTile(
              leading: Icon(Icons.folder_rounded, color: Color(f.color)),
              title: Text(f.name),
              trailing: current == f.id ? const Icon(Icons.check_rounded) : null,
              onTap: () => Get.back(result: f.id),
            ),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: Text('new_folder'.tr),
            onTap: () async {
              final f = await FolderEditor.create(kind: kind ?? FolderKind.both);
              if (f != null) Get.back(result: f.id);
            },
          ),
          const SizedBox(height: Gap.lg),
        ],
      );
    }),
  );
}

abstract final class FolderEditor {
  static Future<Folder?> create({FolderKind kind = FolderKind.both}) async {
    final name = await Dialogs.prompt(title: 'new_folder'.tr, hint: 'folder_name'.tr);
    if (name == null) return null;
    final org = Get.find<OrganizationStore>();
    final color = AppColors.labelColors[org.folders.length % AppColors.labelColors.length];
    return org.repo.createFolder(name, color.toARGB32(), kind: kind);
  }
}

/// Multi-select tag picker with inline creation. Returns null if dismissed.
abstract final class TagPicker {
  static Future<List<String>?> show({List<String> selected = const []}) {
    final chosen = selected.toSet().obs;
    final ctrl = TextEditingController();
    return Dialogs.sheet<List<String>>(
      Builder(
        builder: (context) {
          final t = context.tokens;
          final org = Get.find<OrganizationStore>();
          Future<void> add() async {
            final name = ctrl.text.trim();
            if (name.isEmpty) return;
            final tag = await org.repo.ensureTag(name);
            chosen.add(tag.id);
            ctrl.clear();
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('add_tags'.tr, style: context.text.titleLarge),
                const SizedBox(height: Gap.md),
                TextField(
                  controller: ctrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => add(),
                  decoration: InputDecoration(
                    hintText: 'new_tag'.tr,
                    prefixIcon: const Icon(Icons.tag_rounded),
                    suffixIcon: IconButton(icon: const Icon(Icons.add_rounded), onPressed: add),
                  ),
                ),
                const SizedBox(height: Gap.lg),
                Obx(
                  () => org.tags.isEmpty
                      ? Text('no_tags'.tr, style: context.text.bodySmall)
                      : Wrap(
                          spacing: Gap.sm,
                          runSpacing: Gap.sm,
                          children: [
                            for (final tag in org.tags)
                              FilterChip(
                                label: Text('#${tag.name}'),
                                selected: chosen.contains(tag.id),
                                checkmarkColor: t.accent,
                                avatar: chosen.contains(tag.id)
                                    ? null
                                    : CircleAvatar(backgroundColor: Color(tag.color), radius: 5),
                                onSelected: (v) => v ? chosen.add(tag.id) : chosen.remove(tag.id),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: Gap.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Get.back(result: chosen.toList()),
                    child: Text('done'.tr),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      onDisposed: ctrl.dispose,
    );
  }
}

class OrganizeView extends StatelessWidget {
  const OrganizeView({super.key});

  @override
  Widget build(BuildContext context) {
    final org = Get.find<OrganizationStore>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('organize'.tr)),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
          children: [
            SectionHeader(
              'folders'.tr,
              count: org.folders.length,
              trailing: TextButton.icon(
                onPressed: () => FolderEditor.create(),
                icon: const Icon(Icons.add_rounded),
                label: Text('new_folder'.tr),
              ),
            ),
            if (org.folders.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Gap.lg),
                child: Text('no_folders'.tr, style: context.text.bodySmall),
              ),
            for (final f in org.folders)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: MarginCard(
                  railColor: Color(f.color),
                  padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.xs, Gap.xs, Gap.xs),
                  child: Row(
                    children: [
                      Icon(Icons.folder_rounded, color: Color(f.color)),
                      const SizedBox(width: Gap.md),
                      Expanded(child: Text(f.name, style: context.text.bodyLarge)),
                      _ColorDotMenu(
                        color: Color(f.color),
                        onPick: (c) => org.repo.saveFolder(f.copyWith(color: c.toARGB32())),
                      ),
                      IconButton(
                        tooltip: 'rename'.tr,
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () async {
                          final n = await Dialogs.prompt(title: 'rename'.tr, initial: f.name);
                          if (n != null) await org.repo.saveFolder(f.copyWith(name: n));
                        },
                      ),
                      IconButton(
                        tooltip: 'delete'.tr,
                        icon: Icon(Icons.delete_outline_rounded, color: t.danger),
                        onPressed: () async {
                          if (await Dialogs.confirm(
                            title: 'delete'.tr,
                            message: 'delete_folder_confirm'.tr,
                            destructive: true,
                          )) {
                            await org.repo.deleteFolder(f.id);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: Gap.lg),
            SectionHeader(
              'tags'.tr,
              count: org.tags.length,
              trailing: TextButton.icon(
                onPressed: () async {
                  final n = await Dialogs.prompt(title: 'new_tag'.tr, hint: 'tag_name'.tr, maxLength: 40);
                  if (n != null) await org.repo.ensureTag(n);
                },
                icon: const Icon(Icons.add_rounded),
                label: Text('new_tag'.tr),
              ),
            ),
            if (org.tags.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Gap.lg),
                child: Text('no_tags'.tr, style: context.text.bodySmall),
              ),
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final tag in org.tags)
                  InputChip(
                    avatar: CircleAvatar(backgroundColor: Color(tag.color), radius: 6),
                    label: Text('#${tag.name}'),
                    onPressed: () async {
                      final n = await Dialogs.prompt(title: 'rename'.tr, initial: tag.name, maxLength: 40);
                      if (n != null) await org.repo.renameTag(tag.id, n, tag.color);
                    },
                    onDeleted: () async {
                      if (await Dialogs.confirm(
                        title: 'delete'.tr,
                        message: 'delete_tag_confirm'.tr,
                        destructive: true,
                      )) {
                        await org.repo.deleteTag(tag.id);
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorDotMenu extends StatelessWidget {
  const _ColorDotMenu({required this.color, required this.onPick});
  final Color color;
  final ValueChanged<Color> onPick;

  @override
  Widget build(BuildContext context) => PopupMenuButton<Color>(
    tooltip: 'color'.tr,
    onSelected: onPick,
    icon: CircleAvatar(radius: 9, backgroundColor: color),
    itemBuilder: (_) => [
      for (final c in AppColors.labelColors)
        PopupMenuItem(
          value: c,
          child: Row(children: [CircleAvatar(radius: 10, backgroundColor: c)]),
        ),
    ],
  );
}
