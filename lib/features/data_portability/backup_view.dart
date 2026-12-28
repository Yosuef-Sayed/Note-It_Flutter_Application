import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/errand.dart';
import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/file_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../clock/alarm_service.dart';
import '../privacy/unlock_panel.dart';
import '../privacy/vault_service.dart';
import '../notifications/notification_service.dart';
import '../notes/note_import.dart';
import 'backup_service.dart';

class BackupView extends StatefulWidget {
  const BackupView({super.key});
  @override
  State<BackupView> createState() => _BackupViewState();
}

class _BackupViewState extends State<BackupView> {
  final _svc = BackupService(sl<AppDatabase>(), sl<FileStorage>(), sl<ChangeTracker>());
  bool _busy = false;

  /// Waiting for the user, in a system sheet or a dialog: no spinner then.
  bool _asking = false;

  Future<T> _ask<T>(Future<T> Function() question) async {
    if (mounted) setState(() => _asking = true);
    try {
      return await question();
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } on BackupError catch (e) {
      Toast.error((e.reason == 'newer_version' ? 'backup_newer' : 'backup_invalid').tr);
    } catch (_) {
      Toast.show('something_wrong'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(File f, String mime) =>
      _ask(() => Errand.run(() => SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: mime)]))));

  Future<String?> _pickOne() async {
    final f = await _ask(() => Errand.run(() => FilePicker.pickFile(dialogTitle: 'import'.tr)));
    if (f == null) return null;
    if (f.path != null) return f.path;
    final tmp = await sl<FileStorage>().tempDir();
    final dest = '${tmp.path}/${DateTime.now().microsecondsSinceEpoch}_${FileStorage.sanitizeFileName(f.name)}';
    await f.xFile.saveTo(dest);
    return dest;
  }

  /// Copies the app made before it replaced what was on this phone.
  var _copies = const <(File, DateTime, int)>[];

  @override
  void initState() {
    super.initState();
    unawaited(_findCopies());
  }

  Future<void> _findCopies() async {
    final found = <(File, DateTime, int)>[];
    await for (final f in (await sl<FileStorage>().copiesDir()).list()) {
      if (f is! File) continue;
      final s = await f.stat();
      found.add((f, s.modified, s.size));
    }
    found.sort((a, b) => b.$2.compareTo(a.$2));
    if (mounted) setState(() => _copies = found);
  }

  Future<void> _copyActions(File f) => Dialogs.sheet<void>(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetAction(
          icon: Icons.settings_backup_restore_rounded,
          label: 'backup_restore_action'.tr,
          onTap: () {
            Get.back<void>();
            unawaited(_run(() => _restore(f.path)));
          },
        ),
        SheetAction(
          icon: Icons.ios_share_rounded,
          label: 'share'.tr,
          onTap: () {
            Get.back<void>();
            unawaited(_run(() => _share(f, 'application/zip')));
          },
        ),
        SheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'delete'.tr,
          danger: true,
          onTap: () async {
            Get.back<void>();
            if (!await Dialogs.confirm(
              title: 'copies_delete'.tr,
              message: 'copies_delete_body'.tr,
              confirmLabel: 'delete'.tr,
              destructive: true,
            )) {
              return;
            }
            await f.delete();
            await _findCopies();
          },
        ),
      ],
    ),
  );

  Future<void> _restore(String path) async {
    final sure = await _ask(
      () => Dialogs.confirm(title: 'backup_restore_action'.tr, message: 'backup_restore_confirm'.tr),
    );
    if (!sure) return;
    final r = await _svc.restore(path, foreignKey: (vault) => _ask(() => _foreignKey(vault)));
    await Get.find<AlarmService>().resync();
    await Get.find<NotificationService>().rescheduleAll();
    Toast.show(
      '${'backup_restored'.trWith({'notes': r.notes, 'tasks': r.tasks})}${r.files > 0 ? ' · ${'including_files'.trWith({'count': r.files})}' : ''}'
      '${r.lockedOut > 0 ? ' · ${'private_left_out'.trWith({'n': r.lockedOut})}' : ''}',
    );
  }

  /// Notes from another private space need its recovery code and this one
  /// open, since they are encrypted again for it.
  static Future<Uint8List?> _foreignKey(Map<Object?, Object?> vault) async {
    while (true) {
      final code = await Dialogs.prompt(
        title: 'recovery_enter'.tr,
        help: 'private_backup_code'.tr,
        hint: 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX',
        action: 'continue'.tr,
      );
      if (code == null) return null;
      final key = VaultService.keyOf(vault, code);
      if (key != null) return await PrivacyGate.ensure() ? key : null;
      Toast.error('recovery_wrong'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget tile(IconData icon, String title, String? sub, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: MarginCard(
        padding: const EdgeInsets.all(Gap.md),
        onTap: _busy ? null : onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(Gap.sm),
              decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(Radii.sm)),
              child: Icon(icon, color: t.accent),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleSmall),
                  if (sub != null) Text(sub, style: context.text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text('backup_title'.tr)),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(Gap.xl),
            children: [
              Text('backup_subtitle'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
              const SizedBox(height: Gap.lg),
              tile(
                Icons.inventory_2_outlined,
                'backup_create'.tr,
                'backup_create_desc'.tr,
                () => _run(() async {
                  final info = await PackageInfo.fromPlatform();
                  final f = await _svc.createBackup(appVersion: info.version);
                  Toast.show('backup_done'.tr);
                  await _share(f, 'application/zip');
                }),
              ),
              tile(
                Icons.settings_backup_restore_rounded,
                'backup_restore_action'.tr,
                'backup_restore_desc'.tr,
                () => _run(() async {
                  final path = await _pickOne();
                  if (path != null) await sl<FileStorage>().usePicked(path, _restore);
                }),
              ),
              if (_copies.isNotEmpty) ...[
                SectionHeader('copies_title'.tr),
                Text('copies_body'.tr, style: context.text.bodySmall),
                const SizedBox(height: Gap.sm),
                for (final (file, at, bytes) in _copies)
                  tile(
                    Icons.history_rounded,
                    DateFormat.yMMMMd(Get.locale?.languageCode).add_jm().format(at),
                    Fmt.bytes(bytes),
                    () => _copyActions(file),
                  ),
              ],
              SectionHeader('export_section'.tr),
              tile(
                Icons.description_outlined,
                'export_notes_md'.tr,
                VaultService.to.exists.value ? 'private_not_exported'.tr : null,
                () => _run(() async {
                  await _share(await _svc.exportNotes(), 'application/zip');
                }),
              ),
              tile(
                Icons.table_chart_outlined,
                'export_tasks_csv'.tr,
                null,
                () => _run(() async {
                  await _share(await _svc.exportTasksCsv(), 'text/csv');
                }),
              ),
              SectionHeader('import_section'.tr),
              tile(
                Icons.note_add_outlined,
                'import_text'.tr,
                'import_text_desc'.tr,
                () => _run(() => _ask(NoteImport.pickAndImport)),
              ),
              tile(
                Icons.playlist_add_rounded,
                'import_tasks_csv'.tr,
                null,
                () => _run(() async {
                  final path = await _pickOne();
                  if (path == null) return;
                  final n = await sl<FileStorage>().usePicked(path, (path) => _svc.importTasksCsv(File(path)));
                  await Get.find<NotificationService>().rescheduleAll();
                  Toast.show('import_done'.trWith({'count': n}));
                }),
              ),
            ],
          ),
          if (_busy && !_asking)
            Positioned.fill(
              child: ColoredBox(
                color: t.paper.withValues(alpha: 0.6),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: Gap.md),
                      Text('working'.tr),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
