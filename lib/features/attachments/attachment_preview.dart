import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:pdfx/pdfx.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/ink_slider.dart';
import '../../domain/entities/entities.dart';
import '../notes/code/code_languages.dart';
import 'attachment_strip.dart';

/// In-app viewer: images (zoom), video and audio players, PDF pages, text,
/// and syntax-highlighted code files. Anything else shows file details and
/// opens in an external app — we never assume a format can be rendered.
class AttachmentPreview extends StatelessWidget {
  const AttachmentPreview({super.key, required this.attachment, required this.path});
  final Attachment attachment;
  final String path;

  static Future<void> open(Attachment a) async {
    final path = await AttachmentActions.pathOf(a);
    if (path == null) return;
    if (!await File(path).exists()) {
      Toast.show('something_wrong'.tr);
      return;
    }
    await Get.to(() => AttachmentPreview(attachment: a, path: path), fullscreenDialog: true);
  }

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    return Scaffold(
      backgroundColor: a.isImage ? Colors.black : null,
      appBar: AppBar(
        backgroundColor: a.isImage ? Colors.black : null,
        foregroundColor: a.isImage ? Colors.white : null,
        title: Text(a.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'share'.tr,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => AttachmentActions.share(a),
          ),
          IconButton(
            tooltip: 'file_open_external'.tr,
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => AttachmentActions.openExternal(a),
          ),
        ],
      ),
      body: SafeArea(child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    final a = attachment;
    if (a.isImage) {
      return InteractiveViewer(
        maxScale: 6,
        child: Center(child: Image.file(File(path), errorBuilder: (_, _, _) => _info(context))),
      );
    }
    if (a.isVideo) return _VideoView(path: path);
    if (a.isPdf) return _PdfView(path: path);
    final lang = languageForExtension(p.extension(a.fileName));
    if (a.sizeBytes < 2 * 1024 * 1024) {
      if (lang != null && lang.id != 'plaintext') return _CodePreview(path: path, language: lang);
      if (a.isText || lang != null) return _TextPreview(path: path);
    }
    if (a.isAudio)
      return Column(
        children: [
          _info(context),
          _AudioPlayer(path: path),
        ],
      );
    return _info(context);
  }

  Widget _info(BuildContext context) {
    final t = context.tokens;
    final a = attachment;
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text(k, style: context.text.labelMedium)),
          Expanded(child: Text(v, style: context.text.bodyMedium)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(Gap.xxl),
      child: Column(
        children: [
          const SizedBox(height: Gap.xl),
          Icon(iconForMime(a.mimeType), size: 64, color: t.accent),
          const SizedBox(height: Gap.lg),
          Text(a.fileName, style: context.text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: Gap.xl),
          row('file_size'.tr, Fmt.bytes(a.sizeBytes)),
          row('file_type'.tr, a.mimeType),
          row('file_added'.tr, Fmt.fullDate(a.createdAt.toLocal())),
          if (!a.isAudio) ...[
            const SizedBox(height: Gap.xl),
            Text('file_no_preview'.tr, style: context.text.bodySmall),
            const SizedBox(height: Gap.md),
            FilledButton.icon(
              onPressed: () => AttachmentActions.openExternal(a),
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text('file_open_external'.tr),
            ),
          ],
        ],
      ),
    );
  }
}

class _TextPreview extends StatelessWidget {
  const _TextPreview({required this.path});
  final String path;

  Future<String> _read() async {
    final bytes = await File(path).openRead(0, 256 * 1024).fold<List<int>>([], (a, b) => a..addAll(b));
    return utf8.decode(bytes, allowMalformed: true);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _read(),
    builder: (_, s) => s.hasData
        ? SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.xl),
            child: SelectableText(
              s.data!,
              style: context.text.bodyMedium?.copyWith(fontFamily: kCodeFont, height: 1.5),
            ),
          )
        : const BrandLoader(),
  );
}

class _AudioPlayer extends StatefulWidget {
  const _AudioPlayer({required this.path});
  final String path;
  @override
  State<_AudioPlayer> createState() => _AudioPlayerState();
}

