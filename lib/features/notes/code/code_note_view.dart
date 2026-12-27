import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/injector.dart';
import '../../../core/services/file_storage.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/pickers.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/repositories/repositories.dart';
import '../../privacy/vault_service.dart';
import '../../synchronization/sync_service.dart';
import '../note_actions.dart';
import '../note_export.dart';
import 'code_languages.dart';

/// Cut, copy, paste and select all, in the phone's own style. The editor
/// package brings none of its own.
final _menu = MobileSelectionToolbarController(
  builder: ({required context, required anchors, required controller, required onDismiss, required onRefresh}) {
    ContextMenuButtonItem item(ContextMenuButtonType type, VoidCallback run, {bool again = false}) =>
        ContextMenuButtonItem(
          type: type,
          onPressed: () {
            run();
            again ? onRefresh() : onDismiss();
          },
        );
    final picked = !controller.selection.isCollapsed;
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: anchors,
      buttonItems: [
        if (picked) ...[
          item(ContextMenuButtonType.cut, controller.cut),
          item(ContextMenuButtonType.copy, controller.copy),
        ],
        item(ContextMenuButtonType.paste, controller.paste),
        if (controller.text.isNotEmpty && !controller.isAllSelected)
          item(ContextMenuButtonType.selectAll, controller.selectAll, again: true),
      ],
    );
  },
);

class CodeNoteController extends GetxController {
  CodeNoteController(this.initial);
  final Note initial;

  final _repo = sl<NoteRepository>();
  late final CodeLineEditingController code = CodeLineEditingController.fromText(initial.plainText);
  late final find = CodeFindController(code);
  late final title = TextEditingController(text: initial.title);
  late final language = RxnString(initial.codeLanguage);
  final autoDetected = false.obs;
  final suggestions = <String>[].obs;
  late final fontSize = (initial.fontSize ?? Get.find<SettingsService>().codeFontSize.value).obs;
  Timer? _debounce;
  Timer? _analysis;
  late Note _note = initial;
  CodeLines? _seen;

  /// Identifiers found in the file, refreshed when typing pauses.
  Set<String> _identifiers = const {};

  /// Text scanned for language guesses and identifiers. Work per keystroke
  /// must not grow with the file, or long files freeze the editor.
  static const _scanLimit = 60000;

  @override
  void onInit() {
    super.onInit();
    VaultService.to.beforeLock.add(save);
    Get.find<SyncService>().noteOpened(initial.id);
    _seen = code.codeLines;
    code.addListener(_onCode);
    title.addListener(_schedule);
    _analyze();
  }

  void _onCode() {
    _updateSuggestions();
    // The controller also notifies for cursor moves; only edits matter here.
    if (identical(code.codeLines, _seen)) return;
    _seen = code.codeLines;
    _analysis?.cancel();
    _analysis = Timer(const Duration(milliseconds: 900), _analyze);
    _schedule();
  }

  String _sample() {
    final b = StringBuffer();
    for (var i = 0; i < code.codeLines.length && b.length < _scanLimit; i++) {
      b.writeln(code.codeLines[i].text);
    }
    final s = b.toString();
    return s.length > _scanLimit ? s.substring(0, _scanLimit) : s;
  }

  void _analyze() {
    final sample = _sample();
    _identifiers = {for (final m in RegExp(r'[A-Za-z_]\w{2,40}').allMatches(sample)) m.group(0)!};
    if (language.value != null && !autoDetected.value) return;
    final d = detectLanguage(sample);
    if (d != null && d != language.value) {
      language.value = d;
      autoDetected.value = true;
    }
  }

  /// The word before the cursor → matching keywords and identifiers.
  void _updateSuggestions() {
    final prefix = _prefix();
    if (prefix.length < 2) {
      if (suggestions.isNotEmpty) suggestions.clear();
      return;
    }
    final p = prefix.toLowerCase();
    final found = <String>{};
    for (final w in languageById(language.value).keywords.followedBy(_identifiers)) {
      if (w.length > prefix.length && w.toLowerCase().startsWith(p)) found.add(w);
      if (found.length == 8) break;
    }
    final next = found.toList()..sort((a, b) => a.length.compareTo(b.length));
    if (!listEquals(next, suggestions)) suggestions.assignAll(next);
  }

