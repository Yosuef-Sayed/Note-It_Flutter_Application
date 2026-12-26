import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Value;

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../data/database/app_database.dart';
import 'translation.dart';

/// Personal Arabic ↔ English glossary. Entries are pinned during offline
/// translation (voice captures, AI editing) so names and terms come out the
/// way the person writes them.
class GlossaryView extends StatefulWidget {
  const GlossaryView({super.key});
  @override
  State<GlossaryView> createState() => _GlossaryViewState();
}

class _GlossaryViewState extends State<GlossaryView> {
  final db = sl<AppDatabase>();
  String _q = '';

  Future<void> _edit([GlossaryRow? row]) async {
    final ar = TextEditingController(text: row?.arabic ?? '');
    final en = TextEditingController(text: row?.english ?? '');
    final note = TextEditingController(text: row?.note ?? '');
    await Dialogs.sheet(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(row == null ? 'glossary_add'.tr : 'glossary_edit'.tr, style: context.text.titleLarge),
              const SizedBox(height: Gap.md),
              TextField(
                controller: ar,
                textDirection: TextDirection.rtl,
                maxLength: 80,
                decoration: InputDecoration(labelText: 'glossary_arabic'.tr),
              ),
              TextField(
                controller: en,
                textDirection: TextDirection.ltr,
                maxLength: 80,
                decoration: InputDecoration(labelText: 'glossary_english'.tr),
              ),
              TextField(
                controller: note,
                maxLength: 120,
                decoration: InputDecoration(labelText: 'glossary_note'.tr),
              ),
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  if (row != null)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
                      onPressed: () async {
                        await (db.delete(db.glossaryEntries)..where((g) => g.id.equals(row.id))).go();
                        Get.back();
                      },
                      child: Text('delete'.tr),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () async {
                      final a = ar.text.trim(), e = en.text.trim();
                      if (a.isEmpty || e.isEmpty) return;
                      if (row == null) {
                        await db
                            .into(db.glossaryEntries)
                            .insert(
                              GlossaryEntriesCompanion.insert(
                                arabic: a,
                                english: e,
                                note: Value(note.text.trim()),
                                createdAt: DateTime.now().toUtc(),
                              ),
                            );
                      } else {
                        await (db.update(db.glossaryEntries)..where((g) => g.id.equals(row.id))).write(
                          GlossaryEntriesCompanion(arabic: Value(a), english: Value(e), note: Value(note.text.trim())),
                        );
                      }
                      Get.back();
                    },
                    child: Text('save'.tr),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      onDisposed: () {
        ar.dispose();
        en.dispose();
        note.dispose();
      },
    );
  }

  bool _match(String a, String e) {
    final q = _q.trim().toLowerCase();
    return q.isEmpty || a.contains(q) || e.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('glossary'.tr)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _edit,
        backgroundColor: t.ink,
        foregroundColor: t.paper,
        icon: const Icon(Icons.add_rounded),
        label: Text('glossary_add'.tr),
      ),
      body: StreamBuilder<List<GlossaryRow>>(
        stream: (db.select(db.glossaryEntries)..orderBy([(g) => OrderingTerm.asc(g.english)])).watch(),
        builder: (context, snap) {
          final rows = (snap.data ?? const <GlossaryRow>[]).where((r) => _match(r.arabic, r.english)).toList();
          final builtIn = builtInGlossary.where((e) => _match(e.$1, e.$2)).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, 120),
            children: [
              Text('glossary_explain'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
              const SizedBox(height: Gap.md),
              TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: 'glossary_search'.tr,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: Gap.lg),
              SectionHeader('glossary_personal'.tr, count: rows.length),
              if (rows.isEmpty && snap.hasData)
                EmptyState(
                  compact: true,
                  illustration: Illustration.notes,
                  title: 'glossary_empty_title'.tr,
                  body: 'glossary_empty_body'.tr,
                ),
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.sm),
                  child: MarginCard(
                    railColor: t.accent,
                    onTap: () => _edit(r),
                    child: _PairRow(ar: r.arabic, en: r.english, note: r.note),
                  ),
                ),
              const SizedBox(height: Gap.lg),
              SectionHeader('glossary_builtin'.tr, count: builtIn.length),
              Text('glossary_builtin_desc'.tr, style: context.text.bodySmall),
              const SizedBox(height: Gap.sm),
              Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  for (final (a, e) in builtIn)
                    Chip(
                      label: Text('$a ↔ $e', textDirection: TextDirection.rtl),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PairRow extends StatelessWidget {
  const _PairRow({required this.ar, required this.en, required this.note});
  final String ar, en, note;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(en, textDirection: TextDirection.ltr, style: context.text.titleMedium),
            ),
            Icon(Icons.swap_horiz_rounded, color: t.inkFaint),
            Expanded(
              child: Text(
                ar,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.end,
                style: context.text.titleMedium,
              ),
            ),
          ],
        ),
        if (note.isNotEmpty) Text(note, style: context.text.bodySmall),
      ],
    );
  }
}
