import '../../core/utils/text_normalizer.dart';
import 'organizer_contract.dart';
import 'transcript_gate.dart';

/// What a written note already says is still to do. A checklist needs no
/// guessing: an open box is a task, a ticked one is not. Only the other text
/// is worth asking a model about.
abstract final class NoteTasks {
  /// Splits the operations of a rich text document into the open boxes and
  /// the rest. Every line of the rest ends like a sentence, so the end of one
  /// can't be read together with the start of the next.
  static ({List<String> open, String prose}) read(List<Object?> ops) {
    final open = <String>[], prose = <String>[];
    final line = StringBuffer();
    void close(Object? attributes) {
      final text = line.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      line.clear();
      if (text.isEmpty) return;
      final a = attributes is Map ? attributes : const <Object?, Object?>{};
      if (a['list'] == 'checked' || a['code-block'] != null) return;
      if (a['list'] == 'unchecked') return open.add(text);
      prose.add(RegExp(r'[.!?؟:;؛…]$').hasMatch(text) ? text : '$text.');
    }

    for (final op in ops) {
      if (op is! Map || op['insert'] is! String) continue;
      final parts = (op['insert'] as String).split('\n');
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) close(op['attributes']);
        line.write(parts[i]);
      }
    }
    close(null);
    return (open: open, prose: prose.join(' '));
  }

  /// A box as a task: the day and time come from its words, and it is never
  /// left out, whatever it says.
  static OrganizedItem fromLine(String line, OrganizerContext context) {
    final found = OrganizerValidator(line, context).validate({
      'items': [
        {'quote': line, 'type': 'task', 'title': line, 'list': const <String>[]},
      ],
    }, TranscriptGate.check(line)).items;
    if (found.length == 1 && !found.single.kind.isNote) return found.single;
    return OrganizedItem(kind: OrganizedKind.task, title: line, quote: line, end: line.length);
  }

  /// [found] without what the boxes already say.
  static List<OrganizedItem> withoutRepeats(List<OrganizedItem> boxes, List<OrganizedItem> found) {
    final said = {for (final b in boxes) TextNormalizer.normalize(b.title)};
    return [
      for (final i in found)
        if (said.add(TextNormalizer.normalize(i.title))) i,
    ];
  }
}
