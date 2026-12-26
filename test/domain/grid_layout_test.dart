import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/services/grid_layout.dart';

bool noOverlaps(Map<String, GridRect> l) {
  final v = l.values.toList();
  for (var i = 0; i < v.length; i++) {
    for (var j = i + 1; j < v.length; j++) {
      if (v[i].overlaps(v[j])) return false;
    }
  }
  return true;
}

void main() {
  const cols = 4;
  test('new items fill the first free spots in reading order', () {
    final l = GridLayout.normalize([('a', null, 2, 2), ('b', null, 2, 2), ('c', null, 2, 2)], cols);
    expect(l['a'], const GridRect(0, 0, 2, 2));
    expect(l['b'], const GridRect(2, 0, 2, 2));
    expect(l['c'], const GridRect(0, 2, 2, 2));
  });

  test('saved overlapping positions are repaired, never stacked', () {
    final l = GridLayout.normalize([
      ('a', const GridRect(0, 0, 2, 2), 2, 2),
      ('b', const GridRect(1, 1, 2, 2), 2, 2),
    ], cols);
    expect(noOverlaps(l), isTrue);
  });

  test('moving onto another item pushes it down; gravity closes gaps', () {
    var l = GridLayout.normalize([('a', null, 2, 2), ('b', null, 2, 2), ('c', null, 2, 2)], cols);
    l = GridLayout.move(l, 'c', const GridRect(0, 0, 2, 2), cols);
    expect(l['c'], const GridRect(0, 0, 2, 2));
    expect(l['a'], const GridRect(0, 2, 2, 2), reason: 'a pushed below c');
    expect(l['b'], const GridRect(2, 0, 2, 2), reason: 'b untouched');
    expect(noOverlaps(l), isTrue);
  });

  test('resizing wider pushes neighbours and stays within the grid', () {
    var l = GridLayout.normalize([('a', null, 2, 2), ('b', null, 2, 2)], cols);
    l = GridLayout.move(l, 'a', const GridRect(0, 0, 9, 3), cols);
    expect(l['a'], const GridRect(0, 0, 4, 3));
    expect(l['b']!.y, 3);
    expect(noOverlaps(l), isTrue);
  });

  test('random moves never overlap and never touch unrelated ids', () {
    var l = GridLayout.normalize([for (var i = 0; i < 8; i++) ('i$i', null, 1 + i % 3, 1 + i % 2)], cols);
    for (var k = 0; k < 200; k++) {
      final id = 'i${k % 8}';
      l = GridLayout.move(l, id, GridRect((k * 7) % 5 - 1, (k * 3) % 6, 1 + k % 4, 1 + k % 3), cols);
      expect(noOverlaps(l), isTrue);
      expect(l.length, 8);
      for (final r in l.values) {
        expect(r.x >= 0 && r.x + r.w <= cols, isTrue);
      }
    }
  });
}
