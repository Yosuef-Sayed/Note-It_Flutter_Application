import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/errand.dart';
import '../../core/localization/app_translations.dart';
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

class ModelsView extends StatefulWidget {
  const ModelsView({super.key});
  @override
  State<ModelsView> createState() => _ModelsViewState();
}

class _ModelsViewState extends State<ModelsView> {
  final m = Get.find<ModelManager>();
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    m.device.refresh().then((now) {
      if (now.totalBytes > 0) m.profile.value = now;
    });
    // Something may have been copied over since the app started.
    m.findOnDevice();
  }

  Future<void> _import() async {
    final path = (await Errand.run(
      () => FilePicker.pickFile(
        dialogTitle: 'model_import'.tr,
        type: FileType.custom,
        allowedExtensions: [for (final e in ModelManager.modelExtensions) e.substring(1)],
      ),
    ))?.path;
    if (path == null || !mounted) return;
    // Not every file manager keeps to the filter.
    if (!ModelManager.modelExtensions.contains(p.extension(path).toLowerCase())) {
      Toast.error('model_import_type'.tr);
      return;
    }
    setState(() => _importing = true);
    // Pickers hand over a copy in the app's temporary folder.
    final temporary = p.isWithin((await getTemporaryDirectory()).path, path);
    final result = await m.importFile(path, ours: temporary);
    if (!mounted) return;
    setState(() => _importing = false);
    switch (result) {
      case ImportResult.installed:
        Toast.success('model_import_done'.tr);
      case ImportResult.unknownFile:
        Toast.error('model_import_unknown'.tr);
      case ImportResult.damaged:
        Toast.error('model_import_damaged'.tr);
      case ImportResult.noSpace:
        Toast.error('model_no_space'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('models_title'.tr)),
      body: Obx(() {
        final profile = m.profile.value;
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
            const _Found(),
            const _Section(kind: ModelKind.speech, icon: Icons.graphic_eq_rounded),
            const _Section(kind: ModelKind.organizer, icon: Icons.auto_awesome_rounded),
            const _Section(kind: ModelKind.scanner, icon: Icons.document_scanner_outlined),
            if (m.retired.isNotEmpty) _Retired(models: Map.of(m.retired)),
            const SizedBox(height: Gap.lg),
            Center(
              child: TextButton.icon(
                onPressed: _importing ? null : _import,
                icon: _importing
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.drive_folder_upload_outlined),
                label: Text((_importing ? 'model_verifying' : 'model_import').tr),
              ),
            ),
            Text('model_import_hint'.tr, style: context.text.bodySmall, textAlign: TextAlign.center),
            Center(
              child: TextButton.icon(
                onPressed: () => Dialogs.sheet<void>(const _Credits()),
                icon: const Icon(Icons.info_outline_rounded),
                label: Text('model_credits'.tr),
              ),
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

/// Model files that were on the device already and are now in use.
class _Found extends StatelessWidget {
  const _Found();

  @override
  Widget build(BuildContext context) {
    final m = Get.find<ModelManager>();
    final t = context.tokens;
    return Obx(() {
      if (m.found.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: Gap.lg),
        child: MarginCard(
          railColor: t.success,
          padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.xs, Gap.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('models_found'.tr, style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text('models_found_desc'.tr, style: context.text.bodySmall),
                    const SizedBox(height: Gap.sm),
                    for (final x in m.found)
                      Text(
                        '${x.label} · ${Fmt.bytes(x.sizeBytes)}',
                        textDirection: TextDirection.ltr,
                        style: context.text.labelMedium,
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'close'.tr,
                onPressed: m.found.clear,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// Whose models these are, for the people who want to know.
class _Credits extends StatelessWidget {
  const _Credits();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('model_credits'.tr, style: context.text.titleLarge),
            const SizedBox(height: Gap.xs),
            Text('model_credits_hint'.tr, style: context.text.bodySmall),
          ],
        ),
      ),
      const SizedBox(height: Gap.md),
      for (final p in allParts)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Gap.xl),
          title: Text(p.label, textDirection: TextDirection.ltr, textAlign: TextAlign.start),
          subtitle: Text(
            '${p.repo.split('/').first} · ${p.license}',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.start,
          ),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () =>
              launchUrl(Uri.parse(p.terms ?? 'https://huggingface.co/${p.repo}'), mode: LaunchMode.externalApplication),
        ),
    ],
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.kind, required this.icon});
  final ModelKind kind;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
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
            Expanded(child: Text('models_${kind.name}'.tr, style: context.text.titleLarge)),
          ],
        ),
        const SizedBox(height: Gap.xs),
        Text('models_${kind.name}_desc'.tr, style: context.text.bodySmall),
        const SizedBox(height: Gap.md),
        for (final o in optionsOf(kind))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: _OptionCard(option: o),
          ),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.option});
  final ModelOption option;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final m = Get.find<ModelManager>();
    return Obx(() {
      final state = m.stateOf(option);
      final profile = m.profile.value;
      final compat = MemoryPolicy.classify(option, profile);
      final installed = state.phase == ModelPhase.installed;
      final active = installed && m.chosen(option.kind)?.id == option.id;
      final tooLarge = compat == Compatibility.tooLarge && profile.totalBytes > 0;
      final percent = '${(state.progress * 100).floor()}%';
      final amount = 'n_of_m'.trWith({'n': Fmt.bytes(state.doneBytes), 'm': Fmt.bytes(state.totalBytes)});
      return Opacity(
        opacity: tooLarge && !installed ? 0.55 : 1,
        child: MarginCard(
          selected: active,
          railColor: active ? t.accent : (compat == Compatibility.recommended ? t.success : null),
          padding: const EdgeInsetsDirectional.fromSTEB(Gap.lg, Gap.md, Gap.md, Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('model_tier_${option.tier.name}'.tr, style: context.text.titleMedium),
                        const SizedBox(height: 2),
                        Text('model_${option.kind.name}_${option.tier.name}'.tr, style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  Text(Fmt.bytes(option.sizeBytes), style: context.text.labelLarge?.copyWith(color: t.inkSoft)),
                ],
              ),
              const SizedBox(height: Gap.sm),
              Wrap(
                spacing: Gap.xs,
                runSpacing: Gap.xs,
                children: [
                  if (active)
                    MetaPill(icon: Icons.check_circle_rounded, label: 'model_active'.tr, color: t.accent, filled: true)
                  else if (installed)
                    MetaPill(label: 'model_installed'.tr, color: t.success, filled: true),
                  if (compat == Compatibility.recommended)
                    MetaPill(icon: Icons.thumb_up_alt_rounded, label: 'model_recommended'.tr, color: t.success),
                  if (compat == Compatibility.slow)
                    MetaPill(icon: Icons.hourglass_bottom_rounded, label: 'model_slow_here'.tr, color: t.warning),
                  if (tooLarge) MetaPill(icon: Icons.block_rounded, label: 'model_not_compatible'.tr, color: t.danger),
                ],
              ),
              // One line, in place: the smaller speech models get words wrong.
              if (option.kind == ModelKind.speech && option.tier != ModelTier.high) ...[
                const SizedBox(height: Gap.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: t.warning),
                    const SizedBox(width: Gap.xs),
                    Expanded(child: Text('model_speech_warning_${option.tier.name}'.tr, style: context.text.bodySmall)),
                  ],
                ),
              ],
              for (final p in option.parts)
                if (p.terms case final terms? when !m.partInstalled(p)) ...[
                  const SizedBox(height: Gap.sm),
                  InkWell(
                    onTap: () => launchUrl(Uri.parse(terms), mode: LaunchMode.externalApplication),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                      child: Text(
                        'model_terms'.trWith({'model': '\u2066${p.label}\u2069'}),
                        style: context.text.bodySmall?.copyWith(decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                ],
              if (state.partial) ...[
                const SizedBox(height: Gap.sm),
                Text(
                  'model_shares'.trWith({'size': Fmt.bytes(state.totalBytes - state.doneBytes)}),
                  style: context.text.labelSmall,
                ),
              ],
              if (state.phase != ModelPhase.installed && state.phase != ModelPhase.notInstalled) ...[
                const SizedBox(height: Gap.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    // Moving without a number only while a file is checked,
                    // which takes seconds.
                    value: state.phase == ModelPhase.verifying ? null : state.progress,
                  ),
                ),
                const SizedBox(height: Gap.xs),
                Text(switch (state.phase) {
                  ModelPhase.verifying => 'model_verifying'.tr,
                  ModelPhase.queued => '${'model_starting'.tr} · $percent',
                  ModelPhase.paused => '${'model_paused'.tr} · $percent · $amount',
                  ModelPhase.waitingRetry => '${'model_waiting_retry'.tr} · $percent',
                  ModelPhase.downloading => [
                    percent,
                    amount,
                    if (state.mbPerSecond case final s?) '${s.toStringAsFixed(1)} MB/s',
                  ].join(' · '),
                  ModelPhase.failed => switch (state.failure) {
                    ModelFailure.checksum => 'model_checksum_failed'.tr,
                    ModelFailure.storage => 'model_no_space'.tr,
                    _ => 'model_failed'.tr,
                  },
                  _ => '',
                }, style: context.text.labelSmall?.copyWith(color: state.phase == ModelPhase.failed ? t.danger : null)),
                if (option.parts.length > 1) _Parts(option: option),
              ],
              const SizedBox(height: Gap.sm),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _Actions(option: option, state: state, active: active, tooLarge: tooLarge),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// What an unfinished option is made of and which pieces are ready.
class _Parts extends StatelessWidget {
  const _Parts({required this.option});
  final ModelOption option;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final m = Get.find<ModelManager>();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xs),
      child: Wrap(
        spacing: Gap.md,
        runSpacing: 2,
        children: [
          for (final p in option.parts)
            Builder(
              builder: (context) {
                final s = m.partState(p.id).phase;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      switch (s) {
                        ModelPhase.installed => Icons.check_circle_rounded,
                        ModelPhase.failed => Icons.error_outline_rounded,
                        _ => Icons.circle_outlined,
                      },
                      size: 14,
                      color: switch (s) {
                        ModelPhase.installed => t.success,
                        ModelPhase.failed => t.danger,
                        _ => t.inkFaint,
                      },
                    ),
                    const SizedBox(width: 4),
                    Text('model_part_${p.role.name}_${option.kind.name}'.tr, style: context.text.labelSmall),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.option, required this.state, required this.active, required this.tooLarge});
  final ModelOption option;
  final OptionState state;
  final bool active;
  final bool tooLarge;

  @override
  Widget build(BuildContext context) {
    final m = Get.find<ModelManager>();
    final t = context.tokens;

    Future<void> download() async {
      final free = m.profile.value.freeStorageBytes;
      final need = state.totalBytes - state.doneBytes;
      if (free > 0 && free < need + 300 * 1024 * 1024) {
        Toast.error('model_no_space_need'.trWith({'size': Fmt.bytes(need)}));
        return;
      }
      if (MemoryPolicy.classify(option, m.profile.value) == Compatibility.slow &&
          !await Dialogs.confirm(
            title: 'model_slow_title'.tr,
            message: 'model_slow_body'.tr,
            confirmLabel: 'model_download'.tr,
          )) {
        return;
      }
      // A heads-up on mobile data, never a refusal: the connection type is a
      // hint, not proof.
      if (option.sizeBytes > 100 * 1024 * 1024) {
        final c = await Connectivity().checkConnectivity();
        if (c.contains(ConnectivityResult.mobile) && !c.contains(ConnectivityResult.wifi)) {
          if (!await Dialogs.confirm(title: 'model_download'.tr, message: 'model_wifi_hint'.tr)) return;
        }
      }
      if (!await m.download(option)) Toast.error('model_not_compatible'.tr);
    }

    Future<void> askDelete() async {
      if (await Dialogs.confirm(title: 'model_delete'.tr, message: 'model_delete_confirm'.tr, destructive: true)) {
        await m.delete(option);
      }
    }

    Future<void> askCancel() async {
      final sure = await Dialogs.confirm(
        title: 'model_cancel_confirm'.tr,
        message: 'model_cancel_confirm_body'.tr,
        confirmLabel: 'model_cancel_yes'.tr,
        cancelLabel: 'model_cancel_no'.tr,
        destructive: true,
      );
      if (sure) await m.cancel(option);
    }

    final cancel = TextButton(onPressed: askCancel, child: Text('model_cancel'.tr));
    final buttons = switch (state.phase) {
      ModelPhase.notInstalled => [
        FilledButton.tonalIcon(
          onPressed: tooLarge ? null : download,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text('model_download'.tr),
        ),
      ],
      ModelPhase.failed => [
        cancel,
        FilledButton.tonalIcon(
          onPressed: () => m.resume(option),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text('retry'.tr),
        ),
      ],
      ModelPhase.queued ||
      ModelPhase.downloading ||
      ModelPhase.waitingRetry => [cancel, TextButton(onPressed: () => m.pause(option), child: Text('model_pause'.tr))],
      ModelPhase.paused => [
        cancel,
        FilledButton.tonal(onPressed: () => m.resume(option), child: Text('model_resume'.tr)),
      ],
      ModelPhase.verifying => [cancel],
      ModelPhase.installed => [
        TextButton(
          onPressed: askDelete,
          child: Text('model_delete'.tr, style: TextStyle(color: t.danger)),
        ),
        if (!active)
          FilledButton(
            onPressed: tooLarge
                ? null
                : () async {
                    await m.select(option);
                    await Get.find<CapturePipeline>().resumeWaiting();
                  },
            child: Text('model_use'.tr),
          ),
      ],
    };
    return Wrap(alignment: WrapAlignment.end, spacing: Gap.xs, children: buttons);
  }
}

/// Models of earlier versions that still take up space.
class _Retired extends StatelessWidget {
  const _Retired({required this.models});
  final Map<RetiredModel, int> models;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: Gap.xxl),
      Text('models_retired'.tr, style: context.text.titleMedium),
      const SizedBox(height: Gap.xs),
      Text('models_retired_desc'.tr, style: context.text.bodySmall),
      for (final MapEntry(key: m, value: bytes) in models.entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(m.label),
          subtitle: Text(Fmt.bytes(bytes)),
          trailing: IconButton(
            tooltip: 'delete'.tr,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              if (await Dialogs.confirm(
                title: 'model_delete'.tr,
                message: 'model_retired_delete'.tr,
                destructive: true,
              )) {
                await Get.find<ModelManager>().deleteRetired(m);
              }
            },
          ),
        ),
    ],
  );
}
