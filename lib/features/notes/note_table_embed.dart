import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import 'rich_text.dart';

/// Direction of a table: that of the first letters in it.
TextDirection tableDirection(BuildContext context, NoteTable t) =>
    detectDirection(t.text) ?? Directionality.of(context);

/// A table as it looks in a note. Wide ones scroll sideways.
class NoteTableView extends StatelessWidget {
  const NoteTableView(this.table, {super.key});
  final NoteTable table;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dir = tableDirection(context, table);
    return Directionality(
      textDirection: dir,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Radii.sm),
              child: Table(
                defaultColumnWidth: const _CellWidth(),
                border: TableBorder.all(color: t.line, borderRadius: BorderRadius.circular(Radii.sm)),
                children: [
                  for (final (i, row) in table.rows.indexed)
                    TableRow(
                      decoration: i == 0 ? BoxDecoration(color: t.sunken) : null,
                      children: [
                        for (final cell in row)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
                            child: Text(
                              cell,
                              textDirection: detectDirection(cell) ?? dir,
                              textAlign: dir == TextDirection.rtl ? TextAlign.right : TextAlign.left,
                              style: i == 0
                                  ? context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
                                  : context.text.bodyMedium,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// As wide as the text asks for, up to a limit where it wraps instead, and
/// stretched when the table is narrower than the page.
class _CellWidth extends TableColumnWidth {
  const _CellWidth();
  static const _max = 220.0;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) => cells.fold(
    0,
    (w, c) => w > c.getMinIntrinsicWidth(double.infinity) ? w : c.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) {
    var w = 0.0;
    for (final c in cells) {
      final own = c.getMaxIntrinsicWidth(double.infinity);
      if (own > w) w = own;
    }
    return w.clamp(56.0, _max);
  }

  @override
  double flex(Iterable<RenderBox> cells) => 1;
}

class TableEmbedBuilder extends q.EmbedBuilder {
  const TableEmbedBuilder(this.controller);
  final q.QuillController controller;

  @override
  String get key => NoteTable.embedType;

  @override
  Widget build(BuildContext context, q.EmbedContext embedContext) {
    final node = embedContext.node;
    final table = NoteTable.decode(node.value.data);
    if (table == null) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
      child: Semantics(
        button: true,
        label: 'table_edit'.tr,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            final result = await TableSheet.open(table);
            // The text may have changed while the sheet was open, but the
            // node knows where it is now.
            if (result != null && node.parent != null) {
              controller.updateTable(node.documentOffset, result.isEmpty ? null : result);
            }
          },
          child: IgnorePointer(ignoring: table.columns < 4, child: NoteTableView(table)),
        ),
      ),
    );
  }
}

/// Edits a table. Returns null when nothing was changed, and an empty table
/// when it should go.
class TableSheet extends StatefulWidget {
  const TableSheet({super.key, required this.table});
  final NoteTable table;

  static Future<NoteTable?> open(NoteTable? table) => Dialogs.sheet<NoteTable>(
    TableSheet(
      table:
          table ??
          NoteTable([
            ['', ''],
            ['', ''],
          ]),
    ),
  );

  @override
  State<TableSheet> createState() => _TableSheetState();
}

class _TableSheetState extends State<TableSheet> {
  late final List<List<TextEditingController>> _cells = [
    for (final r in widget.table.rows) [for (final c in r) TextEditingController(text: c)],
  ];

  int get _columns => _cells.first.length;

  @override
  void dispose() {
    for (final c in _cells.expand((r) => r)) {
      c.dispose();
    }
    super.dispose();
  }

  void _addRow() => setState(() => _cells.add([for (var c = 0; c < _columns; c++) TextEditingController()]));

  void _addColumn() => setState(() {
    for (final r in _cells) {
      r.add(TextEditingController());
    }
  });

  void _removeRow(int i) {
    final gone = _cells[i];
    setState(() => _cells.removeAt(i));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in gone) {
        c.dispose();
      }
    });
  }

  void _removeColumn(int i) {
    final gone = [for (final r in _cells) r[i]];
    setState(() {
      for (final r in _cells) {
        r.removeAt(i);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in gone) {
        c.dispose();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dir = tableDirection(context, widget.table);
    const cellWidth = 132.0, handle = 40.0;
    Widget remove(String label, VoidCallback? onTap) => SizedBox(
      width: handle,
      height: handle,
      child: IconButton(
        tooltip: label,
        iconSize: 18,
        color: t.inkSoft,
        onPressed: onTap,
        icon: const Icon(Icons.close_rounded),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('table'.tr, style: context.text.titleLarge),
        const SizedBox(height: Gap.md),
        Directionality(
          textDirection: dir,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var c = 0; c < _columns; c++)
                      SizedBox(
                        width: cellWidth,
                        child: Center(
                          child: remove('table_remove_column'.tr, _columns > 1 ? () => _removeColumn(c) : null),
                        ),
                      ),
                    const SizedBox(width: handle),
                  ],
                ),
                for (final (i, row) in _cells.indexed)
                  Row(
                    key: ObjectKey(row),
                    children: [
                      for (final cell in row)
                        Container(
                          width: cellWidth,
                          padding: const EdgeInsets.all(2),
                          child: AutoDirectionField(
                            controller: cell,
                            style: i == 0 ? context.text.titleSmall : context.text.bodyMedium,
                          ),
                        ),
                      remove('table_remove_row'.tr, _cells.length > 1 ? () => _removeRow(i) : null),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Gap.sm),
        Wrap(
          spacing: Gap.sm,
          children: [
            TextButton.icon(
              onPressed: _cells.length < NoteTable.maxRows ? _addRow : null,
              icon: const Icon(Icons.add_rounded),
              label: Text('table_add_row'.tr),
            ),
            TextButton.icon(
              onPressed: _columns < NoteTable.maxColumns ? _addColumn : null,
              icon: const Icon(Icons.add_rounded),
              label: Text('table_add_column'.tr),
            ),
          ],
        ),
        const SizedBox(height: Gap.md),
        Row(
          children: [
            TextButton(
              onPressed: () => Get.back(result: NoteTable(const [])),
              style: TextButton.styleFrom(foregroundColor: t.danger),
              child: Text('table_delete'.tr),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () => Get.back(
                result: NoteTable([
                  for (final r in _cells) [for (final c in r) c.text],
                ]),
              ),
              child: Text('done'.tr),
            ),
          ],
        ),
      ],
    );
  }
}

/// A small text field that follows the direction of what is typed.
class AutoDirectionField extends StatelessWidget {
  const AutoDirectionField({super.key, required this.controller, this.style, this.hint, this.maxLines = 1});
  final TextEditingController controller;
  final TextStyle? style;
  final String? hint;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, value, _) => TextField(
      controller: controller,
      style: style,
      maxLines: maxLines,
      textDirection: detectDirection(value.text) ?? Directionality.of(context),
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.md),
      ),
    ),
  );
}
