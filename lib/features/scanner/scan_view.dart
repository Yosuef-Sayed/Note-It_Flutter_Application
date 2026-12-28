import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/errand.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../routes/app_routes.dart';
import '../model_management/model_catalog.dart';
import '../model_management/model_manager.dart';
import '../notes/note_editor_view.dart';
import '../notes/note_table_embed.dart';
import '../notes/rich_text.dart';
import 'crop_view.dart';
import 'page_image.dart';
import 'page_reader.dart';
import 'scan_controller.dart';
import 'scan_sort_view.dart';

/// Turns photos of pages into a note, or into tasks and notes.
class ScanView extends StatefulWidget {
  const ScanView({super.key, this.controller});
  final ScanController? controller;
  @override
  State<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<ScanView> {
  final ScanArgs? _args = Get.arguments is ScanArgs ? Get.arguments as ScanArgs : null;
  late final ScanController c = widget.controller ?? ScanController(Get.find<PageReader>());
  final _picker = ImagePicker();

  /// What was read, being corrected.
  final _title = TextEditingController();
  q.QuillController? _body;

  /// The pages the text came from. While they are the same, there is nothing
  /// to read again.
  String _readFrom = '';
  String get _pagesNow => c.pages.map((p) => p.result?.path).join('|');
  final _keep = true.obs;
  final _saving = false.obs;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    c.onStart();
    ever(c.stage, _onStage);
    _onStage(c.stage.value);
    if (Platform.isAndroid) unawaited(_recover());
  }

  @override
  void dispose() {
    c.onDelete();
    _title.dispose();
    _body?.dispose();
    super.dispose();
  }

  /// Android may close the app while the camera is in front; the photo is
  /// waiting when the scanner opens again.
  Future<void> _recover() async {
    final lost = await _picker.retrieveLostData();
    final files = lost.files;
    if (files != null && files.isNotEmpty && mounted) await _add(files);
  }

  Future<void> _take() async {
    await _pick(() async {
      final photo = await _picker.pickImage(source: ImageSource.camera, requestFullMetadata: false);
      return [?photo];
    });
  }

  Future<void> _choose() => _pick(() => _picker.pickMultiImage(requestFullMetadata: false));

  Future<void> _pick(Future<List<XFile>> Function() pick) async {
    try {
      await _add(await Errand.run(pick));
    } on PlatformException catch (e) {
      Toast.error((e.code.contains('denied') ? 'scan_camera_denied' : 'scan_no_camera').tr);
    }
  }

  Future<void> _add(List<XFile> files) async {
    if (files.isEmpty) return;
    final failed = await c.add([for (final f in files) f.path]);
    if (failed > 0) Toast.error('scan_cannot_open'.tr);
  }

  void _onStage(ScanStage s) {
    if (s != ScanStage.review || _body != null) return;
    final note = ScanController.noteOf(c.texts);
    _title.text = note.title;
    final body = q.QuillController(
      document: q.Document.fromJson((jsonDecode(note.body) as List).cast()),
      selection: const TextSelection.collapsed(offset: 0),
    )..directAllLines();
    setState(() => _body = body);
  }

  Future<void> _read() async {
    if (_body != null && _readFrom == _pagesNow) {
      c.stage.value = ScanStage.review;
      return;
    }
    final models = Get.find<ModelManager>();
    if (models.active(ModelKind.scanner) == null) {
      final go = await Dialogs.confirm(
        title: 'scan_need_model'.tr,
        message: 'scan_need_model_body'.tr,
        confirmLabel: 'go_to_models'.tr,
      );
      if (go) await Get.toNamed(Routes.models);
      return;
    }
    // Reading again replaces what an earlier reading gave.
    _body?.dispose();
    setState(() => _body = null);
    _readFrom = _pagesNow;
    await c.read();
    if (!mounted) return;
    switch (c.problem.value) {
      case null || ScanProblem.stopped:
        break;
      case ScanProblem.emptyPage:
        Toast.show('scan_empty'.tr);
      case ScanProblem.noModel:
        Toast.error('scan_need_model'.tr);
      case ScanProblem.memory:
        Toast.error('ai_low_memory'.tr);
      case ScanProblem.failed:
        Toast.error('scan_failed'.tr);
    }
  }

