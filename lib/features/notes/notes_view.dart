import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../privacy/unlock_panel.dart';
import '../shared/stores.dart';
import '../shared/tags_filter.dart';
import '../shell/home_shell.dart';
import 'note_import.dart';
import 'note_actions.dart';
import 'widgets/create_button.dart';
import 'widgets/note_card.dart';

class NotesController extends GetxController {
  final _repo = sl<NoteRepository>();
  final notes = <Note>[].obs;
  final loaded = false.obs;
  final folderId = RxnString();
  final favoritesOnly = false.obs;
  final _settings = Get.find<SettingsService>();
  late final sort = NoteSort.values
      .firstWhere((s) => s.name == _settings.notesSort.value, orElse: () => NoteSort.updated)
      .obs;

  /// Multi-tag filter: notes must carry all selected tags.
  final tagIds = <String>{}.obs;
  final counts = const NoteCounts([]).obs;
  StreamSubscription<List<Note>>? _sub;
  StreamSubscription<NoteCounts>? _countSub;

  @override
  void onInit() {
    super.onInit();
    everAll([folderId, favoritesOnly, sort, tagIds], (_) => _listen());
    ever(sort, (s) => _settings.setNotesSort(s.name));
    _countSub = _repo.watchCounts().listen(counts.call);
    _listen();
  }

  /// Cards are loaded a page at a time and the live query grows as the user
  /// scrolls, so thousands of notes cost no more than a screenful.
  static const _page = 40;
  int _limit = _page;
  bool _more = true;

  void _listen({bool reset = true}) {
    if (reset) _limit = _page;
    _sub?.cancel();
    _sub = _repo
        .watchNotes(
          NoteQuery(
            folderId: folderId.value,
            favoritesOnly: favoritesOnly.value,
            sort: sort.value,
            tagIds: tagIds.toSet(),
            limit: _limit,
          ),
        )
        .listen((v) {
          _more = v.length >= _limit;
          notes.assignAll(v);
          loaded.value = true;
        });
  }

  void loadMore() {
    if (!_more) return;
    _more = false; // until the larger page arrives
    _limit += _page;
    _listen(reset: false);
  }

  void selectAll() {
    folderId.value = null;
    favoritesOnly.value = false;
    tagIds.clear();
  }

  void toggleTag(String id) => tagIds.contains(id) ? tagIds.remove(id) : tagIds.add(id);

  /// A new note goes into the folder being looked at; anywhere else it would
  /// seem to have vanished on the way back.
  Future<void> create({bool code = false}) async {
    final id = folderId.value;
    final folder = Get.find<OrganizationStore>().folder(id);
    if (folder != null && folder.lock != LockLevel.open && !await PrivacyGate.ensure()) return;
    await Get.toNamed<void>(Routes.note, arguments: {if (code) 'kind': 'code', 'folder': id});
  }

  bool get filtered => folderId.value != null || favoritesOnly.value || tagIds.isNotEmpty;

  /// Drag-and-drop: places [n] between its new neighbours and switches to
  /// the custom order, starting from the order currently on screen.
  Future<void> move(Note n, Note? above, Note? below) async {
    final from = sort.value;
    await _repo.moveBetween(n.id, above: above?.id, below: below?.id, from: from);
    if (from != NoteSort.custom) sort.value = NoteSort.custom;
  }