  String _prefix() {
    final sel = code.selection;
    if (!sel.isCollapsed || sel.baseIndex >= code.codeLines.length) return '';
    final line = code.codeLines[sel.baseIndex].text;
    var i = sel.baseOffset.clamp(0, line.length);
    final end = i;
    while (i > 0 && end - i < 48 && _wordChar(line.codeUnitAt(i - 1))) {
      i--;
    }
    return line.substring(i, end);
  }

  static bool _wordChar(int c) =>
      (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F || c == 0x23;

  void complete(String word) {
    code.replaceSelection(word.substring(_prefix().length.clamp(0, word.length)));
    suggestions.clear();
  }

  void insert(String text) {
    // Paired symbols place the cursor between them.
    const pairs = {'()': 1, '[]': 1, '{}': 1, '""': 1, "''": 1, '<>': 1};
    code.replaceSelection(text);
    if (pairs.containsKey(text)) code.moveCursor(AxisDirection.left);
  }

  /// Theme with only the active language: given several, the highlighter
  /// tries each of them on the whole file after every keystroke.
  CodeHighlightTheme highlight({required bool dark}) {
    final lang = languageById(language.value);
    return CodeHighlightTheme(
      languages: {lang.id: CodeHighlightThemeMode(mode: lang.mode, maxSize: 300 * 1024, maxLineLength: 8000)},
      theme: dark ? atomOneDarkTheme : atomOneLightTheme,
    );
  }

  void setLanguage(String id) {
    language.value = id;
    autoDetected.value = false;
    _schedule();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), save);
  }

  Future<void> save() async {
    _debounce?.cancel();
    final n = _note.copyWith(
      title: title.text.trim(),
      plainText: code.text,
      body: '',
      kind: NoteKind.code,
      codeLanguage: language.value,
      fontSize: fontSize.value,
    );
    if (n.title == _note.title &&
        n.plainText == _note.plainText &&
        n.codeLanguage == _note.codeLanguage &&
        n.fontSize == _note.fontSize) {
      return;
    }
    _note = n;
    await _repo.save(n);
  }

  /// JSON is fully re-indented; other languages get safe whitespace cleanup.
  void format() {
    final lang = language.value ?? 'plaintext';
    if (lang == 'json') {
      try {
        code.text = const JsonEncoder.withIndent('  ').convert(jsonDecode(code.text));
        Toast.success('code_formatted'.tr);
      } on FormatException catch (e) {
        Toast.error('${'code_json_invalid'.tr}: ${e.message}');
      }
      return;
    }
    code.text = formatCode(code.text, lang);
    Toast.success('code_formatted'.tr);
  }

  Future<File> exportFile() => NoteExporter.writeSource(
    initial.copyWith(title: title.text, plainText: code.text, codeLanguage: language.value),
    sl<FileStorage>(),
  );

  @override
  void onClose() {
    // A code note opened and left empty is not kept; one that used to have
    // code goes to Trash, where its history can still be recovered.
    if (title.text.trim().isEmpty && code.text.trim().isEmpty) {
      final id = initial.id;
      _repo.revisions(id).then((r) => r.isEmpty ? _repo.deleteForever(id) : _repo.trash(id));
    } else {
      save();
    }
    VaultService.to.beforeLock.remove(save);
    Get.find<SyncService>().noteClosed(initial.id);
    _analysis?.cancel();
    _debounce?.cancel();
    code.removeListener(_onCode);
    find.dispose();
    code.dispose();
    title.dispose();
    super.onClose();
  }
}