  Future<void> _leave() async {
    switch (c.stage.value) {
      case ScanStage.reading:
        c.stop();
        return;
      case ScanStage.sort:
        c.stage.value = ScanStage.review;
        return;
      case ScanStage.review:
        c.stage.value = ScanStage.pages;
        return;
      case ScanStage.pages:
        if (c.pages.isNotEmpty &&
            !_saved &&
            !await Dialogs.confirm(title: 'scan_discard'.tr, confirmLabel: 'discard'.tr, destructive: true)) {
          return;
        }
        if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _save(Future<void> Function() job) async {
    if (_saving.value) return;
    _saving.value = true;
    try {
      await job();
      _saved = true;
    } on Exception {
      Toast.error('something_wrong'.tr);
    } finally {
      _saving.value = false;
    }
  }

  List<Map<String, Object?>> get _ops => [
    for (final op in _body!.document.toDelta().toJson()) (op as Map).cast<String, Object?>(),
  ];

  Future<void> _saveNote() => _save(() async {
    final note = await c.saveNote(
      title: _title.text.trim(),
      body: jsonEncode(_ops),
      plainText: _body!.fullText,
      keep: _keep.value,
    );
    _saved = true;
    await Get.offNamed(Routes.note, arguments: note.id);
  });

  Future<void> _savePictures() => _save(() async {
    final note = await c.saveNote(title: 'scan_note_title'.tr);
    _saved = true;
    await Get.offNamed(Routes.note, arguments: note.id);
  });

  Future<void> _insert() => _save(() async {
    final title = _title.text.trim();
    await _args!.onInsert([
      if (title.isNotEmpty) ...[
        {'insert': title},
        {
          'insert': '\n',
          'attributes': {'header': 2},
        },
      ],
      ..._ops,
    ], _keep.value ? c.attachTo : null);
    _saved = true;
    if (mounted) Navigator.of(context).pop();
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) => didPop ? null : _leave(),
    child: Obx(() {
      final stage = c.stage.value;
      return Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _leave),
          title: Text(
            switch (stage) {
              ScanStage.pages || ScanStage.reading => 'scanner',
              ScanStage.review => 'scan_review',
              ScanStage.sort => 'scan_sort_title',
            }.tr,
          ),
        ),
        body: SafeArea(
          top: false,
          child: AnimatedSwitcher(
            duration: Motion.medium,
            child: switch (stage) {
              ScanStage.pages when c.pages.isEmpty => _Start(busy: c.adding.value, onTake: _take, onChoose: _choose),
              ScanStage.pages => _Pages(
                controller: c,
                saving: _saving.value,
                onAdd: _addSheet,
                onRead: _read,
                onSavePictures: _args == null ? _savePictures : null,
              ),
              ScanStage.reading => _Reading(controller: c),
              ScanStage.review => _review(context),
              ScanStage.sort => ScanSortView(
                text: [_title.text.trim(), _body?.fullText ?? ''].where((s) => s.isNotEmpty).join('\n'),
                onSaved: () {
                  _saved = true;
                  Navigator.of(context).pop();
                },
                saveText: () => c.saveNote(
                  title: _title.text.trim(),
                  body: jsonEncode(_ops),
                  plainText: _body!.fullText,
                  keep: _keep.value,
                ),
              ),
            },
          ),
        ),
      );
    }),
  );

  Future<void> _addSheet() => Dialogs.sheet<void>(
    Padding(
      padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text('scan_take'.tr),
            onTap: () {
              Get.back<void>();
              _take();
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text('scan_choose'.tr),
            onTap: () {
              Get.back<void>();
              _choose();
            },
          ),
        ],
      ),
    ),
  );

  Widget _review(BuildContext context) {
    final body = _body;
    if (body == null) return const BrandLoader();
    final t = context.tokens;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
      children: [
        Text('scan_review_hint'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
        const SizedBox(height: Gap.md),
        AutoDirectionField(controller: _title, hint: 'note_title_hint'.tr, style: context.text.titleLarge),
        const SizedBox(height: Gap.md),
        Container(
          padding: const EdgeInsets.all(Gap.lg),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(Radii.lg),
            border: Border.all(color: t.line),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: q.QuillEditor.basic(
              controller: body,
              config: q.QuillEditorConfig(
                scrollable: false,
                customStyles: NoteTextMetrics(16, lined: false).styles(context),
                embedBuilders: [TableEmbedBuilder(body)],
              ),
            ),
          ),
        ),
        const SizedBox(height: Gap.sm),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _keep.value,
          onChanged: (v) => _keep.value = v,
          title: Text('scan_keep_pages'.tr),
        ),
        const SizedBox(height: Gap.sm),
        if (_args != null)
          FilledButton(onPressed: _saving.value ? null : _insert, child: Text('scan_insert'.tr))
        else ...[
          FilledButton(onPressed: _saving.value ? null : _saveNote, child: Text('scan_save_note'.tr)),
          const SizedBox(height: Gap.sm),
          OutlinedButton.icon(
            onPressed: _saving.value ? null : () => c.stage.value = ScanStage.sort,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text('scan_sort'.tr, textAlign: TextAlign.center),
          ),
        ],
      ],
    );
  }
}

class _Start extends StatelessWidget {
  const _Start({required this.busy, required this.onTake, required this.onChoose});
  final bool busy;
  final VoidCallback onTake, onChoose;

  @override
  Widget build(BuildContext context) => busy
      ? const BrandLoader()
      : Center(
          child: SingleChildScrollView(
            child: EmptyState(
              illustration: Illustration.scan,
              title: 'scan_start_title'.tr,
              body: 'scan_start_body'.tr,
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: onTake,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text('scan_take'.tr),
                  ),
                  const SizedBox(height: Gap.sm),
                  OutlinedButton.icon(
                    onPressed: onChoose,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text('scan_choose'.tr),
                  ),
                ],
              ),
            ),
          ),
        );
}