class _AudioPlayerState extends State<_AudioPlayer> {
  final _player = AudioPlayer();
  @override
  void initState() {
    super.initState();
    unawaited(_player.setFilePath(widget.path).catchError((_) => null));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AudioControls(player: _player);
}

/// Reusable play/seek controls for a just_audio player.
class AudioControls extends StatelessWidget {
  const AudioControls({super.key, required this.player});
  final AudioPlayer player;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return StreamBuilder<PlayerState>(
      stream: player.playerStateStream,
      builder: (_, s) {
        final playing = s.data?.playing ?? false;
        final completed = s.data?.processingState == ProcessingState.completed;
        return StreamBuilder<Duration>(
          stream: player.positionStream,
          builder: (_, pos) {
            final total = player.duration ?? Duration.zero;
            final p = pos.data ?? Duration.zero;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: Row(
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: t.accent),
                    icon: Icon(
                      playing && !completed ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                    ),
                    onPressed: () async {
                      if (completed) await player.seek(Duration.zero);
                      playing && !completed ? await player.pause() : await player.play();
                    },
                  ),
                  Expanded(
                    child: InkSlider(
                      name: 'play_position'.tr,
                      describe: (v) => Fmt.duration(total * v),
                      value: total.inMilliseconds == 0 ? 0 : (p.inMilliseconds / total.inMilliseconds).clamp(0, 1),
                      onChanged: total.inMilliseconds == 0
                          ? null
                          : (v) => player.seek(Duration(milliseconds: (v * total.inMilliseconds).round())),
                    ),
                  ),
                  Text('${Fmt.duration(p)} / ${Fmt.duration(total)}', style: context.text.labelSmall),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _VideoView extends StatefulWidget {
  const _VideoView({required this.path});
  final String path;
  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  late final _c = VideoPlayerController.file(File(widget.path));
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().then(
      (_) {
        if (mounted) setState(() {});
      },
      onError: (_) {
        if (mounted) setState(() => _failed = true);
      },
    );
    _c.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c.removeListener(_tick);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (_failed) {
      return Center(child: Text('preview_unsupported'.tr, style: context.text.bodyMedium));
    }
    if (!_c.value.isInitialized) return const BrandLoader();
    final v = _c.value;
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => v.isPlaying ? _c.pause() : _c.play(),
            child: Center(
              child: AspectRatio(
                aspectRatio: v.aspectRatio == 0 ? 16 / 9 : v.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_c),
                    AnimatedOpacity(
                      opacity: v.isPlaying ? 0 : 1,
                      duration: Motion.fast,
                      child: const CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.black45,
                        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                IconButton(
                  onPressed: () => v.isPlaying ? _c.pause() : _c.play(),
                  icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                ),
                Text(Fmt.duration(v.position), style: context.text.labelMedium),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                    child: VideoProgressIndicator(
                      _c,
                      allowScrubbing: true,
                      colors: VideoProgressColors(
                        playedColor: t.accent,
                        bufferedColor: t.line,
                        backgroundColor: t.sunken,
                      ),
                    ),
                  ),
                ),
                Text(Fmt.duration(v.duration), style: context.text.labelMedium),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PdfView extends StatefulWidget {
  const _PdfView({required this.path});
  final String path;
  @override
  State<_PdfView> createState() => _PdfViewState();
}

class _PdfViewState extends State<_PdfView> {
  late final _c = PdfControllerPinch(document: PdfDocument.openFile(widget.path));
  int _page = 1;
  int _pages = 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      children: [
        PdfViewPinch(
          controller: _c,
          backgroundDecoration: BoxDecoration(color: t.sunken),
          onDocumentLoaded: (d) => setState(() => _pages = d.pagesCount),
          onPageChanged: (p) => setState(() => _page = p),
          onDocumentError: (_) => Toast.show('preview_unsupported'.tr),
        ),
        if (_pages > 0)
          PositionedDirectional(
            bottom: Gap.lg,
            end: Gap.lg,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
              decoration: BoxDecoration(
                color: t.ink.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
              child: Text('$_page / $_pages', style: context.text.labelMedium?.copyWith(color: t.paper)),
            ),
          ),
      ],
    );
  }
}

/// Read-only, syntax-highlighted view of a code file.
class _CodePreview extends StatefulWidget {
  const _CodePreview({required this.path, required this.language});
  final String path;
  final CodeLanguage language;
  @override
  State<_CodePreview> createState() => _CodePreviewState();
}

class _CodePreviewState extends State<_CodePreview> {
  CodeLineEditingController? _c;

  @override
  void initState() {
    super.initState();
    File(widget.path).openRead(0, 1024 * 1024).fold<List<int>>([], (a, b) => a..addAll(b)).then((bytes) {
      if (!mounted) return;
      setState(() => _c = CodeLineEditingController.fromText(utf8.decode(bytes, allowMalformed: true)));
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return const BrandLoader();
    final t = context.tokens;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: CodeEditor(
        controller: c,
        readOnly: true,
        wordWrap: false,
        style: CodeEditorStyle(
          fontSize: 13,
          fontFamily: kCodeFont,
          backgroundColor: t.paper,
          codeTheme: CodeHighlightTheme(
            languages: {widget.language.id: CodeHighlightThemeMode(mode: widget.language.mode)},
            theme: t.isDark ? atomOneDarkTheme : atomOneLightTheme,
          ),
        ),
        indicatorBuilder: (context, editingController, chunkController, notifier) => Row(
          children: [
            DefaultCodeLineNumber(controller: editingController, notifier: notifier),
            const SizedBox(width: Gap.md),
          ],
        ),
      ),
    );
  }
}
