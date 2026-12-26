import 'package:flutter/foundation.dart';

/// A rectangle on the note's attachment grid, in cells.
@immutable
class GridRect {
  const GridRect(this.x, this.y, this.w, this.h);
  final int x, y, w, h;

  bool overlaps(GridRect o) => x < o.x + o.w && o.x < x + w && y < o.y + o.h && o.y < y + h;
  GridRect at({int? x, int? y}) => GridRect(x ?? this.x, y ?? this.y, w, h);
  int get bottom => y + h;

  @override
  bool operator ==(Object o) => o is GridRect && o.x == x && o.y == y && o.w == w && o.h == h;
  @override
  int get hashCode => Object.hash(x, y, w, h);
  @override
  String toString() => 'GridRect($x,$y ${w}x$h)';
}

/// Dashboard-style grid layout for attachments: items never overlap; a moved
/// or resized item pushes the ones it lands on downward, then everything
/// floats up to close gaps ("gravity"). Pure and deterministic.
abstract final class GridLayout {
  static const maxH = 6;

  static GridRect clamp(GridRect r, int cols) {
    final w = r.w.clamp(1, cols);
    final h = r.h.clamp(1, maxH);
    return GridRect(r.x.clamp(0, cols - w), r.y < 0 ? 0 : r.y, w, h);
  }

  /// Gives every item a valid, non-overlapping rect. Items with a saved
  /// position keep it when possible; new ones fill the first free spot.
  static Map<String, GridRect> normalize(List<(String id, GridRect? saved, int w, int h)> items, int cols) {
    final out = <String, GridRect>{};
    final positioned = items.where((e) => e.$2 != null).toList()
      ..sort((a, b) => a.$2!.y != b.$2!.y ? a.$2!.y - b.$2!.y : a.$2!.x - b.$2!.x);
    for (final (id, saved, _, _) in positioned) {
      var r = clamp(saved!, cols);
      while (out.values.any(r.overlaps)) {
        r = r.at(y: r.y + 1);
      }
      out[id] = r;
    }
    for (final (id, _, w, h) in items.where((e) => e.$2 == null)) {
      out[id] = _firstFree(out.values, clamp(GridRect(0, 0, w, h), cols), cols);
    }
    return compact(out);
  }

  static GridRect _firstFree(Iterable<GridRect> taken, GridRect r, int cols) {
    for (var y = 0; ; y++) {
      for (var x = 0; x + r.w <= cols; x++) {
        final c = GridRect(x, y, r.w, r.h);
        if (!taken.any(c.overlaps)) return c;
      }
    }
  }

  /// Moves/resizes [id] to [target]; colliding items are pushed down, then
  /// the layout is compacted. The moved item wins its spot.
  static Map<String, GridRect> move(Map<String, GridRect> layout, String id, GridRect target, int cols) {
    final moved = clamp(target, cols);
    final out = <String, GridRect>{id: moved};
    final others = layout.entries.where((e) => e.key != id).toList()
      ..sort((a, b) => a.value.y != b.value.y ? a.value.y - b.value.y : a.value.x - b.value.x);
    for (final e in others) {
      var r = clamp(e.value, cols);
      while (out.values.any(r.overlaps)) {
        r = r.at(y: r.y + 1);
      }
      out[e.key] = r;
    }
    return compact(out, priority: id);
  }

  /// Floats every item up as far as it can go without overlapping items
  /// above it. [priority] is placed first among items on the same row.
  static Map<String, GridRect> compact(Map<String, GridRect> layout, {String? priority}) {
    final order = layout.entries.toList()
      ..sort((a, b) {
        if (a.value.y != b.value.y) return a.value.y - b.value.y;
        if (a.key == priority) return -1;
        if (b.key == priority) return 1;
        return a.value.x - b.value.x;
      });
    final out = <String, GridRect>{};
    for (final e in order) {
      var r = e.value;
      while (r.y > 0 && !out.values.any(r.at(y: r.y - 1).overlaps)) {
        r = r.at(y: r.y - 1);
      }
      out[e.key] = r;
    }
    return out;
  }

  static int height(Map<String, GridRect> layout) => layout.values.fold(0, (m, r) => r.bottom > m ? r.bottom : m);
}
