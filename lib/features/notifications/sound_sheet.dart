import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/services/notify_kind.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';

/// One sound to choose from. Without an [asset] there is nothing the app
/// could play: silence, or the phone's own sound.
class SoundOption {
  const SoundOption(this.id, this.label, {this.asset, this.note});
  final String id, label;
  final String? asset, note;

  static List<SoundOption> get notifications => [
    for (final s in NotifySound.own) SoundOption(s, 'tone_$s'.tr, asset: NotifySound.asset(s)),
    SoundOption(NotifySound.system, 'tone_system'.tr, note: 'tone_system_desc'.tr),
    SoundOption(NotifySound.silent, 'tone_silent'.tr, note: 'tone_silent_desc'.tr),
  ];
}

/// Choose a sound by ear: the play button only plays, a tap on the name also
/// chooses it.
class SoundSheet extends StatefulWidget {
  const SoundSheet({super.key, required this.title, required this.options, required this.selected});
  final String title, selected;
  final List<SoundOption> options;

  static Future<String?> pick({required String title, required List<SoundOption> options, required String selected}) =>
      Dialogs.sheet<String>(SoundSheet(title: title, options: options, selected: selected));

  @override
  State<SoundSheet> createState() => _SoundSheetState();
}

class _SoundSheetState extends State<SoundSheet> {
  AudioPlayer? _audio;
  late String _selected = widget.selected;
  String? _playing;

  Future<void> _play(SoundOption o) async {
    final stop = _playing == o.id;
    setState(() => _playing = stop || o.asset == null ? null : o.id);
    try {
      final player = _audio ??= AudioPlayer();
      await player.stop();
      if (_playing != o.id) return;
      await player.setAsset(o.asset!);
      if (_playing != o.id) return;
      await player.play();
    } catch (_) {
      // No audio output, or another sound was tapped while this one loaded.
    }
    if (mounted && _playing == o.id) setState(() => _playing = null);
  }

  @override
  void dispose() {
    // Closed while a sound is still starting, the player objects.
    unawaited(_audio?.dispose().catchError((_) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
            child: Text(widget.title, style: context.text.titleLarge),
          ),
          const SizedBox(height: Gap.md),
          for (final o in widget.options)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.xs),
              child: Material(
                color: o.id == _selected ? t.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.md),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  selected: o.id == _selected,
                  leading: o.asset == null
                      ? SizedBox(
                          width: 48,
                          child: Icon(
                            o.id == NotifySound.silent ? Icons.volume_off_outlined : Icons.phone_android_rounded,
                          ),
                        )
                      : IconButton(
                          tooltip: (_playing == o.id ? 'stop' : 'play').tr,
                          icon: Icon(_playing == o.id ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded),
                          onPressed: () => _play(o),
                        ),
                  title: Text(o.label),
                  subtitle: o.note == null ? null : Text(o.note!),
                  trailing: o.id == _selected ? Icon(Icons.check_circle_rounded, color: t.accent) : null,
                  onTap: () {
                    Haptics.light();
                    setState(() => _selected = o.id);
                    if (_playing != o.id) _play(o);
                  },
                ),
              ),
            ),
          const SizedBox(height: Gap.md),
          FilledButton(
            onPressed: () => Get.back(result: _selected),
            child: Text('use_sound'.tr),
          ),
        ],
      ),
    );
  }
}
