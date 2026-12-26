import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/services/settings_service.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../ai_assistant/note_ai_tools.dart';
import '../attachments/attachment_board.dart';
import '../attachments/attachment_strip.dart';
import '../shared/stores.dart';
import 'note_actions.dart';
import 'note_history_sheet.dart';

class NoteEditorController extends GetxController {
  NoteEditorController(this.initialId);
  final String? initialId;

  final _repo = sl<NoteRepository>();
  final note = Rxn<Note>();
  final loading = true.obs;
  final titleDir = Rxn<TextDirection>();
  final words = 0.obs;
  final title = TextEditingController();
  late q.QuillController quill;
  final focus = FocusNode();
  Timer? _debounce;
  StreamSubscription<q.DocChange>? _docSub;
  StreamSubscription<Note?>? _noteSub;
  bool _createdHere = false;
  bool _dirty = false;

  @override
  void onInit() {
    super.onInit();
    quill = q.QuillController.basic();
    _load();
  }

  Future<void> _load() async {
    Note? n;
    if (initialId != null) n = await _repo.getNote(initialId!);
    if (n != null) {
      note.value = n;
      title.text = n.title;
      final placeholder = quill;
      quill = q.QuillController(document: _docFrom(n), selection: const TextSelection.collapsed(offset: 0));
      placeholder.dispose();
      _applyAllDirections();
      _watch(n.id);
    } else {
      // An empty doc in an Arabic UI starts as an RTL paragraph.
      if (Get.locale?.languageCode == 'ar') {
        quill.document.format(0, 0, q.Attribute.rtl);
      }
    }
    titleDir.value = detectDirection(title.text);
    words.value = _countWords(quill.document.toPlainText());
    title.addListener(_onTitle);
    _docSub = quill.document.changes.listen((_) => _onBody());
    loading.value = false;
  }

  void _watch(String id) {
    _noteSub?.cancel();
    // Keep metadata (pin, folder, tags, tint) in sync with edits made from
    // sheets while the editor stays open.
    _noteSub = _repo.watchNote(id).listen((n) {
      if (n != null) note.value = n;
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

  void _onBody() {
    _autoDirection();
    words.value = _countWords(quill.document.toPlainText());
    _schedule();
  }

  static int _countWords(String s) => s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;

  /// Tags the paragraph under the cursor as RTL when it starts with Arabic
  /// (and untags it when it starts with Latin), so mixed notes lay out
  /// paragraph-by-paragraph. The editor itself is always laid out LTR.
  void _autoDirection() {
    final sel = quill.selection;
    if (!sel.isValid) return;
    final offset = sel.baseOffset.clamp(0, quill.document.length - 1);
    final node = quill.document.queryChild(offset).node;
    if (node is q.Line) _directLine(node);
  }

  void _directLine(q.Line line) {
    final dir = detectDirection(line.toPlainText());
    if (dir == null) return;
    final want = dir == TextDirection.rtl;
    final has = line.style.attributes[q.Attribute.direction.key]?.value == 'rtl';
    if (want != has) {
      quill.formatText(line.documentOffset, 0, want ? q.Attribute.rtl : q.Attribute.clone(q.Attribute.direction, null));
    }
  }

  void _applyAllDirections() {
    void visit(q.Node n) {
      if (n is q.Line) {
        _directLine(n);
      } else if (n is q.Block) {
        for (final c in n.children) {
          visit(c);
        }
      }
    }

    for (final c in quill.document.root.children.toList()) {
      visit(c);
    }
  }

  void _schedule() {
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), save);
  }

  Future<void> save() async {
    _debounce?.cancel();
    if (!_dirty) return;
    _dirty = false;
    final body = jsonEncode(quill.document.toDelta().toJson());
    final plain = quill.document.toPlainText().trim();
    final t = title.text.trim();
    var n = note.value;
    if (n == null) {
      if (t.isEmpty && plain.isEmpty) return;
      n = await _repo.create(title: t, body: body, plainText: plain);
      _createdHere = true;
      note.value = n;
      _watch(n.id);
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
    final doc = _docFrom(n.copyWith(body: r.body, plainText: r.plainText));
    quill.document = doc;
    _docSub = quill.document.changes.listen((_) => _onBody());
    _dirty = true;
    await save();
    Toast.show('version_restored'.tr);
  }

  /// Makes sure the note exists (even if still empty) — needed before
  /// attaching files to a brand-new note.
  Future<Note> ensureNote() async {
    _dirty = true;
    await save();
    final existing = note.value;
    if (existing != null) return existing;
    final n = await _repo.create(
      title: title.text.trim(),
      body: jsonEncode(quill.document.toDelta().toJson()),
      plainText: quill.document.toPlainText().trim(),
    );
    _createdHere = true;
    note.value = n;
    _watch(n.id);
    return n;
  }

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
    // Don't leave empty notes behind when the user opened and left —
    // unless they attached something.
    if (n != null && _createdHere && title.text.trim().isEmpty && quill.document.toPlainText().trim().isEmpty) {
      final files = await sl<AttachmentRepository>().watchFor(AttachmentOwner.note, n.id).first;
      if (files.isEmpty) await _repo.deleteForever(n.id);
    }
  }

  @override
  void onClose() {
    _debounce?.cancel();
    _docSub?.cancel();
    _noteSub?.cancel();
    title.removeListener(_onTitle);
    title.dispose();
    quill.dispose();
    focus.dispose();
    super.onClose();
  }
}

class NoteEditorView extends StatelessWidget {
  const NoteEditorView({super.key});

