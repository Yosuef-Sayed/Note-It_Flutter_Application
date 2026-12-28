import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_quill/quill_delta.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/services/settings_service.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../privacy/vault_service.dart';
import '../synchronization/sync_service.dart';
import 'attachment_moves.dart';
import 'rich_text.dart';

/// Panels that open above the keyboard without taking focus from the text.
enum EditorPanel { none, ai, size }

/// The few note properties that affect the whole editor surface. Kept apart
/// from the note itself so autosaves and typing don't rebuild the screen.
typedef EditorLook = ({int tint, int? color, double fontSize, bool exists});

class NoteEditorController extends GetxController {
  NoteEditorController(this.initialId, {this.folderId});

  /// null = new note (created lazily on first content).
  final String? initialId;

  /// Where a new note is filed.
  final String? folderId;

  /// Embed type for an attachment placed between lines of text.
  static const embedType = 'attachment';

  final _repo = sl<NoteRepository>();
  final _files = sl<AttachmentRepository>();
  final _settings = Get.find<SettingsService>();
  final _sync = Get.find<SyncService>();

  final note = Rxn<Note>();
  final look = Rx<EditorLook>((tint: 0, color: null, fontSize: 16, exists: false));
  final loading = true.obs;
  final titleDir = Rxn<TextDirection>();
  final words = 0.obs;
  final panel = EditorPanel.none.obs;

  /// Attachments by id, and which of them are placed inside the text.
  final attachments = <String, Attachment>{}.obs;
  final embedded = <String>{}.obs;

  final title = TextEditingController();
  late q.QuillController quill;
  final focus = FocusNode();
  final scroll = ScrollController();
  final editorScroll = ScrollController();
  final editorKey = GlobalKey<q.EditorState>();

  Timer? _debounce;
  Timer? _stats;
  StreamSubscription<q.DocChange>? _docSub;
  StreamSubscription<Note?>? _noteSub;
  StreamSubscription<List<Attachment>>? _fileSub;
  late final AppLifecycleListener _lifecycle;
  bool _createdHere = false;
  bool _dirty = false;

  @override
  void onInit() {
    super.onInit();
    quill = q.QuillController.basic();
    // Nothing typed is lost if the app is closed within the autosave delay.
    _lifecycle = AppLifecycleListener(onInactive: save, onPause: save);
    VaultService.to.beforeLock.add(save);
    _look();
    _load();
  }

  void _look() {
    final n = note.value;
    // Rx skips notification when the value is equal.
    look.value = (
      tint: n?.tint ?? 0,
      color: n?.cardColor,
      fontSize: n?.fontSize ?? _settings.editorFontSize.value,
      exists: n != null,
    );
  }

  Future<void> _load() async {
    Note? n;
    if (initialId != null) n = await _repo.getNote(initialId!);
    if (n != null) {
      title.text = n.title;
      final placeholder = quill;
      quill = q.QuillController(document: _docFrom(n), selection: const TextSelection.collapsed(offset: 0));
      placeholder.dispose();
      quill.directAllLines();
      _attach(n);
    } else if (Get.locale?.languageCode == 'ar') {
      // An empty doc in an Arabic UI starts as an RTL paragraph.
      quill.document.format(0, 0, q.Attribute.rtl);
    }
    titleDir.value = detectDirection(title.text);
    _refreshStats();
    title.addListener(_onTitle);
    _docSub = quill.document.changes.listen(_onBody);
    loading.value = false;
  }

  void _attach(Note n) {
    note.value = n;
    _sync.noteOpened(n.id);
    _look();
    _noteSub?.cancel();
    // Keep metadata (pin, folder, tags, tint) in sync with edits made from
    // sheets while the editor stays open.
    _noteSub = _repo.watchNote(n.id).listen((v) {
      if (v == null) return;
      note.value = v;
      _look();
    });
    _fileSub?.cancel();
    _fileSub = _files.watchFor(AttachmentOwner.note, n.id).listen((list) {
      attachments.assignAll({for (final a in list) a.id: a});
    });
  }

  q.Document _docFrom(Note n) {
    if (n.body.isNotEmpty) {
      try {
        final data = jsonDecode(n.body);
        if (data is List && data.isNotEmpty) return q.Document.fromJson(data);
      } catch (_) {
        // Corrupt delta: fall back to the plain-text projection.
      }
    }
    final doc = q.Document();
    if (n.plainText.isNotEmpty) doc.insert(0, n.plainText);
    return doc;
  }

