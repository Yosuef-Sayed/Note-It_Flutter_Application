import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../voice_recording/capture_pipeline.dart';
import 'device_profile.dart';
import 'model_catalog.dart';
import 'model_manager.dart';

class ModelsView extends StatelessWidget {
  const ModelsView({super.key});

  @override
  Widget build(BuildContext context) {
    final m = Get.find<ModelManager>();
    final t = context.tokens;
    m.device.refresh().then((p) => m.profile.value = p);
    return Scaffold(
      appBar: AppBar(title: Text('models_title'.tr)),
      body: Obx(() {
        final profile = m.profile.value;
        final _ = m.states.length; // subscribe to state changes
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('models_subtitle'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
                      const SizedBox(height: Gap.md),
                      if (profile.totalBytes > 0)
                        MetaPill(
                          icon: Icons.memory_rounded,
                          label: 'device_memory'.trWith({'ram': Fmt.bytes(profile.totalBytes)}),
                          filled: true,
                          color: t.accent,
                        ),
                    ],
                  ),
                ),
                const IllustrationView(Illustration.models, size: 96),
              ],
            ),
            _Section(
              kind: ModelKind.speech,
              title: 'models_speech'.tr,
              desc: 'models_speech_desc'.tr,
              icon: Icons.graphic_eq_rounded,
            ),
            _Section(
              kind: ModelKind.organizer,
              title: 'models_organizer'.tr,
              desc: 'models_organizer_desc'.tr,
              icon: Icons.auto_awesome_rounded,
            ),
            const SizedBox(height: Gap.lg),
            FutureBuilder<int>(
              future: m.installedBytes(),
              builder: (_, s) => Text(
                'model_storage_used'.trWith({'size': Fmt.bytes(s.data ?? 0)}),
                style: context.text.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.kind, required this.title, required this.desc, required this.icon});
  final ModelKind kind;
  final String title;
  final String desc;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final list = kind == ModelKind.speech ? speechModels : organizerModels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: Gap.xxl),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(Gap.sm),
              decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(Radii.sm)),
              child: Icon(icon, color: t.accent, size: 20),
            ),
            const SizedBox(width: Gap.md),
            Expanded(child: Text(title, style: context.text.titleLarge)),
          ],
        ),
        const SizedBox(height: Gap.xs),
        Text(desc, style: context.text.bodySmall),
        const SizedBox(height: Gap.md),
        for (final spec in list)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: _ModelCard(spec: spec),
          ),
      ],
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({required this.spec});
  final ModelSpec spec;

  String get _tierKey => switch (spec.tier) {
    ModelTier.lightweight => 'model_lightweight',
    ModelTier.balanced => 'model_balanced',
    ModelTier.highAccuracy => 'model_high_accuracy',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final m = Get.find<ModelManager>();
    final settings = Get.find<SettingsService>();
    return Obx(() {
      final state = m.stateOf(spec.id);
      final compat = MemoryPolicy.classify(spec, m.profile.value);
      final active =
          (spec.kind == ModelKind.speech ? settings.whisperModelId.value : settings.llmModelId.value) == spec.id &&
          state.phase == ModelPhase.installed;
      final incompatible = compat == Compatibility.incompatible && state.phase != ModelPhase.installed;
      return Opacity(
        opacity: incompatible ? 0.55 : 1,
        child: MarginCard(
          selected: active,
          railColor: active ? t.accent : (compat == Compatibility.recommended ? t.success : null),
          padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.md, Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tierKey.tr, style: context.text.titleMedium),
                        const SizedBox(height: 2),
                        Text('${spec.displayName} · ${Fmt.bytes(spec.sizeBytes)}', style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  _Speed(rank: spec.speedRank),
                ],
              ),
              const SizedBox(height: Gap.sm),
              Wrap(
                spacing: Gap.xs,
                runSpacing: Gap.xs,
                children: [
                  if (active)
                    MetaPill(icon: Icons.check_circle_rounded, label: 'model_active'.tr, color: t.accent, filled: true),
                  if (!active && state.phase == ModelPhase.installed)
                    MetaPill(label: 'model_installed'.tr, color: t.success, filled: true),
                  if (compat == Compatibility.recommended)
                    MetaPill(icon: Icons.thumb_up_alt_rounded, label: 'model_recommended'.tr, color: t.success),
                  if (incompatible)
                    MetaPill(icon: Icons.block_rounded, label: 'model_not_compatible'.tr, color: t.danger),
                ],
              ),
              if (state.phase == ModelPhase.downloading ||
                  state.phase == ModelPhase.paused ||
                  state.phase == ModelPhase.waitingRetry ||
                  state.phase == ModelPhase.queued ||
                  state.phase == ModelPhase.verifying) ...[
                const SizedBox(height: Gap.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: state.phase == ModelPhase.verifying || state.phase == ModelPhase.queued
                        ? null
                        : state.progress,
                  ),
                ),
                const SizedBox(height: Gap.xs),
                Text(switch (state.phase) {
                  ModelPhase.verifying => 'model_verifying'.tr,
                  ModelPhase.paused => '${'model_paused'.tr} · ${(state.progress * 100).round()}%',
                  ModelPhase.waitingRetry => '${'model_waiting_retry'.tr} · ${(state.progress * 100).round()}%',
                  _ =>
                    '${(state.progress * 100).round()}% · ${Fmt.bytes(spec.sizeBytes * state.progress)} / ${Fmt.bytes(spec.sizeBytes)}',
                }, style: context.text.labelSmall),
              ],
              if (state.phase == ModelPhase.failed) ...[
                const SizedBox(height: Gap.sm),
                Text(switch (state.failure) {
                  ModelFailure.checksum || ModelFailure.size => 'model_checksum_failed'.tr,
                  ModelFailure.storage => 'model_no_space'.tr,
                  _ => 'model_failed'.tr,
                }, style: context.text.bodySmall?.copyWith(color: t.danger)),
              ],
              const SizedBox(height: Gap.sm),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _Actions(spec: spec, state: state, active: active, incompatible: incompatible),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _Speed extends StatelessWidget {
  const _Speed({required this.rank});
  final int rank;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: switch (rank) {
        1 => 'model_speed_fast'.tr,
        2 => 'model_speed_medium'.tr,
        _ => 'model_speed_slow'.tr,
      },
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) Icon(Icons.bolt_rounded, size: 16, color: i < 4 - rank ? t.warning : t.line),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.spec, required this.state, required this.active, required this.incompatible});
  final ModelSpec spec;
  final ModelState state;
  final bool active;
  final bool incompatible;

  @override
  Widget build(BuildContext context) {
    final m = Get.find<ModelManager>();
    final t = context.tokens;
    Future<void> download() async {
      // Large downloads on cellular get a heads-up (never blocked). The
      // connectivity plugin is only used as a hint, never as proof.
      if (spec.sizeBytes > 300 * 1024 * 1024) {
        final c = await Connectivity().checkConnectivity();
        if (c.contains(ConnectivityResult.mobile) && !c.contains(ConnectivityResult.wifi)) {
          if (!await Dialogs.confirm(title: 'model_download'.tr, message: 'model_wifi_hint'.tr)) return;
        }
      }
      await m.download(spec);
    }

    switch (state.phase) {
      case ModelPhase.failed when state.failure == ModelFailure.network:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(onPressed: () => m.cancel(spec), child: Text('model_cancel'.tr)),
            FilledButton.tonalIcon(
              onPressed: () => m.retry(spec),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text('model_resume'.tr),
            ),
          ],
        );
      case ModelPhase.notInstalled || ModelPhase.failed:
        return FilledButton.tonalIcon(
          onPressed: incompatible ? null : download,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(state.phase == ModelPhase.failed ? 'retry'.tr : 'model_download'.tr),
        );
      case ModelPhase.queued || ModelPhase.downloading || ModelPhase.waitingRetry:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(onPressed: () => m.pause(spec), child: Text('model_pause'.tr)),
            TextButton(onPressed: () => m.cancel(spec), child: Text('model_cancel'.tr)),
          ],
        );
      case ModelPhase.paused:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.tonal(onPressed: () => m.resume(spec), child: Text('model_resume'.tr)),
            TextButton(onPressed: () => m.cancel(spec), child: Text('model_cancel'.tr)),
          ],
        );
      case ModelPhase.verifying:
        return const SizedBox.shrink();
      case ModelPhase.installed:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () async {
                if (await Dialogs.confirm(
                  title: 'model_delete'.tr,
                  message: 'model_delete_confirm'.tr,
                  destructive: true,
                )) {
                  await m.delete(spec);
                }
              },
              child: Text('model_delete'.tr, style: TextStyle(color: t.danger)),
            ),
            if (!active)
              FilledButton(
                onPressed: () async {
                  await m.select(spec);
                  await Get.find<CapturePipeline>().resumeWaiting();
                },
                child: Text('model_use'.tr),
              ),
          ],
        );
    }
  }
}
