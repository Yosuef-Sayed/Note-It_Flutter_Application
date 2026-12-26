import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../shared/stores.dart';
import '../shell/home_shell.dart';
import 'note_import.dart';
import 'note_actions.dart';
import 'widgets/note_card.dart';

class NotesController extends GetxController {
  final _repo = sl<NoteRepository>();
  final notes = <Note>[].obs;
  final loaded = false.obs;
  final folderId = RxnString();
  final favoritesOnly = false.obs;
  final sort = NoteSort.updated.obs;

  /// Multi-tag filter: notes must carry all selected tags.
  final tagIds = <String>{}.obs;
  StreamSubscription<List<Note>>? _sub;

  @override
  void onInit() {
    super.onInit();
    everAll([folderId, favoritesOnly, sort, tagIds], (_) => _listen());
    _listen();
  }

  void _listen() {
    _sub?.cancel();
    _sub = _repo
        .watchNotes(
          NoteQuery(
            folderId: folderId.value,
            favoritesOnly: favoritesOnly.value,
            sort: sort.value,
            tagIds: tagIds.toSet(),
          ),
        )
        .listen((v) {
          notes.assignAll(v);
          loaded.value = true;
        });
  }

  void selectAll() {
    folderId.value = null;
    favoritesOnly.value = false;
    tagIds.clear();
  }

  void toggleTag(String id) => tagIds.contains(id) ? tagIds.remove(id) : tagIds.add(id);

  bool get filtered => folderId.value != null || favoritesOnly.value || tagIds.isNotEmpty;

  /// Drag-and-drop reorder (switches the list to custom order). The local
  /// list updates immediately so the dropped card doesn't jump back.
  Future<void> reorder(List<Note> visible, int from, int to) async {
    if (to > from) to -= 1;
    final list = [...visible];
    list.insert(to, list.removeAt(from));
    notes.assignAll([...notes.where((n) => n.isPinned), ...list]);
    sort.value = NoteSort.custom;
    await _repo.reorder(list.map((n) => n.id).toList());
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }
}

class NotesView extends StatelessWidget {
  const NotesView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(NotesController());
    final settings = Get.find<SettingsService>();
    final org = Get.find<OrganizationStore>();
    final t = context.tokens;

    return DotGrid(
      child: SafeArea(
        bottom: false,
        child: Obx(() {
          final pinned = c.notes.where((n) => n.isPinned).toList();
          final others = c.notes.where((n) => !n.isPinned).toList();
          final grid = settings.notesGrid.value;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(child: HighlightTitle('notes'.tr, style: context.text.displaySmall)),
                      IconCircleButton(
                        icon: Icons.search_rounded,
                        tooltip: 'search'.tr,
                        onTap: () => Get.toNamed(Routes.search),
                      ),
                      const SizedBox(width: Gap.xs),
                      _NotesMenu(controller: c),
                      const HubButton(),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 56,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.sm + 2),
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChip(
                        label: 'all'.tr,
                        selected: c.folderId.value == null && !c.favoritesOnly.value,
                        onTap: c.selectAll,
                      ),
                      _FilterChip(
                        label: 'favorites'.tr,
                        icon: Icons.star_rounded,
                        selected: c.favoritesOnly.value,
                        onTap: () {
                          c.folderId.value = null;
                          c.favoritesOnly.toggle();
                        },
                      ),
                      for (final f in org.folders.where((f) => f.kind != FolderKind.tasks))
                        _FilterChip(
                          label: f.name,
                          dot: Color(f.color),
                          selected: c.folderId.value == f.id,
                          onTap: () {
                            c.favoritesOnly.value = false;
                            c.folderId.value = c.folderId.value == f.id ? null : f.id;
                          },
                        ),
                      for (final tag in org.tags)
                        _FilterChip(
                          label: '#${tag.name}',
                          dot: Color(tag.color),
                          selected: c.tagIds.contains(tag.id),
                          onTap: () => c.toggleTag(tag.id),
                        ),
                      _FilterChip(
                        label: 'new_folder'.tr,
                        icon: Icons.add_rounded,
                        selected: false,
                        onTap: () => Get.toNamed(Routes.organize),
                      ),
                      _FilterChip(
                        label: 'archive'.tr,
                        icon: Icons.archive_outlined,
                        selected: false,
                        onTap: () => Get.toNamed(Routes.archive),
                      ),
                    ],
                  ),
                ),
              ),
              if (!c.loaded.value)
                const SliverToBoxAdapter(child: SizedBox(height: 400, child: SkeletonList()))
              else if (c.notes.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: HomeShell.bottomInset(context)),
                    child: EmptyState(
                      illustration: Illustration.notes,
                      title: 'notes_empty_title'.tr,
                      body: 'notes_empty_body'.tr,
                      action: FilledButton.icon(
                        onPressed: () => Get.toNamed(Routes.note),
                        icon: const Icon(Icons.edit_rounded),
                        label: Text('new_note'.tr),
                      ),
                    ),
                  ),
                )
              else ...[
                if (pinned.isNotEmpty) ...[
                  _header(context, 'pinned'.tr, pinned.length),
                  _notes(context, pinned, grid),
                  if (others.isNotEmpty) _header(context, 'others'.tr, others.length),
                ],
                if (c.sort.value == NoteSort.custom && !grid)
                  _reorderable(context, c, others)
                else
                  _notes(context, others, grid),
              ],
              SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context) + 56)),
            ],
          );
        }),
      ),
    ).withFab(
      context,
      Obx(
        () => c.loaded.value && c.notes.isEmpty
            ? const SizedBox.shrink()
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FloatingActionButton.small(
                    heroTag: 'new-code-note',
                    tooltip: 'new_code_note'.tr,
                    backgroundColor: t.raised,
                    foregroundColor: t.ink,
                    onPressed: () => Get.toNamed(Routes.note, arguments: {'kind': 'code'}),
                    child: const Icon(Icons.code_rounded),
                  ),
                  const SizedBox(width: Gap.sm),
                  FloatingActionButton.extended(
                    heroTag: 'new-note',
                    backgroundColor: t.ink,
                    foregroundColor: t.paper,
                    onPressed: () => Get.toNamed(Routes.note),
                    icon: const Icon(Icons.edit_rounded),
                    label: Text('new_note'.tr),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _header(BuildContext context, String title, int count) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 0),
    sliver: SliverToBoxAdapter(child: SectionHeader(title, count: count)),
  );

  Widget _notes(BuildContext context, List<Note> notes, bool grid) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width > 900 ? 4 : (width > 600 ? 3 : 2);
    if (grid) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: Gap.md,
            crossAxisSpacing: Gap.md,
            childAspectRatio: 0.82,
          ),
          itemCount: notes.length,
          itemBuilder: (_, i) => NoteCard(note: notes[i], onLongPress: () => NoteActions.sheet(notes[i])),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
      sliver: SliverList.separated(
        itemCount: notes.length,
        separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
        itemBuilder: (_, i) => NoteCard(note: notes[i], list: true, onLongPress: () => NoteActions.sheet(notes[i])),
      ),
    );
  }

  /// List mode with drag handles (custom order).
  Widget _reorderable(BuildContext context, NotesController c, List<Note> notes) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
      sliver: SliverReorderableList(
        itemCount: notes.length,
        onReorder: (a, b) => c.reorder(notes, a, b),
        proxyDecorator: (child, _, anim) => AnimatedBuilder(
          animation: anim,
          builder: (context, _) => Transform.scale(
            scale: 1 + 0.03 * anim.value,
            child: Material(color: Colors.transparent, elevation: 8 * anim.value, child: child),
          ),
        ),
        itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
          key: ValueKey(notes[i].id),
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: NoteCard(note: notes[i], list: true, onLongPress: null),
          ),
        ),
      ),
    );
  }
}