  void _onTitle() {
    titleDir.value = detectDirection(title.text);
    _schedule();
  }

  void _onBody(q.DocChange e) {
    // Several paragraphs at once (a paste) each need a look, not only the
    // one the cursor ends up in.
    final many = e.change.toList().any(
      (op) => switch (op.data) {
        final String s when op.isInsert => s.length > 1 && s.contains('\n'),
        _ => false,
      },
    );
    many ? quill.directAllLines() : _autoDirection();
    _stats?.cancel();
    _stats = Timer(const Duration(milliseconds: 250), _refreshStats);
    _schedule();
  }

  void _refreshStats() {
    final text = plainText;
    words.value = text.isEmpty ? 0 : RegExp(r'\S+').allMatches(text).length;
    final ids = {
      for (final op in quill.document.toDelta().toList())
        if (op.data case {embedType: final String id}) id,
    };
    if (ids.length != embedded.length || !embedded.containsAll(ids)) {
      embedded
        ..clear()
        ..addAll(ids);
      embedded.refresh();
    }
  }

  /// Text without the placeholder characters that stand for attachments.
  /// Tables count with their cells, so search finds them.
  String get plainText => quill.fullText;

  /// Tags the paragraph under the cursor as RTL when it starts with Arabic
  /// (and untags it when it starts with Latin), so mixed notes lay out
  /// paragraph-by-paragraph. The editor itself is always laid out LTR.
  void _autoDirection() {
    final sel = quill.selection;
    if (!sel.isValid) return;
    final offset = sel.baseOffset.clamp(0, quill.document.length - 1);
    final node = quill.document.queryChild(offset).node;
    if (node is q.Line) quill.directLine(node);
  }

