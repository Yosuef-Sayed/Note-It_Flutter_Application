import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;

import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';

/// What every rich text field in the app does the same way.
extension RichText on q.QuillController {
  /// Marks a paragraph as right to left when it starts in Arabic, and takes
  /// the mark away when it doesn't. Editors are always laid out left to
  /// right, so mixed notes read well paragraph by paragraph.
  void directLine(q.Line line) {
    if (_directionChange(line) case final change?) formatText(line.documentOffset, 0, change);
  }

  static q.Attribute<Object?>? _directionChange(q.Line line) {
    final dir = detectDirection(line.toPlainText());
    if (dir == null) return null;
    final want = dir == TextDirection.rtl;
    final has = line.style.attributes[q.Attribute.direction.key]?.value == 'rtl';
    return want == has ? null : (want ? q.Attribute.rtl : q.Attribute.clone(q.Attribute.direction, null));
  }

  void directAllLines() {
    final lines = <q.Line>[];
    void collect(Iterable<q.Node> nodes) {
      for (final n in nodes) {
        if (n is q.Line) lines.add(n);
        if (n is q.Block) collect(n.children);
      }
    }

    collect(document.root.children);
    // Marking a line can split the list it is in, so where the lines are is
    // written down first. Marks have no length: the places stay right.
    final places = [
      for (final l in lines)
        if (_directionChange(l) case final a?) (l.documentOffset, a),
    ];
    for (final (offset, change) in places) {
      formatText(offset, 0, change);
    }
  }

  /// Replaces the table at [offset], or takes it out when [table] is null.
  void updateTable(int offset, NoteTable? table) {
    if (table != null) {
      replaceText(offset, 1, q.BlockEmbed(NoteTable.embedType, table.encode()), null);
      return;
    }
    final len = offset + 2 <= document.length - 1 ? 2 : 1;
    replaceText(offset, len, '', TextSelection.collapsed(offset: offset));
  }

  /// The text with tables included and without the characters that stand for
  /// pictures and files.
  String get fullText {
    final out = StringBuffer();
    for (final op in document.toDelta().toList()) {
      if (op.data case final String s) {
        out.write(s);
      } else if (op.data case {NoteTable.embedType: final String data}) {
        out.write(NoteTable.decode(data)?.text ?? '');
      }
    }
    return '$out'.trim();
  }
}