extension on Widget {
  /// Places a FAB above the floating dock without a nested Scaffold.
  Widget withFab(BuildContext context, Widget fab) => Stack(
    children: [
      Positioned.fill(child: this),
      PositionedDirectional(end: Gap.xl, bottom: HomeShell.fabBottom(context), child: fab),
    ],
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap, this.icon, this.dot});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Gap.sm),
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? t.ink : t.raised,
            borderRadius: BorderRadius.circular(Radii.pill),
            border: Border.all(color: selected ? t.ink : t.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              if (icon != null) ...[
                Icon(icon, size: 16, color: selected ? t.paper : t.inkSoft),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: context.text.labelMedium?.copyWith(
                  color: selected ? t.paper : t.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotesMenu extends StatelessWidget {
  const _NotesMenu({required this.controller});
  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<SettingsService>();
    return PopupMenuButton<String>(
      tooltip: 'more'.tr,
      icon: const Icon(Icons.more_horiz_rounded),
      onSelected: (v) {
        switch (v) {
          case 'grid':
            settings.setNotesGrid(!settings.notesGrid.value);
          case 'archive':
            Get.toNamed(Routes.archive);
          case 'trash':
            Get.toNamed(Routes.trash);
          case 'organize':
            Get.toNamed(Routes.organize);
          case 'import':
            NoteImport.pickAndImport();
          case 'updated':
            controller.sort.value = NoteSort.updated;
          case 'created':
            controller.sort.value = NoteSort.created;
          case 'title':
            controller.sort.value = NoteSort.title;
          case 'custom':
            controller.sort.value = NoteSort.custom;
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'grid',
          child: ListTile(
            leading: Icon(settings.notesGrid.value ? Icons.view_agenda_outlined : Icons.grid_view_rounded),
            title: Text(settings.notesGrid.value ? 'view_list'.tr : 'view_grid'.tr),
          ),
        ),
        const PopupMenuDivider(),
        for (final s in NoteSort.values)
          CheckedPopupMenuItem(value: s.name, checked: controller.sort.value == s, child: Text('sort_${s.name}'.tr)),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'organize',
          child: ListTile(leading: const Icon(Icons.folder_outlined), title: Text('organize'.tr)),
        ),
        PopupMenuItem(
          value: 'import',
          child: ListTile(leading: const Icon(Icons.file_download_outlined), title: Text('import_note_files'.tr)),
        ),
        PopupMenuItem(
          value: 'archive',
          child: ListTile(leading: const Icon(Icons.archive_outlined), title: Text('archive'.tr)),
        ),
        PopupMenuItem(
          value: 'trash',
          child: ListTile(leading: const Icon(Icons.delete_outline_rounded), title: Text('trash'.tr)),
        ),
      ],
    );
  }
}
