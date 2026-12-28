import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/formatted_text.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../data/database/app_database.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../notes/widgets/note_card.dart';
import '../tasks/widgets/task_tile.dart';

class SearchController2 extends GetxController {
  final _repo = sl<SearchRepository>();
  final query = TextEditingController();
  final results = <SearchHit>[].obs;
  final searching = false.obs;
  final recent = <String>[].obs;
  final kind = 0.obs; // 0 all, 1 notes, 2 tasks, 3 flashcards
  Timer? _debounce;
  static const _kRecent = 'search.recent';

  @override
  void onInit() {
    super.onInit();
    sl<AppDatabase>().getKv(_kRecent).then((v) {
      if (v != null && v.isNotEmpty) recent.assignAll(v.split('\u001f'));
    });
    query.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 220), run);
    });
  }

  Future<void> run() async {
    final q = query.text.trim();
    if (q.isEmpty) {
      results.clear();
      return;
    }
    searching.value = true;
    results.assignAll(await _repo.search(q));
    searching.value = false;
  }

  Future<void> remember() async {
    final q = query.text.trim();
    if (q.length < 2) return;
    recent
      ..remove(q)
      ..insert(0, q);
    if (recent.length > 8) recent.removeRange(8, recent.length);
    await sl<AppDatabase>().setKv(_kRecent, recent.join('\u001f'));
  }

  int countOf(int kind) => switch (kind) {
    1 => results.where((h) => h.note != null).length,
    2 => results.where((h) => h.task != null).length,
    3 => results.where((h) => h.card != null).length,
    _ => results.length,
  };

  List<SearchHit> get filtered => switch (kind.value) {
    1 => results.where((h) => h.note != null).toList(),
    2 => results.where((h) => h.task != null).toList(),
    3 => results.where((h) => h.card != null).toList(),
    _ => results,
  };

  @override
  void onClose() {
    _debounce?.cancel();
    query.dispose();
    super.onClose();
  }
}

class SearchView extends StatelessWidget {
  const SearchView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(SearchController2());
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: c.query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => c.remember(),
          decoration: InputDecoration(
            hintText: 'search_hint'.tr,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: c.query.clear,
              tooltip: 'clear'.tr,
            ),
          ),
        ),
        actions: const [SizedBox(width: Gap.md)],
      ),
      body: Obx(() {
        if (c.query.text.trim().isEmpty && c.results.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(Gap.xl),
            children: [
              if (c.recent.isNotEmpty) ...[
                SectionHeader('recent_searches'.tr),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final r in c.recent)
                      ActionChip(
                        avatar: const Icon(Icons.history_rounded, size: 16),
                        label: Text(r),
                        onPressed: () {
                          c.query.text = r;
                          c.query.selection = TextSelection.collapsed(offset: r.length);
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: Gap.xxl),
              EmptyState(compact: true, illustration: Illustration.search, title: 'search'.tr, body: 'search_start'.tr),
            ],
          );
        }
        final hits = c.filtered;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.sm),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final (i, label) in [(0, 'all'), (1, 'notes'), (2, 'tasks'), (3, 'flashcards')])
                            FilterPill(
                              label: label.tr,
                              count: c.countOf(i),
                              selected: c.kind.value == i,
                              onTap: () => c.kind.value = i,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (c.searching.value)
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ),
            ),
            Expanded(
              child: hits.isEmpty
                  ? EmptyState(compact: true, illustration: Illustration.search, title: 'search_empty'.tr, body: '')
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
                      itemCount: hits.length,
                      separatorBuilder: (_, _) => const SizedBox(height: Gap.sm),
                      itemBuilder: (_, i) {
                        final h = hits[i];
                        return GestureDetector(
                          onTapDown: (_) => c.remember(),
                          child: h.card != null
                              ? MarginCard(
                                  onTap: () => Get.toNamed(Routes.deck, arguments: h.card!.deckId),
                                  child: Row(
                                    children: [
                                      Icon(Icons.style_rounded, color: t.accent),
                                      const SizedBox(width: Gap.md),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            FormattedText(
                                              h.card!.front,
                                              textAlign: TextAlign.start,
                                              style: context.text.titleSmall,
                                            ),
                                            FormattedText(
                                              h.card!.back,
                                              textAlign: TextAlign.start,
                                              style: context.text.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : h.note != null
                              ? NoteCard(note: h.note!, list: true)
                              : Container(
                                  decoration: BoxDecoration(
                                    color: t.raised,
                                    borderRadius: Radii.card,
                                    border: Border.all(color: t.line),
                                  ),
                                  child: TaskTile(task: h.task!, swipe: false),
                                ),
                        );
                      },
                    ),
            ),
          ],
        );
      }),
    );
  }
}
