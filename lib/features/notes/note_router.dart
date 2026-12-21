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
class NoteRouter extends StatelessWidget {
  const NoteRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final args = Get.arguments;
    final repo = sl<NoteRepository>();
    if (args is Map && args['kind'] == 'code') {
      return FutureBuilder<Note>(
        future: repo.create(kind: NoteKind.code, codeLanguage: args['language'] as String?),
        builder: (_, s) => s.hasData ? CodeNoteView(note: s.data!) : const Scaffold(body: SizedBox.shrink()),
      );
    }
    if (args is String) {
      return FutureBuilder<Note?>(
        future: repo.getNote(args),
        builder: (_, s) {
          if (s.connectionState != ConnectionState.done) return const Scaffold(body: SizedBox.shrink());
          final n = s.data;
          if (n != null && n.isCode) return CodeNoteView(note: n);
          return const NoteEditorView();
        },
      );
    }
    return const NoteEditorView();
  }
}
