import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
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
            child: Row(children: [Builder(builder: (context) => Text('move_to_folder'.tr, style: context.text.titleLarge))]),
          ),
          ListTile(
            leading: const Icon(Icons.inbox_outlined),
            title: Text('no_folder'.tr),
            trailing: current == null ? const Icon(Icons.check_rounded) : null,
            onTap: () => Get.back(result: ''),
          ),
          for (final f in folders)
            ListTile(
              leading: Icon(FolderEditor.icon(f.icon), color: Color(f.color)),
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

/// Create or edit a folder: name, icon and color in one place.
abstract final class FolderEditor {
  static const icons = <String, IconData>{
    'folder': Icons.folder_rounded,
    'work': Icons.work_rounded,
    'school': Icons.school_rounded,
    'home': Icons.home_rounded,
    'person': Icons.person_rounded,
    'heart': Icons.favorite_rounded,
    'health': Icons.monitor_heart_rounded,
    'shopping': Icons.shopping_bag_rounded,
    'money': Icons.account_balance_wallet_rounded,
    'travel': Icons.flight_takeoff_rounded,
    'idea': Icons.lightbulb_rounded,
    'code': Icons.code_rounded,
    'book': Icons.menu_book_rounded,
    'music': Icons.music_note_rounded,
    'mosque': Icons.mosque_rounded,
    'star': Icons.star_rounded,
  };

  static IconData icon(String key) => icons[key] ?? Icons.folder_rounded;

  static Future<Folder?> create({FolderKind kind = FolderKind.both}) => _edit(kind: kind);
  static Future<Folder?> edit(Folder f) => _edit(folder: f, kind: f.kind);

  static Future<Folder?> _edit({Folder? folder, required FolderKind kind}) {
    final org = Get.find<OrganizationStore>();
    final field = RequiredText(TextEditingController(text: folder?.name ?? ''));
    final color =
        (folder?.color ?? AppColors.labelColors[org.folders.length % AppColors.labelColors.length].toARGB32()).obs;
    final icon = (folder?.icon ?? 'folder').obs;
    return Dialogs.sheet<Folder>(
      Builder(
        builder: (context) {
          Future<void> save() async {
            if (!field.check()) return;
            final name = field.controller.text.trim();
            if (folder != null) {
              final f = folder.copyWith(name: name, color: color.value, icon: icon.value);
              await org.repo.saveFolder(f);
              Get.back(result: f);
            } else {
              Get.back(result: await org.repo.createFolder(name, color.value, icon: icon.value, kind: kind));
            }
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            child: Obx(
              () => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(folder == null ? 'new_folder'.tr : 'edit_folder'.tr, style: context.text.titleLarge),
                  const SizedBox(height: Gap.md),
                  TextField(
                    controller: field.controller,
                    focusNode: field.focus,
                    autofocus: folder == null,
                    maxLength: 40,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => save(),
                    decoration: InputDecoration(
                      hintText: 'folder_name'.tr,
                      errorText: field.error.value,
                      prefixIcon: Icon(FolderEditor.icon(icon.value), color: Color(color.value)),
                    ),
                  ),
                  Text('icon'.tr, style: context.text.labelMedium),
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final e in icons.entries)
                        _Pick(
                          selected: icon.value == e.key,
                          color: Color(color.value),
                          onTap: () => icon.value = e.key,
                          child: Icon(e.value, size: 20, color: Color(color.value)),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.lg),
                  Text('color'.tr, style: context.text.labelMedium),
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final c in AppColors.labelColors)
                        _Pick(
                          selected: color.value == c.toARGB32(),
                          color: c,
                          onTap: () => color.value = c.toARGB32(),
                          child: CircleAvatar(radius: 11, backgroundColor: c),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.xl),
                  FilledButton(onPressed: save, child: Text('save'.tr)),
                ],
              ),
            ),
          );
        },
      ),
      onDisposed: field.dispose,
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({required this.selected, required this.color, required this.onTap, required this.child});
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: 26,
    child: AnimatedContainer(
      duration: Motion.fast,
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: selected ? color : context.tokens.line, width: selected ? 2 : 1),
      ),
      child: Center(child: child),
    ),
  );
}

/// Multi-select tag picker with inline creation. Returns null if dismissed.
abstract final class TagPicker {
  static Future<List<String>?> show({List<String> selected = const []}) {
    final chosen = selected.toSet().obs;
    final field = RequiredText(TextEditingController());
    final ctrl = field.controller;
    return Dialogs.sheet<List<String>>(
      Builder(
        builder: (context) {
          final t = context.tokens;
          final org = Get.find<OrganizationStore>();
          Future<void> add() async {
            if (!field.check()) return;
            final name = ctrl.text;
            ctrl.clear();
            final tag = await org.repo.ensureTag(name);
            chosen.add(tag.id);
          }

          Future<void> done() async {
            // A tag typed but not yet added is what the person meant to add.
            if (ctrl.text.trim().isNotEmpty) await add();
            Get.back(result: chosen.toList());
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('add_tags'.tr, style: context.text.titleLarge),
                const SizedBox(height: Gap.md),
                Obx(
                  () => TextField(
                    controller: ctrl,
                    focusNode: field.focus,
                    maxLength: 40,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => add(),
                    decoration: InputDecoration(
                      hintText: 'new_tag'.tr,
                      counterText: '',
                      errorText: field.error.value,
                      prefixIcon: const Icon(Icons.tag_rounded),
                      suffixIcon: IconButton(
                        tooltip: 'add'.tr,
                        icon: const Icon(Icons.add_rounded),
                        onPressed: add,
                      ),
                    ),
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
                    onPressed: done,
                    child: Text('done'.tr),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      onDisposed: field.dispose,
    );
  }
}