  @override
  Widget build(BuildContext context) {
    final id = Get.arguments as String?;
    final tag = id ?? 'new-${DateTime.now().microsecondsSinceEpoch}';
    final c = Get.put(NoteEditorController(id), tag: tag);
    final t = context.tokens;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await c.close();
        Get.back();
      },
      child: Obx(() {
        final n = c.note.value;
        final bg = n == null ? t.paper : (n.tint == 0 ? t.paper : t.noteTint(n.tint));
        final settings = Get.find<SettingsService>();
        final fontSize = n?.fontSize ?? settings.editorFontSize.value;
        return Scaffold(
          backgroundColor: bg,
          appBar: AppBar(
            backgroundColor: bg,
            leading: BackButton(
              onPressed: () async {
                await c.close();
                Get.back();
              },
            ),
            actions: [
              if (n != null) ...[
                IconButton(
                  tooltip: n.isPinned ? 'unpin'.tr : 'pin'.tr,
                  icon: Icon(
                    n.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    color: n.isPinned ? t.accent : null,
                  ),
                  onPressed: () => sl<NoteRepository>().setPinned(n.id, !n.isPinned),
                ),
                IconButton(
                  tooltip: 'history'.tr,
                  icon: const Icon(Icons.history_rounded),
                  onPressed: () => NoteHistorySheet.show(n.id, c.restoreRevision),
                ),
                IconButton(
                  tooltip: 'more'.tr,
                  icon: const Icon(Icons.more_horiz_rounded),
                  onPressed: () async {
                    await c.save();
                    NoteActions.sheet(c.note.value!, fromEditor: true);
                  },
                ),
              ],
            ],
          ),
          body: c.loading.value
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
                        children: [
                          TextField(
                            controller: c.title,
                            autofocus: n == null,
                            textDirection: c.titleDir.value,
                            style: context.text.headlineLarge,
                            maxLines: null,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => c.focus.requestFocus(),
                            decoration: InputDecoration(
                              hintText: 'note_title_hint'.tr,
                              hintStyle: context.text.headlineLarge?.copyWith(color: t.inkFaint),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: Gap.sm),
                            ),
                          ),
                          _MetaRow(controller: c),
                          const SizedBox(height: Gap.md),
                          Stack(
                            children: [
                              if (settings.notebookLines.value)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: NotebookLinesPainter(
                                        spacing: fontSize * 1.6,
                                        color: t.ink.withValues(alpha: t.isDark ? 0.08 : 0.07),
                                      ),
                                    ),
                                  ),
                                ),
                              Directionality(
                                // See _autoDirection: lines carry their own direction.
                                textDirection: TextDirection.ltr,
                                child: q.QuillEditor(
                                  controller: c.quill,
                                  focusNode: c.focus,
                                  scrollController: ScrollController(),
                                  config: q.QuillEditorConfig(
                                    placeholder: 'note_body_hint'.tr,
                                    scrollable: false,
                                    expands: false,
                                    padding: EdgeInsets.zero,
                                    autoFocus: false,
                                    customStyles: _styles(context, fontSize),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // Tapping empty writing space continues the text.
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: c.focusEnd,
                            child: SizedBox(
                              height: 220,
                              child: settings.notebookLines.value
                                  ? CustomPaint(
                                      painter: NotebookLinesPainter(
                                        spacing: fontSize * 1.6,
                                        color: t.ink.withValues(alpha: t.isDark ? 0.08 : 0.07),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: Gap.xl),
                          if (n != null) AttachmentBoard(owner: AttachmentOwner.note, ownerId: n.id),
                        ],
                      ),
                    ),
                    _EditorToolbar(controller: c),
                  ],
                ),
        );
      }),
    );
  }

  q.DefaultStyles _styles(BuildContext context, double fontSize) {
    final t = context.tokens;
    final base = context.text.bodyLarge!.copyWith(height: 1.6, color: t.ink, fontSize: fontSize);
    q.DefaultTextBlockStyle block(TextStyle s, double top) => q.DefaultTextBlockStyle(
      s,
      const q.HorizontalSpacing(0, 0),
      q.VerticalSpacing(top, 4),
      const q.VerticalSpacing(0, 0),
      null,
    );
    return q.DefaultStyles(
      paragraph: block(base, 2),
      placeHolder: block(base.copyWith(color: t.inkFaint), 0),
      h1: block(context.text.headlineMedium!, 14),
      h2: block(context.text.headlineSmall!, 12),
      h3: block(context.text.titleLarge!, 10),
      quote: q.DefaultTextBlockStyle(
        base.copyWith(color: t.inkSoft, fontStyle: FontStyle.italic),
        const q.HorizontalSpacing(0, 0),
        const q.VerticalSpacing(6, 6),
        const q.VerticalSpacing(0, 0),
        BoxDecoration(
          border: BorderDirectional(start: BorderSide(color: t.accent, width: 3)),
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.controller});
  final NoteEditorController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = controller.note.value;
    final org = Get.find<OrganizationStore>();
    final folder = org.folder(n?.folderId);
    return Wrap(
      spacing: Gap.sm,
      runSpacing: Gap.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          n == null ? Fmt.headerDate(DateTime.now()) : 'edited_at'.trWith({'time': Fmt.ago(n.updatedAt)}),
          style: context.text.labelSmall,
        ),
        Text('· ${'words'.trWith({'count': controller.words.value})}', style: context.text.labelSmall),
        if (folder != null) MetaPill(label: folder.name, color: Color(folder.color), filled: true),
        if (n != null)
          for (final id in n.tagIds)
            if (org.tag(id) case final tag?) MetaPill(label: '#${tag.name}', color: Color(tag.color)),
        if (n?.isFavorite ?? false) Icon(Icons.star_rounded, size: 16, color: t.warning),
      ],
    );
  }
}