class CodeNoteView extends StatelessWidget {
  const CodeNoteView({super.key, required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) {
    final c = Get.put(CodeNoteController(note), tag: 'code-${note.id}');
    final t = context.tokens;
    final dark = t.isDark;
    final mono = kCodeFont;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: c.title,
          style: context.text.titleLarge,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            hintText: 'note_title_hint'.tr,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'search'.tr,
            icon: const Icon(Icons.manage_search_rounded),
            onPressed: () => c.find.findMode(),
          ),
          IconButton(
            tooltip: 'run_online'.tr,
            icon: const Icon(Icons.play_circle_outline_rounded),
            onPressed: () => _runOnline(c),
          ),
          PopupMenuButton<String>(
            tooltip: 'more'.tr,
            onSelected: (v) async {
              switch (v) {
                case 'format':
                  c.format();
                case 'copy':
                  await Clipboard.setData(ClipboardData(text: c.code.text));
                  Toast.success('copied'.tr, icon: Icons.copy_rounded);
                case 'export':
                  await c.save();
                  final f = await c.exportFile();
                  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
                case 'replace':
                  c.find.replaceMode();
                case 'more':
                  await c.save();
                  final fresh = await sl<NoteRepository>().getNote(note.id);
                  if (fresh != null) await NoteActions.sheet(fresh, fromEditor: true);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'format',
                child: ListTile(leading: const Icon(Icons.auto_fix_high_rounded), title: Text('code_format'.tr)),
              ),
              PopupMenuItem(
                value: 'replace',
                child: ListTile(leading: const Icon(Icons.find_replace_rounded), title: Text('find_replace'.tr)),
              ),
              PopupMenuItem(
                value: 'copy',
                child: ListTile(leading: const Icon(Icons.copy_all_rounded), title: Text('copy_code'.tr)),
              ),
              PopupMenuItem(
                value: 'export',
                child: ListTile(leading: const Icon(Icons.ios_share_rounded), title: Text('export_code'.tr)),
              ),
              PopupMenuItem(
                value: 'more',
                child: ListTile(leading: const Icon(Icons.more_horiz_rounded), title: Text('more'.tr)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Obx(
            () => Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.code_rounded, size: 16),
                    label: Text(
                      c.language.value == null
                          ? 'code_language'.tr
                          : '${languageById(c.language.value).label}${c.autoDetected.value ? ' · ${'auto'.tr}' : ''}',
                    ),
                    onPressed: () async {
                      final v = await OptionSheet.pick<String>(
                        title: 'code_language'.tr,
                        selected: c.language.value,
                        options: [for (final l in codeLanguages) Option(l.id, l.label, subtitle: '.${l.extension}')],
                      );
                      if (v != null) c.setLanguage(v.value);
                    },
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'text_smaller'.tr,
                    icon: const Icon(Icons.text_decrease_rounded),
                    onPressed: () {
                      c.fontSize.value = (c.fontSize.value - 1).clamp(10, 26);
                      c.save();
                    },
                  ),
                  IconButton(
                    tooltip: 'text_larger'.tr,
                    icon: const Icon(Icons.text_increase_rounded),
                    onPressed: () {
                      c.fontSize.value = (c.fontSize.value + 1).clamp(10, 26);
                      c.save();
                    },
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Directionality(
              // Code is always left-to-right, even in the Arabic UI.
              textDirection: TextDirection.ltr,
              child: Obx(
                () => CodeEditor(
                  controller: c.code,
                  findController: c.find,
                  toolbarController: _menu,
                  wordWrap: false,
                  autofocus: note.plainText.isEmpty,
                  padding: const EdgeInsets.fromLTRB(4, 8, 16, 120),
                  style: CodeEditorStyle(
                    fontSize: c.fontSize.value,
                    fontFamily: mono,
                    fontHeight: 1.45,
                    backgroundColor: dark ? const Color(0xFF1B1D23) : Colors.white,
                    cursorColor: t.accent,
                    selectionColor: t.accent.withValues(alpha: 0.25),
                    cursorLineColor: t.ink.withValues(alpha: 0.04),
                    codeTheme: CodeHighlightTheme(
                      languages: {for (final l in codeLanguages) l.id: CodeHighlightThemeMode(mode: l.mode)},
                      theme: dark ? atomOneDarkTheme : atomOneLightTheme,
                    ),
                  ),
                  indicatorBuilder: (context, editing, chunk, notifier) => Row(
                    children: [
                      const SizedBox(width: Gap.sm),
                      DefaultCodeLineNumber(
                        controller: editing,
                        notifier: notifier,
                        // Smaller figures in a line as tall as the code's, so
                        // both sit at the same height.
                        textStyle: TextStyle(
                          color: t.inkFaint,
                          fontSize: c.fontSize.value * 0.8,
                          height: 1.45 / 0.8,
                          fontFamily: mono,
                        ),
                        focusedTextStyle: TextStyle(
                          color: t.accent,
                          fontSize: c.fontSize.value * 0.8,
                          height: 1.45 / 0.8,
                          fontFamily: mono,
                        ),
                      ),
                      DefaultCodeChunkIndicator(width: 18, controller: chunk, notifier: notifier),
                    ],
                  ),
                  findBuilder: (context, controller, readOnly) => _FindPanel(controller: controller),
                ),
              ),
            ),
          ),
          _CodeToolbar(controller: c),
        ],
      ),
    );
  }

