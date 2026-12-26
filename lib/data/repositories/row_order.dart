import 'package:drift/drift.dart';

import '../database/app_database.dart';

const _gap = 1024;

/// Places row [id] between [above] and [below] in a list ordered by
/// `sort_order` (ascending) by giving it a value halfway between theirs.
///
/// Only that row changes, so a drag is one cheap write and one sync change,
/// and it stays correct when the UI has loaded just the first pages. When two
/// neighbours have no room left between them (or share the default value),
/// the whole list is renumbered once in its current order first.
///
/// Manual order isn't an edit: `updated_at` is left alone so "recently
/// edited" lists don't jump around after a drag.
///
/// Returns the ids whose order changed (for sync).
Future<List<String>> moveRowBetween(
  AppDatabase db, {
  required String table,
  required String id,
  required String? above,
  required String? below,
  required String listOrder,
  required String listFilter,
  required Set<ResultSetImplementation<dynamic, dynamic>> updates,
  bool renumberFirst = false,
}) => db.transaction(() async {
  Future<int?> orderOf(String? x) async => x == null
      ? null
      : (await db
                .customSelect('SELECT sort_order AS o FROM $table WHERE id = ?', variables: [Variable.withString(x)])
                .getSingleOrNull())
            ?.read<int>('o');

  int? between(int? a, int? b) {
    if (a == null && b == null) return 0;
    if (a == null) return b! - _gap;
    if (b == null) return a + _gap;
    return b - a >= 2 ? a + (b - a) ~/ 2 : null;
  }

  var touched = [id];
  var target = renumberFirst ? null : between(await orderOf(above), await orderOf(below));
  if (target == null) {
    await db.customUpdate(
      'WITH r AS (SELECT id, ROW_NUMBER() OVER (ORDER BY $listOrder) AS n FROM $table WHERE $listFilter) '
      'UPDATE $table SET sort_order = (SELECT n * $_gap FROM r WHERE r.id = $table.id) '
      'WHERE id IN (SELECT id FROM r)',
      updates: {...updates.whereType<TableInfo>()},
    );
    touched = [
      for (final r in await db.customSelect('SELECT id FROM $table WHERE $listFilter').get()) r.read<String>('id'),
    ];
    target = between(await orderOf(above), await orderOf(below)) ?? 0;
  }
  await db.customUpdate(
    'UPDATE $table SET sort_order = ? WHERE id = ?',
    variables: [Variable.withInt(target), Variable.withString(id)],
    updates: {...updates.whereType<TableInfo>()},
  );
  return touched;
});
