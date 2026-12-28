import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/ink_icons.dart';
import '../../core/widgets/ink_slider.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../ai_assistant/note_ai_tools.dart';
import '../attachments/attachment_board.dart';
import '../attachments/attachment_strip.dart';
import '../plans/plan_service.dart';
import '../scanner/scan_controller.dart';
import '../shared/stores.dart';
import 'note_actions.dart';
import 'note_attachment_embed.dart';
import 'note_editor_controller.dart';
import 'note_table_embed.dart';
import 'note_history_sheet.dart';

class NoteEditorView extends StatefulWidget {
  const NoteEditorView({super.key});
  @override
  State<NoteEditorView> createState() => _NoteEditorViewState();
}

class _NoteEditorViewState extends State<NoteEditorView> {
  late final String? _id = Get.arguments is String ? Get.arguments as String : null;
  late final String _tag = _id ?? 'new-${identityHashCode(this)}';
  late final String? _folder = switch (Get.arguments) {
    {'folder': final String? folder} => folder,
    _ => null,
  };
  late final NoteEditorController c = Get.put(NoteEditorController(_id, folderId: _folder), tag: _tag);

  Future<void> _leave() async {
    await c.close();
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Back first closes an open panel, then leaves.
        c.panel.value != EditorPanel.none ? c.panel.value = EditorPanel.none : _leave();
      },
      child: Obx(() {
        final look = c.look.value;
        final own = PlanService.to.cardColor(look.color);
        final bg = look.tint == 0 && own == null ? t.paper : t.noteFill(look.tint, own);
        return Scaffold(
          backgroundColor: bg,
          appBar: AppBar(
            backgroundColor: bg,
            leading: BackButton(onPressed: _leave),
            actions: [_Actions(controller: c)],
          ),
          body: c.loading.value
              ? const BrandLoader()
              : Column(
                  children: [
                    Expanded(
                      child: _Page(controller: c, fontSize: look.fontSize),
                    ),
                    ToastShelf(child: _EditorToolbar(controller: c)),
                  ],
                ),
        );
      }),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller});
  final NoteEditorController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = controller;
    return Obx(() {
      final n = c.note.value;
      if (n == null) return const SizedBox.shrink();
      return Row(
        children: [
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
              await NoteActions.sheet(c.note.value ?? n, fromEditor: true);
            },
          ),
        ],
      );
    });
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.controller, required this.fontSize});
  final NoteEditorController controller;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final t = context.tokens;
    // Not a lazy list: a picture dragged from the bottom of a long note must
    // not disappear while the page scrolls up under it.
    return SingleChildScrollView(
      controller: c.scroll,
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Obx(
            () => TextField(
              controller: c.title,
              autofocus: c.initialId == null,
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
          ),
          _MetaRow(controller: c),
          const SizedBox(height: Gap.md),
          Obx(() {
            final lined = Get.find<SettingsService>().notebookLines.value;
            final metrics = NoteTextMetrics(fontSize, lined: lined);
            final body = AttachmentDropArea(
              controller: c,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Directionality(
                    // Lines carry their own direction (see controller).
                    textDirection: TextDirection.ltr,
                    child: q.QuillEditor(
                      controller: c.quill,
                      focusNode: c.focus,
                      scrollController: c.editorScroll,
                      config: q.QuillEditorConfig(
                        editorKey: c.editorKey,
                        placeholder: 'note_body_hint'.tr,
                        scrollable: false,
                        expands: false,
                        padding: EdgeInsets.zero,
                        autoFocus: false,
                        customStyles: metrics.styles(context),
                        embedBuilders: [
                          for (final b in [AttachmentEmbedBuilder(c), TableEmbedBuilder(c.quill)])
                            lined ? _OnRuledLines(b, metrics.line) : b,
                        ],
                        unknownEmbedBuilder: lined
                            ? _OnRuledLines(const _UnknownEmbed(), metrics.line)
                            : const _UnknownEmbed(),
                      ),
                    ),
                  ),
                  // Tapping empty writing space continues the text.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: c.focusEnd,
                    child: SizedBox(height: metrics.line * 8),
                  ),
                ],
              ),
            );
            if (!lined) return body;
            // One painter behind the text *and* the free space, so the rules are
            // continuous and never re-measured while typing.
            return CustomPaint(
              painter: NotebookLinesPainter(
                spacing: metrics.line,
                color: t.ink.withValues(alpha: t.isDark ? 0.09 : 0.08),
              ),
              child: body,
            );
          }),
          Obx(() {
            final n = c.note.value;
            if (n == null || c.attachments.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: Gap.xl),
              child: AttachmentBoard(
                owner: AttachmentOwner.note,
                ownerId: n.id,
                hidden: c.embedded.toSet(),
                onPlaceInText: (a) => c.insertAttachments([a.id]),
                onTakeFromText: c.removeFromText,
                onDelete: (a) => c.deleteAttachment(a.id),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _UnknownEmbed extends q.EmbedBuilder {
  const _UnknownEmbed();
  @override
  String get key => 'unknown';
  @override
  Widget build(BuildContext context, q.EmbedContext embedContext) => const SizedBox(height: 8);
}

/// Pictures, files and tables on ruled paper: they take up whole lines, so the
/// text below them stays on the rules.
class _OnRuledLines extends q.EmbedBuilder {
  const _OnRuledLines(this.inner, this.line);
  final q.EmbedBuilder inner;
  final double line;

  @override
  String get key => inner.key;
  @override
  bool get expanded => inner.expanded;
  @override
  String toPlainText(q.Embed node) => inner.toPlainText(node);
  @override
  Widget build(BuildContext context, q.EmbedContext embedContext) =>
      WholeLines(line: line, child: inner.build(context, embedContext));
}

/// As tall as its child, rounded up to a whole number of lines.
class WholeLines extends SingleChildRenderObjectWidget {
  const WholeLines({super.key, required this.line, super.child});
  final double line;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWholeLines(line);
  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderWholeLines).line = line;
}

class _RenderWholeLines extends RenderShiftedBox {
  _RenderWholeLines(this._line) : super(null);

  double _line;
  set line(double v) {
    if (v == _line) return;
    _line = v;
    markNeedsLayout();
  }

  // Heights a hair over a line, from rounding, don't cost another one.
  double _round(double h) => ((h - 0.5) / _line).ceil().clamp(1, 1 << 20) * _line;

  @override
  double computeMinIntrinsicHeight(double width) => _round(super.computeMinIntrinsicHeight(width));
  @override
  double computeMaxIntrinsicHeight(double width) => _round(super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final own = child?.getDryLayout(constraints) ?? Size(constraints.minWidth, 0);
    return constraints.constrain(Size(own.width, _round(own.height)));
  }

  @override
  void performLayout() {
    child?.layout(constraints, parentUsesSize: true);
    final own = child?.size ?? Size(constraints.minWidth, 0);
    size = constraints.constrain(Size(own.width, _round(own.height)));
    if (child case final c?) (c.parentData! as BoxParentData).offset = Offset(0, (size.height - own.height) / 2);
  }
}

/// Line geometry of the note text. In notebook mode every line - body,
/// headings, lists, quotes - is a whole number of ruled lines tall with no
/// extra paragraph spacing, so text always sits on the rules.
class NoteTextMetrics {
  NoteTextMetrics(this.fontSize, {required this.lined}) : line = (fontSize * 1.6).roundToDouble();
  final double fontSize;
  final bool lined;

  /// Height of one ruled line.
  final double line;

  q.DefaultStyles styles(BuildContext context) {
    final t = context.tokens;
    TextStyle onGrid(TextStyle s) {
      if (!lined) return s;
      final size = s.fontSize ?? fontSize;
      final rows = (size * 1.15 / line).ceil();
      return s.copyWith(height: rows * line / size);
    }

    final base = onGrid(context.text.bodyLarge!.copyWith(height: line / fontSize, color: t.ink, fontSize: fontSize));
    const none = q.VerticalSpacing(0, 0);
    q.VerticalSpacing gap(double top, double bottom) => lined ? none : q.VerticalSpacing(top, bottom);
    q.DefaultTextBlockStyle block(TextStyle s, q.VerticalSpacing v) =>
        q.DefaultTextBlockStyle(onGrid(s), const q.HorizontalSpacing(0, 0), v, none, null);
    // Headings follow the note's own text size.
    final scale = fontSize / 16;
    TextStyle heading(TextStyle s) => s.copyWith(fontSize: (s.fontSize ?? 20) * scale);
    return q.DefaultStyles(
      paragraph: block(base, gap(2, 4)),
      placeHolder: block(base.copyWith(color: t.inkFaint), gap(2, 4)),
      lists: q.DefaultListBlockStyle(base, const q.HorizontalSpacing(0, 0), gap(2, 4), gap(0, 2), null, null),
      h1: block(heading(context.text.headlineMedium!), gap(14, 4)),
      h2: block(heading(context.text.headlineSmall!), gap(12, 4)),
      h3: block(heading(context.text.titleLarge!), gap(10, 4)),
      quote: q.DefaultTextBlockStyle(
        base.copyWith(color: t.inkSoft, fontStyle: FontStyle.italic),
        const q.HorizontalSpacing(0, 0),
        gap(6, 6),
        none,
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
    return Obx(() {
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
          Text('· ${'words'.trCount(controller.words.value)}', style: context.text.labelSmall),
          if (folder != null) MetaPill(label: folder.name, color: Color(folder.color), filled: true),
          if (n != null)
            for (final id in n.tagIds)
              if (org.tag(id) case final tag?) MetaPill(label: tagLabel(tag.name), color: Color(tag.color)),
          if (n?.isFavorite ?? false) Icon(Icons.star_rounded, size: 16, color: t.warning),
        ],
      );
    });
  }
}

/// Formatting bar above the keyboard. It shares the editor's tap region, and
/// its panels open in place rather than as sheets, so the keyboard stays up.
class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({required this.controller});
  final NoteEditorController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = controller;
    final quill = c.quill;
    void show(EditorPanel p) => c.panel.value = c.panel.value == p ? EditorPanel.none : p;

    return TextFieldTapRegion(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.raised,
          border: Border(top: BorderSide(color: t.line)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Obx(
                () => AnimatedSize(
                  duration: Motion.fast,
                  curve: Motion.stroke,
                  alignment: Alignment.bottomCenter,
                  child: switch (c.panel.value) {
                    EditorPanel.none => const SizedBox(width: double.infinity),
                    EditorPanel.ai => EditorAiPanel(controller: c),
                    EditorPanel.size => _SizePanel(controller: c),
                  },
                ),
              ),
              SizedBox(
                height: 52,
                child: ListenableBuilder(
                  listenable: quill,
                  builder: (context, _) {
                    final attrs = quill.getSelectionStyle().attributes;
                    bool on(q.Attribute a) => attrs[a.key]?.value == a.value;
                    void toggle(q.Attribute a) => quill.formatSelection(on(a) ? q.Attribute.clone(a, null) : a);
                    Widget btn(IconData icon, String tip, q.Attribute a) =>
                        _ToolBtn(icon: icon, tooltip: tip.tr, active: on(a), onTap: () => toggle(a));
                    return ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                      children: [
                        Obx(
                          () => _ToolBtn(
                            icon: Icons.auto_awesome_rounded,
                            tooltip: 'ai_tools'.tr,
                            accent: true,
                            active: c.panel.value == EditorPanel.ai,
                            onTap: () => show(EditorPanel.ai),
                          ),
                        ),
                        _ToolBtn(
                          icon: Icons.attach_file_rounded,
                          tooltip: 'attach_file'.tr,
                          onTap: () async {
                            final typing = c.focus.hasFocus;
                            final n = await c.ensureNote();
                            final added = await AttachmentStrip.pickAndAttach(AttachmentOwner.note, n.id);
                            if (added.isNotEmpty) c.insertAttachments(added.map((a) => a.id));
                            // The system picker always closes the keyboard; bring it back.
                            if (typing) c.focus.requestFocus();
                          },
                        ),
                        _ToolBtn(
                          icon: Icons.document_scanner_outlined,
                          tooltip: 'scan_to_note'.tr,
                          onTap: () => Get.toNamed<void>(
                            Routes.scan,
                            arguments: ScanArgs(
                              onInsert: (text, attach) async {
                                c.insertDelta(text);
                                if (attach != null) await attach((await c.ensureNote()).id);
                              },
                            ),
                          ),
                        ),
                        Obx(
                          () => _ToolBtn(
                            icon: Icons.format_size_rounded,
                            tooltip: 'note_text_size'.tr,
                            active: c.panel.value == EditorPanel.size,
                            onTap: () => show(EditorPanel.size),
                          ),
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
                        _ToolBtn(
                          icon: Icons.table_chart_outlined,
                          tooltip: 'table'.tr,
                          onTap: () async {
                            final table = await TableSheet.open(null);
                            if (table != null && !table.isEmpty) c.insertTable(table);
                          },
                        ),
                        const _Divider(),
                        // Always undo on the left, like the arrows themselves.
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            children: [
                              _ToolBtn(
                                icon: InkIcons.undo,
                                tooltip: 'undo'.tr,
                                onTap: quill.hasUndo ? quill.undo : null,
                              ),
                              _ToolBtn(
                                icon: InkIcons.redo,
                                tooltip: 'redo'.tr,
                                onTap: quill.hasRedo ? quill.redo : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SizePanel extends StatefulWidget {
  const _SizePanel({required this.controller});
  final NoteEditorController controller;
  @override
  State<_SizePanel> createState() => _SizePanelState();
}

class _SizePanelState extends State<_SizePanel> {
  late double _size = widget.controller.look.value.fontSize;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.sm, Gap.sm, 0),
    child: Row(
      children: [
        Text('A', style: context.text.bodySmall),
        Expanded(
          child: InkSlider(
            name: 'note_text_size'.tr,
            value: _size,
            min: 12,
            max: 30,
            divisions: 18,
            describe: (v) => '${v.round()}',
            onChanged: (v) => setState(() => _size = v),
            onChangeEnd: widget.controller.setFontSize,
          ),
        ),
        Text('A', style: context.text.titleLarge),
        IconButton(
          tooltip: 'use_default_size'.tr,
          icon: const Icon(Icons.restart_alt_rounded, size: 20),
          onPressed: () {
            setState(() => _size = Get.find<SettingsService>().editorFontSize.value);
            widget.controller.setFontSize(null);
          },
        ),
      ],
    ),
  );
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
          canRequestFocus: false,
          onTap: onTap,
          child: Semantics(
            button: true,
            enabled: onTap != null,
            selected: active,
            child: Tooltip(
              message: tooltip,
              child: SizedBox(
                width: 44,
                child: Icon(icon, size: 22, color: onTap == null ? t.line : (active || accent ? t.accent : t.inkSoft)),
              ),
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
    // Just under the baseline of each line of text.
    for (var y = spacing * 0.9; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(NotebookLinesPainter o) => o.spacing != spacing || o.color != color;
}
