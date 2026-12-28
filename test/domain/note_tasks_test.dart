import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/domain/services/note_tasks.dart';
import 'package:nauta/domain/services/organizer_contract.dart';

/// Saturday 19 December 2026.
final _context = OrganizerContext(recordedAt: DateTime(2026, 12, 19, 14, 30));

Map<String, Object?> _text(String s) => {'insert': s};
Map<String, Object?> _end(String? list) => {
  'insert': '\n',
  if (list != null) 'attributes': {'list': list},
};

void main() {
  test('open boxes, ticked boxes and text are told apart', () {
    final r = NoteTasks.read([
      _text('Train on Thursday night, back on Sunday\nBook the train'),
      _end('checked'),
      _text('Boat to the '),
      {
        'insert': 'Nubian village',
        'attributes': {'bold': true},
      },
      _end('unchecked'),
      {
        'insert': {'attachment': 'x'},
      },
      _text('\nPack the camera'),
      _end('unchecked'),
      _text('One more thing'),
      _end('bullet'),
      _text('Done?\n'),
    ]);
    expect(r.open, ['Boat to the Nubian village', 'Pack the camera']);
    expect(r.prose, 'Train on Thursday night, back on Sunday. One more thing. Done?');
  });

  test('code and empty boxes ask for nothing', () {
    final r = NoteTasks.read([
      _text('call(bank)'),
      {
        'insert': '\n',
        'attributes': {'code-block': true},
      },
      _end('unchecked'),
    ]);
    expect(r.open, isEmpty);
    expect(r.prose, isEmpty);
  });

  test('an open box becomes a task in its own words, with its own day', () {
    final i = NoteTasks.fromLine('Call Ali on Friday at 5 pm', _context);
    expect((i.kind, i.title, i.date?.key, i.minute), (OrganizedKind.task, 'Call Ali', '2026-12-25', 17 * 60));
    expect(NoteTasks.fromLine('Boat to the Nubian village', _context).title, 'Boat to the Nubian village');
    expect(NoteTasks.fromLine('Boat to the Nubian village', _context).date, isNull);
    expect(NoteTasks.fromLine('احجز القطر بكرة', _context).date?.key, '2026-12-20');
  });

  test('a box is never dropped or turned into a note', () {
    for (final line in ['Write down my idea', 'Milk', '!', 'Yesterday I called Ali', 'فكرة التطبيق']) {
      final i = NoteTasks.fromLine(line, _context);
      expect(i.kind.isNote, isFalse, reason: line);
      expect(i.title, isNotEmpty, reason: line);
    }
  });
}