  @override
  void onClose() {
    _countSub?.cancel();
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

    return DotGrid(
      child: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 900) c.loadMore();
            return false;
          },
          child: Obx(() {
            final pinned = c.notes.where((n) => n.isPinned).toList();
            final others = c.notes.where((n) => !n.isPinned).toList();
            final grid = settings.notesGrid.value;
            final n = c.counts.value;
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: TabHeader(
                    title: HighlightTitle('notes'.tr, style: context.text.displaySmall),
                    actions: [
                      _NotesMenu(controller: c),
                      const SearchButton(),
                    ],
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 56,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.sm + 2),
                      scrollDirection: Axis.horizontal,
                      children: [
                        FilterPill(label: 'all'.tr, count: n.count(), selected: !c.filtered, onTap: c.selectAll),
                        FilterPill(
                          label: 'favorites'.tr,
                          icon: Icons.star_rounded,
                          count: n.count(favorite: true, tagIds: c.tagIds),
                          selected: c.favoritesOnly.value,
                          onTap: () {
                            c.folderId.value = null;
                            c.favoritesOnly.toggle();
                          },
                        ),
                        if (org.tags.isNotEmpty)
                          TagsFilter(
                            tags: org.tags,
                            selected: c.tagIds.toSet(),
                            countOf: (id) =>
                                n.count(folderId: c.folderId.value, favorite: c.favoritesOnly.value, tagIds: [id]),
                            shown: n.count(
                              folderId: c.folderId.value,
                              favorite: c.favoritesOnly.value,
                              tagIds: c.tagIds,
                            ),
                            onToggle: c.toggleTag,
                            onClear: c.tagIds.clear,
                          ),
                        for (final f in org.folders.where((f) => f.kind != FolderKind.tasks))
                          FilterPill(
                            label: f.name,
                            dot: Color(f.color),
                            count: n.count(folderId: f.id, tagIds: c.tagIds),
                            selected: c.folderId.value == f.id,
                            onTap: () {
                              c.favoritesOnly.value = false;
                              c.folderId.value = c.folderId.value == f.id ? null : f.id;
                            },
                          ),
                        FilterPill(
                          label: 'new_folder'.tr,
                          icon: Icons.add_rounded,
                          selected: false,
                          onTap: () => Get.toNamed(Routes.organize),
                        ),
                        FilterPill(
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
                      child: c.filtered
                          ? EmptyState(
                              illustration: Illustration.search,
                              title: 'notes_filtered_title'.tr,
                              body: 'notes_filtered_body'.tr,
                              action: OutlinedButton.icon(
                                onPressed: c.selectAll,
                                icon: const Icon(Icons.filter_alt_off_outlined),
                                label: Text('clear_filters'.tr),
                              ),
                            )
                          : EmptyState(
                              illustration: Illustration.notes,
                              title: 'notes_empty_title'.tr,
                              body: 'notes_empty_body'.tr,
                              action: Wrap(
                                spacing: Gap.sm,
                                runSpacing: Gap.sm,
                                alignment: WrapAlignment.center,
                                children: [
                                  FilledButton.icon(
                                    onPressed: c.create,
                                    icon: const Icon(Icons.edit_rounded),
                                    label: Text('new_note'.tr),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => c.create(code: true),
                                    icon: const Icon(Icons.code_rounded),
                                    label: Text('new_code_note'.tr),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  )
                else ...[
                  if (pinned.isNotEmpty) ...[
                    _header(context, 'pinned'.tr, pinned.length),
                    _notes(context, c, pinned, grid),
                    if (others.isNotEmpty) _header(context, 'others'.tr, null),
                  ],
                  _notes(context, c, others, grid),
                ],
                SliverToBoxAdapter(child: SizedBox(height: HomeShell.bottomInset(context) + 56)),
              ],
            );
          }),
        ),
      ),
    ).withFab(
      context,
      Obx(
        () => c.loaded.value && c.notes.isEmpty && !c.filtered
            ? const SizedBox.shrink()
            : CreateButton(onNote: c.create, onCode: () => c.create(code: true)),
      ),
    );
  }

  Widget _header(BuildContext context, String title, int? count) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 0),
    sliver: SliverToBoxAdapter(child: SectionHeader(title, count: count)),
  );

  Widget _notes(BuildContext context, NotesController c, List<Note> notes, bool grid) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width > 900 ? 4 : (width > 600 ? 3 : 2);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
      sliver: SliverDragReorder<Note>(
        // Separate state per layout: list and grid measure items differently.
        key: ValueKey('${grid ? 'grid' : 'list'}-${notes.firstOrNull?.isPinned ?? false}'),
        items: notes,
        idOf: (n) => n.id,
        spacing: Gap.md,
        gridDelegate: grid
            ? SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: Gap.md,
                crossAxisSpacing: Gap.md,
                childAspectRatio: 0.82,
              )
            : null,
        itemBuilder: (_, n) => NoteCard(note: n, list: !grid),
        onMove: c.move,
        onMenu: NoteActions.sheet,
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