  void _schedule() {
    _dirty = true;
    if (note.value?.isLocked ?? false) VaultService.to.used();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), save);
  }

  Future<void>? _saving;

  /// Writes pending edits. Calls never overlap, so a new note can't be
  /// created twice by an autosave racing a tap on "attach".
  Future<void> save() async {
    while (_saving != null) {
      await _saving;
    }
    _debounce?.cancel();
    if (!_dirty || isClosed) return;
    _dirty = false;
    final job = _write(create: false);
    _saving = job;
    try {
      await job;
    } finally {
      _saving = null;
    }
  }

  Future<void> _write({required bool create}) async {
    final body = jsonEncode(quill.document.toDelta().toJson());
    final plain = plainText;
    final t = title.text.trim();
    final n = note.value;
    if (n == null) {
      if (!create && t.isEmpty && plain.isEmpty) return;
      final made = await _repo.create(title: t, body: body, plainText: plain, folderId: folderId);
      _createdHere = true;
      if (!isClosed) _attach(made);
      return;
    }
    await _repo.save(n.copyWith(title: t, body: body, plainText: plain));
  }

  Future<void> restoreRevision(NoteRevision r) async {
    final n = note.value;
    if (n == null) return;
    await save();
    // The current text becomes a version too, so restoring is reversible.
    await _repo.snapshot(n.id);
    _docSub?.cancel();
    title.text = r.title;
    quill.document = _docFrom(n.copyWith(body: r.body, plainText: r.plainText));
    _docSub = quill.document.changes.listen(_onBody);
    _refreshStats();
    _dirty = true;
    await save();
    Toast.show('version_restored'.tr);
  }

  /// Makes sure the note exists (even if still empty) - needed before
  /// attaching files to a brand-new note.
  Future<Note> ensureNote() async {
    await save();
    if (note.value == null) {
      final job = _write(create: true);
      _saving = job;
      try {
        await job;
      } finally {
        _saving = null;
      }
    }
    return note.value!;
  }

  // ------------------------------------------------- attachments in the text

  /// Places attachments on their own line at the cursor (or at the end).
  void insertAttachments(Iterable<String> ids) {
    final sel = quill.selection;
    var at = sel.isValid ? sel.end : quill.document.length - 1;
    at = at.clamp(0, quill.document.length - 1);
    for (final id in ids) {
      at = _insertEmbed(at, id);
    }
    quill.updateSelection(
      TextSelection.collapsed(offset: at.clamp(0, quill.document.length - 1)),
      q.ChangeSource.local,
    );
    _refreshStats();
  }

  // ----------------------------------------------------------------- tables

  int get _cursor {
    final sel = quill.selection;
    return (sel.isValid ? sel.end : quill.document.length - 1).clamp(0, quill.document.length - 1);
  }

  void insertTable(NoteTable table) {
    final at = _insertBlock(_cursor, q.BlockEmbed(NoteTable.embedType, table.encode()));
    quill.updateSelection(
      TextSelection.collapsed(offset: at.clamp(0, quill.document.length - 1)),
      q.ChangeSource.local,
    );
  }

  /// Adds rich text from elsewhere (a scanned page) at the cursor.
  void insertDelta(List<Map<String, Object?>> ops) {
    var at = _cursor;
    final text = quill.document.toPlainText();
    if (at > 0 && text[at - 1] != '\n') {
      quill.replaceText(at, 0, '\n', null);
      at++;
    }
    final added = Delta.fromJson(ops);
    quill.compose(
      (Delta()..retain(at)).concat(added),
      TextSelection.collapsed(offset: at + added.length),
      q.ChangeSource.local,
    );
    quill.directAllLines();
    _refreshStats();
  }

  /// Inserts one attachment on its own line; returns the offset just after it.
  int _insertEmbed(int at, String id) => _insertBlock(at, q.BlockEmbed(embedType, id));

  int _insertBlock(int at, q.BlockEmbed block) {
    final text = quill.document.toPlainText();
    var i = at;
    if (i > 0 && i <= text.length && text[i - 1] != '\n') {
      quill.replaceText(i, 0, '\n', null);
      i++;
    }
    quill.replaceText(i, 0, block, null);
    quill.replaceText(i + 1, 0, '\n', TextSelection.collapsed(offset: i + 2));
    // Dropped into a checklist, quote or heading, the new line takes on that
    // style; a picture with a checkbox beside it makes no sense. Nor does an
    // empty checkbox after one at the end of the note.
    _plainLine(i);
    if (i + 2 == quill.document.length - 1) _plainLine(i + 2);
    return i + 2;
  }

  void _plainLine(int at) {
    for (final a in quill.document.collectStyle(at, 1).attributes.values.toList()) {
      final direction = a.key == q.Attribute.direction.key || a.key == q.Attribute.align.key;
      if (a.scope == q.AttributeScope.block && !direction) quill.formatText(at, 1, q.Attribute.clone(a, null));
    }
  }

  int? _offsetOf(String id) {
    var i = 0;
    for (final op in quill.document.toDelta().toList()) {
      if (op.data case {embedType: final String v} when v == id) return i;
      i += op.length ?? 0;
    }
    return null;
  }

  /// Paragraphs parted to make room for an attachment, with the text on both
  /// sides, so they become one again when it moves on. Only for as long as
  /// the note is open: later the parts may well be meant as they are.
  final _parted = <String, (String, String)>{};

  (String, String) _around(String text, int before, int after) => (
    text.substring((before - 24).clamp(0, before), before),
    text.substring(after, (after + 24).clamp(after, text.length)),
  );

  bool _wasParted(String id, int at) {
    final text = quill.document.toPlainText();
    return AttachmentMoves.standsAlone(text, at) && at > 0 && _parted[id] == _around(text, at - 1, at + 2);
  }

  /// Takes the attachment out of the text (the file stays on the note).
  void removeFromText(String id) {
    final at = _offsetOf(id);
    if (at == null) return;
    quill.compose(
      AttachmentMoves.takeOut(quill.document, at, rejoin: _wasParted(id, at)),
      quill.selection,
      q.ChangeSource.local,
    );
    _parted.remove(id);
    _refreshStats();
  }

  /// Drag and drop: moves an attachment to [to] in the document, the start of
  /// a line on screen, or below the last line without one.
  void moveAttachment(String id, int? to) {
    final from = _offsetOf(id);
    final change = AttachmentMoves.move(
      quill.document,
      q.BlockEmbed(embedType, id),
      from: from,
      to: to,
      rejoin: from != null && _wasParted(id, from),
    );
    if (change == null) return;
    final parts = to != null && _parts(to);
    quill.compose(change, quill.selection, q.ChangeSource.local);
    _parted.remove(id);
    final at = _offsetOf(id);
    if (parts && at != null && at > 0) _parted[id] = _around(quill.document.toPlainText(), at - 1, at + 2);
    _refreshStats();
  }

  /// Whether [offset] is inside a paragraph that may be parted there.
  bool _parts(int offset) {
    final text = quill.document.toPlainText();
    return offset > 0 &&
        offset < text.length - 1 &&
        text[offset - 1] != '\n' &&
        text[offset] != '\n' &&
        AttachmentMoves.canPart(AttachmentMoves.lineAttributes(quill.document.toDelta(), offset));
  }

  /// Whether dropping it at [to] would change nothing.
  bool isAt(String id, int? to) {
    final from = _offsetOf(id);
    if (from == null) return false;
    final text = quill.document.toPlainText();
    if (!AttachmentMoves.standsAlone(text, from)) return false;
    if (to == null) return from + 2 >= text.length - 1;
    return to >= from && to <= from + 2;
  }

  // The lines on screen: a long paragraph has several. An offset's caret says
  // which one it is on, and that only ever goes down as the text goes on,
  // whatever mix of directions it is written in.
  double _lineTop(q.RenderEditor e, int offset) => e.getLocalRectForCaret(TextPosition(offset: offset)).top;

  /// The first offset in [from]..[to] whose line starts below [y].
  int _firstBelow(q.RenderEditor e, double y, int from, int to) {
    var a = from, b = to;
    while (a < b) {
      final m = (a + b) ~/ 2;
      _lineTop(e, m) > y ? b = m : a = m + 1;
    }
    return a;
  }

  /// The gap between two lines on screen that is closest to [finger], as the
  /// offset of the line after it. Null for the end of the note.
  int? gapAt(q.RenderEditor e, Offset finger) {
    final text = quill.document.toPlainText();
    final y = e.globalToLocal(finger).dy;
    final p = e.getPositionForOffset(finger);
    final at = p.offset.clamp(0, text.length - 1);
    var start = at;
    while (start > 0 && text[start - 1] != '\n') {
      start--;
    }
    final end = text.indexOf('\n', at);
    final position = TextPosition(offset: at, affinity: p.affinity);
    final top = e.getLocalRectForCaret(position).top;
    final height = e.preferredLineHeight(position);
    final int to;
    if (!AttachmentMoves.canPart(AttachmentMoves.lineAttributes(quill.document.toDelta(), at))) {
      final from = _lineTop(e, start);
      final until = _lineTop(e, end) + e.preferredLineHeight(TextPosition(offset: end));
      to = y < (from + until) / 2 ? start : end + 1;
    } else if (y < top + height / 2) {
      to = _firstBelow(e, top - height / 2, start, at);
    } else {
      final next = _firstBelow(e, top + height / 2, at, end + 1);
      to = next > end ? end + 1 : next;
    }
    return to >= text.length ? null : to;
  }

  /// Where to draw the gap before the line at [to].
  double gapY(q.RenderEditor e, int to) {
    final top = _lineTop(e, to);
    if (to == 0) return top;
    final above = TextPosition(offset: to - 1);
    return (e.getLocalRectForCaret(above).top + e.preferredLineHeight(above) + top) / 2;
  }

  Future<void> deleteAttachment(String id) async {
    removeFromText(id);
    await save();
    await _files.delete(id);
  }

  // ----------------------------------------------------------------- misc

  /// Puts the cursor at the end of the text (tap on empty writing space).
  void focusEnd() {
    final end = quill.document.length - 1;
    quill.updateSelection(TextSelection.collapsed(offset: end), q.ChangeSource.local);
    focus.requestFocus();
  }

  Future<void> setFontSize(double? size) async {
    final n = await ensureNote();
    await _repo.save(n.copyWith(fontSize: size, clearFontSize: size == null));
  }

  Future<void> close() async {
    await save();
    final n = note.value;
    if (n == null || title.text.trim().isNotEmpty || plainText.isNotEmpty || attachments.isNotEmpty) return;
    // Empty notes aren't kept. One that used to have content goes to Trash,
    // where it can still be recovered with its history.
    final files = await _files.watchFor(AttachmentOwner.note, n.id).first;
    if (files.isNotEmpty) return;
    final hadContent = !_createdHere && (await _repo.revisions(n.id)).isNotEmpty;
    hadContent ? await _repo.trash(n.id) : await _repo.deleteForever(n.id);
  }

  @override
  void onClose() {
    if (note.value case final n?) _sync.noteClosed(n.id);
    _lifecycle.dispose();
    VaultService.to.beforeLock.remove(save);
    _debounce?.cancel();
    _stats?.cancel();
    _docSub?.cancel();
    _noteSub?.cancel();
    _fileSub?.cancel();
    title.removeListener(_onTitle);
    title.dispose();
    quill.dispose();
    focus.dispose();
    scroll.dispose();
    editorScroll.dispose();
    super.onClose();
  }
}