  Future<void> _runOnline(CodeNoteController c) async {
    final lang = languageById(c.language.value);
    if (lang.id == 'json') {
      c.format();
      return;
    }
    final url = lang.onlineUrl;
    if (url == null) {
      Toast.show('run_unsupported'.tr);
      return;
    }
    final ok = await Dialogs.confirm(
      title: 'run_online'.tr,
      message: 'run_online_warning'.trParams({'service': url.host, 'lang': lang.label}),
      confirmLabel: 'run_copy_open'.tr,
    );
    if (!ok) return;
    // Explicit hand-off: nothing is uploaded by the app itself.
    await Clipboard.setData(ClipboardData(text: c.code.text));
    await launchUrl(url, mode: LaunchMode.externalApplication);
    Toast.show('run_paste_hint'.tr);
  }
}

class _FindPanel extends StatelessWidget implements PreferredSizeWidget {
  const _FindPanel({required this.controller});
  final CodeFindController controller;

  @override
  Size get preferredSize => Size.fromHeight(controller.value == null ? 0 : (controller.value!.replaceMode ? 104 : 56));

  @override
  Widget build(BuildContext context) {
    final v = controller.value;
    if (v == null) return const SizedBox.shrink();
    final t = context.tokens;
    final result = v.result;
    Widget field(TextEditingController ctrl, FocusNode focus, String hint) => Expanded(
      child: SizedBox(
        height: 40,
        child: TextField(
          controller: ctrl,
          focusNode: focus,
          style: context.text.bodyMedium,
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          ),
        ),
      ),
    );
    return Material(
      color: t.raised,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.xs, Gap.sm, Gap.xs),
        child: Column(
          children: [
            Row(
              children: [
                field(controller.findInputController, controller.findInputFocusNode, 'find'.tr),
                const SizedBox(width: 4),
                Text(
                  result == null || result.matches.isEmpty ? '0/0' : '${result.index + 1}/${result.matches.length}',
                  style: context.text.labelSmall,
                ),
                IconButton(icon: const Icon(Icons.keyboard_arrow_up_rounded), onPressed: controller.previousMatch),
                IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded), onPressed: controller.nextMatch),
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: controller.close),
              ],
            ),
            if (v.replaceMode)
              Row(
                children: [
                  field(controller.replaceInputController, controller.replaceInputFocusNode, 'replace'.tr),
                  TextButton(onPressed: controller.replaceMatch, child: Text('replace'.tr)),
                  TextButton(onPressed: controller.replaceAllMatches, child: Text('replace_all'.tr)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Contextual coding bar above the native keyboard: symbols, Tab and
/// suggestions. It complements the system keyboard rather than replacing it.
class _CodeToolbar extends StatelessWidget {
  const _CodeToolbar({required this.controller});
  final CodeNoteController controller;

  static const _keys = [
    '⇥',
    '()',
    '{}',
    '[]',
    '""',
    "''",
    ';',
    ':',
    '=',
    '<>',
    '/',
    '\\',
    '_',
    '-',
    '+',
    '*',
    '&',
    '|',
    '!',
    '#',
    r'$',
    '%',
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = controller;
    // Part of the editor's tap region: using the bar must not close the
    // system keyboard.
    return CodeEditorTapRegion(
      child: Container(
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
                () => c.suggestions.isEmpty
                    ? const SizedBox.shrink()
                    : SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 4),
                          children: [
                            for (final s in c.suggestions)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(s, style: TextStyle(fontFamily: kCodeFont)),
                                  onPressed: () => c.complete(s),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              SizedBox(
                height: 46,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                    children: [
                      IconButton(
                        icon: const Icon(Icons.undo_rounded, size: 20),
                        onPressed: c.code.undo,
                        tooltip: 'undo'.tr,
                      ),
                      IconButton(
                        icon: const Icon(Icons.redo_rounded, size: 20),
                        onPressed: c.code.redo,
                        tooltip: 'redo'.tr,
                      ),
                      for (final k in _keys)
                        InkWell(
                          borderRadius: BorderRadius.circular(Radii.sm),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            k == '⇥' ? c.code.applyIndent() : c.insert(k);
                          },
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 40),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              k,
                              style: TextStyle(fontFamily: kCodeFont, fontSize: 16, color: t.ink),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