/// On-brand formatting bar: headings, lists, checklist, quote, direction,
/// plus attach and AI tools.
class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({required this.controller});
  final NoteEditorController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final quill = controller.quill;
    return Container(
      decoration: BoxDecoration(
        color: t.raised,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: quill,
          builder: (context, _) {
            final attrs = quill.getSelectionStyle().attributes;
            bool on(q.Attribute a) => attrs[a.key]?.value == a.value;
            void toggle(q.Attribute a) => quill.formatSelection(on(a) ? q.Attribute.clone(a, null) : a);
            Widget btn(IconData icon, String tip, q.Attribute a) =>
                _ToolBtn(icon: icon, tooltip: tip.tr, active: on(a), onTap: () => toggle(a));
            return SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                children: [
                  _ToolBtn(
                    icon: Icons.auto_awesome_rounded,
                    tooltip: 'ai_tools'.tr,
                    accent: true,
                    onTap: () async {
                      final n = await controller.ensureNote();
                      NoteAiTools.sheet(n, quill: controller.quill);
                    },
                  ),
                  _ToolBtn(
                    icon: Icons.attach_file_rounded,
                    tooltip: 'attach_file'.tr,
                    onTap: () async {
                      final n = await controller.ensureNote();
                      await AttachmentStrip.pickAndAttach(AttachmentOwner.note, n.id);
                    },
                  ),
                  _ToolBtn(
                    icon: Icons.format_size_rounded,
                    tooltip: 'note_text_size'.tr,
                    onTap: () => _FontSizeSheet.show(controller),
                  ),
                  const _Divider(),
                  btn(Icons.title_rounded, 'heading', q.Attribute.h2),
                  btn(Icons.format_bold_rounded, 'bold', q.Attribute.bold),
                  btn(Icons.format_italic_rounded, 'italic', q.Attribute.italic),
                  btn(Icons.checklist_rounded, 'checklist', q.Attribute.unchecked),
                  btn(Icons.format_list_bulleted_rounded, 'bullets', q.Attribute.ul),
                  btn(Icons.format_list_numbered_rounded, 'numbered', q.Attribute.ol),
                  btn(Icons.format_quote_rounded, 'quote', q.Attribute.blockQuote),
                  btn(Icons.format_textdirection_r_to_l_rounded, 'text_direction', q.Attribute.rtl),
                  const _Divider(),
                  _ToolBtn(icon: Icons.undo_rounded, tooltip: 'undo'.tr, onTap: quill.hasUndo ? quill.undo : null),
                  _ToolBtn(icon: Icons.redo_rounded, tooltip: 'redo'.tr, onTap: quill.hasRedo ? quill.redo : null),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.accent = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      child: Material(
        color: active ? t.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.sm),
          onTap: onTap,
          child: Tooltip(
            message: tooltip,
            child: SizedBox(
              width: 44,
              child: Icon(icon, size: 22, color: onTap == null ? t.line : (active || accent ? t.accent : t.inkSoft)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
    child: VerticalDivider(width: 1, color: context.tokens.line),
  );
}

/// Subtle ruled lines behind the note text (optional, Settings → Writing).
class NotebookLinesPainter extends CustomPainter {
  NotebookLinesPainter({required this.spacing, required this.color});
  final double spacing;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    // First rule sits near the baseline of the first text line.
    for (double y = spacing * 0.92; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(NotebookLinesPainter o) => o.spacing != spacing || o.color != color;
}

/// Per-note text size (independent from the app display size).
abstract final class _FontSizeSheet {
  static Future<void> show(NoteEditorController c) {
    final settings = Get.find<SettingsService>();
    final size = (c.note.value?.fontSize ?? settings.editorFontSize.value).obs;
    return Dialogs.sheet(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Obx(
            () => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('note_text_size'.tr, style: context.text.titleLarge),
                const SizedBox(height: Gap.md),
                Text('Aa · أب', style: context.text.bodyLarge?.copyWith(fontSize: size.value)),
                Slider(
                  value: size.value,
                  min: 12,
                  max: 30,
                  divisions: 18,
                  label: '${size.value.round()}',
                  onChanged: (v) => size.value = v,
                  onChangeEnd: c.setFontSize,
                ),
                TextButton(
                  onPressed: () {
                    size.value = settings.editorFontSize.value;
                    c.setFontSize(null);
                  },
                  child: Text('use_default_size'.tr),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
