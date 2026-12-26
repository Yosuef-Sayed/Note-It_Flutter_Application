import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import 'code/code_note_view.dart';
import 'note_editor_view.dart';

/// Opens the right editor for a note: rich text or code. Arguments:
/// a note id (String), `{'kind': 'code'}` for a new code note, or null for a
/// new rich note.
class NoteRouter extends StatefulWidget {
  const NoteRouter({super.key});
  @override
  State<NoteRouter> createState() => _NoteRouterState();
}

class _NoteRouterState extends State<NoteRouter> {
  /// Decided once, when the screen opens. `Get.arguments` changes whenever a
  /// sheet or another page opens on top, so reading it during a rebuild could
  /// replace the open note with an empty editor or create a second code note.
  late final Future<Note?>? _note = switch (Get.arguments) {
    {'kind': 'code', 'language': final String? language} => _createCode(language),
    {'kind': 'code'} => _createCode(null),
    final String id => sl<NoteRepository>().getNote(id),
    _ => null,
  };

  static Future<Note?> _createCode(String? language) =>
      sl<NoteRepository>().create(kind: NoteKind.code, codeLanguage: language);

  /// Captures its own argument when it is created.
  late final Widget _editor = const NoteEditorView();

  @override
  Widget build(BuildContext context) {
    if (_note == null) return _editor;
    return FutureBuilder<Note?>(
      future: _note,
      builder: (_, s) {
        if (s.connectionState != ConnectionState.done) return const Scaffold(body: SizedBox.shrink());
        final n = s.data;
        return n != null && n.isCode ? CodeNoteView(note: n) : _editor;
      },
    );
  }
}
