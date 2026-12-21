import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import 'attachment_strip.dart';

/// In-app preview for images, text and audio. Everything else shows file
/// details and opens in an external app — we never assume a format can be
/// rendered.
class AttachmentPreview extends StatelessWidget {
  const AttachmentPreview({super.key, required this.attachment, required this.path});
  final Attachment attachment;
  final String path;

  static Future<void> open(Attachment a) async {
    final path = await sl<AttachmentRepository>().absolutePath(a);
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
    if (a.isText && a.sizeBytes < 2 * 1024 * 1024) return _TextPreview(path: path);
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
              style: context.text.bodyMedium?.copyWith(fontFamily: 'monospace', height: 1.5),
            ),
          )
        : const Center(child: CircularProgressIndicator()),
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
                    child: Slider(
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