class _Pages extends StatelessWidget {
  const _Pages({
    required this.controller,
    required this.saving,
    required this.onAdd,
    required this.onRead,
    this.onSavePictures,
  });
  final ScanController controller;
  final bool saving;
  final VoidCallback onAdd, onRead;
  final VoidCallback? onSavePictures;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = controller;
    return Obx(() {
      if (c.pages.isEmpty) return const SizedBox.shrink();
      final i = c.current.value.clamp(0, c.pages.length - 1);
      final page = c.pages[i];
      final ready = !c.adding.value && c.pages.every((p) => p.result != null) && !saving;
      return Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
              child: Center(
                child: page.result == null
                    ? const CircularProgressIndicator()
                    : InteractiveViewer(
                        maxScale: 5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(border: Border.all(color: t.line)),
                          child: Image.file(
                            page.result!,
                            key: ValueKey(page.result!.path),
                            gaplessPlayback: true,
                            semanticLabel: '${'scan_page'.tr} ${i + 1}',
                          ),
                        ),
                      ),
              ),
            ),
          ),
          if (!page.found)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, 0),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: t.warning),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: Text('scan_no_edges'.tr, style: context.text.bodySmall)),
                ],
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'scan_edges'.tr,
                  icon: const Icon(Icons.crop_free_rounded),
                  onPressed: () async {
                    final quad = await CropView.open(page);
                    final at = c.pages.indexWhere((p) => p.source.path == page.source.path);
                    if (quad != null && at >= 0) await c.change(at, quad: quad);
                  },
                ),
                IconButton(
                  tooltip: 'scan_rotate'.tr,
                  icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
                  onPressed: () => c.change(i, turns: (page.turns + 1) % 4),
                ),
                IconButton(
                  tooltip: 'delete'.tr,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => c.remove(i),
                ),
                const SizedBox(width: Gap.sm),
                for (final look in PageLook.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: Gap.xs),
                    child: ChoiceChip(
                      label: Text('scan_look_${look.name}'.tr),
                      selected: page.look == look,
                      onSelected: (_) => c.change(i, look: look),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 76,
            child: ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              itemCount: c.pages.length,
              onReorderItem: (from, to) {
                final shown = c.pages[i];
                c.move(from, to);
                c.current.value = c.pages.indexOf(shown);
              },
              footer: Padding(
                padding: const EdgeInsets.all(Gap.xs),
                child: SizedBox(
                  width: 52,
                  child: IconButton.outlined(
                    tooltip: 'scan_add_page'.tr,
                    onPressed: c.adding.value ? null : onAdd,
                    icon: c.adding.value
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.add_a_photo_outlined),
                  ),
                ),
              ),
              itemBuilder: (context, k) {
                final p = c.pages[k];
                return Padding(
                  key: ValueKey(p.source.path),
                  padding: const EdgeInsets.all(Gap.xs),
                  child: Semantics(
                    button: true,
                    selected: k == i,
                    label: '${'scan_page'.tr} ${k + 1}',
                    child: GestureDetector(
                      onTap: () => c.current.value = k,
                      child: Container(
                        width: 50,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.sm)),
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.sm),
                          border: Border.all(color: k == i ? t.accent : t.line, width: k == i ? 2.5 : 1),
                        ),
                        child: Image.file(
                          p.result ?? p.source,
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.lg),
            child: Row(
              children: [
                if (onSavePictures != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: ready ? onSavePictures : null,
                      child: Text('scan_save_pictures'.tr, textAlign: TextAlign.center),
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: ready ? onRead : null,
                    child: Text('scan_read'.tr, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _Reading extends StatelessWidget {
  const _Reading({required this.controller});
  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = controller;
    return Obx(() {
      final r = c.reading.value;
      final pages = c.pages.length;
      final done = (r.page + r.part / r.parts) / (pages == 0 ? 1 : pages);
      return Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pages > 1 ? 'scan_reading_page'.trWith({'page': r.page + 1, 'pages': pages}) : 'scan_reading'.tr,
              style: context.text.titleMedium,
            ),
            const SizedBox(height: Gap.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.pill),
              // Nothing to measure until the first part is done.
              child: LinearProgressIndicator(value: done == 0 ? null : done, minHeight: 6),
            ),
            const SizedBox(height: Gap.sm),
            Text('scan_reading_hint'.tr, style: context.text.bodySmall),
            const SizedBox(height: Gap.lg),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(Gap.lg),
                decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.lg)),
                child: SingleChildScrollView(
                  reverse: true,
                  child: SizedBox(
                    width: double.infinity,
                    child: AutoDirText(r.text, style: context.text.bodyMedium?.copyWith(height: 1.6)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),
            OutlinedButton(onPressed: c.stop, child: Text('scan_stop'.tr)),
          ],
        ),
      );
    });
  }
}
