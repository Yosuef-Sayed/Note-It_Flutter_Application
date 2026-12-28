import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../privacy/private_space_view.dart';
import '../privacy/unlock_panel.dart';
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
    {'kind': 'code', 'folder': final String? folder} => _createCode(null, folder),
    {'kind': 'code', 'language': final String? language} => _createCode(language),
    {'kind': 'code'} => _createCode(null),
    final String id => _open(id),
    _ => null,
  };

  static Future<Note?> _open(String id) async {
    final n = await sl<NoteRepository>().getNote(id);
    if (n == null || !n.isSealed) return n;
    // Reached from outside the lists (a link, a voice result): come back
    // here once it's unlocked.
    Get.back<void>();
    if (await PrivacyGate.ensure()) unawaited(Get.toNamed<void>(Routes.note, arguments: id));
    return n;
  }

  static Future<Note?> _createCode(String? language, [String? folderId]) =>
      sl<NoteRepository>().create(kind: NoteKind.code, codeLanguage: language, folderId: folderId);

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
        if (n != null && n.isSealed) return const Scaffold(body: SizedBox.shrink());
        final editor = n != null && n.isCode ? CodeNoteView(note: n) : _editor;
        return n != null && n.isLocked ? PrivateScreen(note: true, child: editor) : editor;
      },
    );
  }
}
