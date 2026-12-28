import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_quill/quill_delta.dart';

/// Moves an attachment through the text of a note as one single change: one
/// step for Undo, and the cursor stays where it was in the text.
abstract final class AttachmentMoves {
  static bool _isBreak(String text, int i) => i >= 0 && i < text.length && text[i] == '\n';

  /// The attributes of the line [offset] is in. They sit on its line break.
  static Map<String, dynamic>? lineAttributes(Delta doc, int offset) {
    var i = 0;
    for (final op in doc.toList()) {
      if (op.data case final String s) {
        final at = s.indexOf('\n', (offset - i).clamp(0, s.length));
        if (at >= 0) return op.attributes;
      }
      i += op.length ?? 0;
    }
    return null;
  }

  /// Ordinary paragraphs can be parted at a line; a list item, a heading or a
  /// block of code would turn into two.
  static bool canPart(Map<String, dynamic>? line) =>
      line == null || !['list', 'header', 'code-block'].any(line.containsKey);

  /// Whether the attachment at [at] has a line of its own.
  static bool standsAlone(String text, int at) => (at == 0 || _isBreak(text, at - 1)) && _isBreak(text, at + 1);

  /// Takes out what is at [at]. With [rejoin], the two halves of a paragraph
  /// that was parted for it become one again.
  static Delta takeOut(q.Document doc, int at, {bool rejoin = false}) {
    final text = doc.toPlainText();
    final alone = standsAlone(text, at);
    if (rejoin && alone && at > 0 && at + 2 < doc.length) {
      return Delta()
        ..retain(at - 1)
        ..delete(3);
    }
    // Its line break goes too, unless it is the last one of the note.
    return Delta()
      ..retain(at)
      ..delete(alone && at + 2 <= doc.length - 1 ? 2 : 1);
  }

  /// Puts [embed] on a line of its own at [to], or after the last line.
  static Delta putIn(Delta doc, String text, q.BlockEmbed embed, int? to) {
    final d = Delta();
    final last = text.length - 1;
    if (to == null || to > last || (to == last && last > 0 && !_isBreak(text, last - 1))) {
      final empty = last == 0 || _isBreak(text, last - 1);
      final attributes = lineAttributes(doc, last);
      d.retain(last);
      if (!empty) d.insert('\n', attributes);
      d
        ..insert(embed.toJson())
        ..insert('\n');
      // No empty checkbox or bullet after a picture at the end of the note.
      final side = {'direction', 'align'};
      final plain = {
        for (final k in attributes?.keys ?? const <String>[])
          if (!side.contains(k)) k: null,
      };
      if (plain.isNotEmpty) d.retain(1, plain);
      return d;
    }
    var at = to;
    var part = !(at == 0 || _isBreak(text, at - 1));
    final attributes = part ? lineAttributes(doc, at) : null;
    if (part && !canPart(attributes)) {
      while (at > 0 && !_isBreak(text, at - 1)) {
        at--;
      }
      part = false;
    }
    if (at > 0) d.retain(at);
    if (part) d.insert('\n', attributes);
    return d
      ..insert(embed.toJson())
      ..insert('\n');
  }

  /// From [from] (null when it isn't in the text yet) to [to] (null for the
  /// end). Null when it is there already.
  static Delta? move(q.Document doc, q.BlockEmbed embed, {int? from, int? to, bool rejoin = false}) {
    final text = doc.toPlainText();
    if (from == null) return putIn(doc.toDelta(), text, embed, to);
    if (to != null && standsAlone(text, from) && to >= from && to <= from + 2) return null;
    final out = takeOut(doc, from, rejoin: rejoin);
    final rest = q.Document.fromDelta(doc.toDelta().compose(out));
    final target = to == null ? null : out.transformPosition(to);
    return out.compose(putIn(rest.toDelta(), rest.toPlainText(), embed, target));
  }
}
