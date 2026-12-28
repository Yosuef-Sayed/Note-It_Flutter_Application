import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/paper.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../notes/note_actions.dart';
import '../notes/widgets/note_card.dart';
import '../security/security_view.dart';
import 'unlock_panel.dart';
import 'vault_service.dart';
import 'vault_setup_view.dart';

/// Shows [child] only while the private space is open. When it closes, the
/// contents are gone at once and the app returns to where it started.
class PrivateScreen extends StatefulWidget {
  const PrivateScreen({super.key, required this.child, this.note = false});
  final Widget child;

  /// It is a locked note, which may lock again as it closes.
  final bool note;
  @override
  State<PrivateScreen> createState() => _PrivateScreenState();
}

class _PrivateScreenState extends State<PrivateScreen> {
  late final Worker _w;

  @override
  void initState() {
    super.initState();
    widget.note ? VaultService.to.noteOpened() : VaultService.to.entered();
    _w = ever(VaultService.to.open, (open) {
      if (open || !mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => Get.until((r) => r.isFirst));
    });
  }

  @override
  void dispose() {
    _w.dispose();
    widget.note ? VaultService.to.noteClosed() : VaultService.to.left();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Obx(() => VaultService.to.open.value ? widget.child : const Scaffold(body: SizedBox.shrink()));
}

/// Every locked and hidden note, behind the lock.
class PrivateSpaceView extends StatefulWidget {
  const PrivateSpaceView({super.key});
  @override
  State<PrivateSpaceView> createState() => _PrivateSpaceViewState();
}

class _PrivateSpaceViewState extends State<PrivateSpaceView> {
  @override
  void initState() {
    super.initState();
    VaultService.to.entered();
  }

  @override
  void dispose() {
    VaultService.to.left();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = VaultService.to;
    return Obx(() {
      if (!v.exists.value) return const _Intro();
      final open = v.open.value;
      return Scaffold(
        appBar: AppBar(
          title: Text('private_space'.tr),
          actions: [
            if (open) ...[
              IconButton(tooltip: 'lock_now'.tr, icon: const Icon(Icons.lock_outline_rounded), onPressed: v.close),
              IconButton(tooltip: 'settings'.tr, icon: const Icon(Icons.tune_rounded), onPressed: _settings),
            ],
          ],
        ),
        floatingActionButton: open
            ? FloatingActionButton.extended(
                heroTag: 'new-private-note',
                backgroundColor: context.tokens.ink,
                foregroundColor: context.tokens.paper,
                onPressed: _newNote,
                icon: const Icon(Icons.edit_rounded),
                label: Text('new_note'.tr),
              )
            : null,
        body: SafeArea(
          child: open
              ? const _Notes()
              : Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Gap.xl),
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: const UnlockPanel()),
                  ),
                ),
        ),
      );
    });
  }

  static Future<void> _newNote() async {
    final repo = sl<NoteRepository>();
    final n = await repo.create();
    await repo.setLock(n.id, LockLevel.hidden);
    await Get.toNamed(Routes.note, arguments: n.id);
  }

  static Future<void> _settings() => Dialogs.sheet<void>(
    Obx(() {
      final v = VaultService.to;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChoiceTile<int>(
            icon: Icons.timer_outlined,
            title: 'auto_lock'.tr,
            help: 'auto_lock_help'.tr,
            value: v.autoLock.value,
            onChanged: v.setAutoLock,
            options: SecurityView.autoLockOptions(),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.sticky_note_2_outlined),
            title: Text('lock_on_close'.tr),
            subtitle: Text('lock_on_close_desc'.tr),
            value: v.lockOnClose.value,
            onChanged: v.setLockOnClose,
          ),
          const QuickUnlockSwitch(),
          const DiscreetSwitch(),
          SheetAction(
            icon: Icons.key_rounded,
            label: 'change_lock'.tr,
            onTap: () {
              Get.back();
              Get.to<bool>(() => const VaultSetupView(change: true));
            },
          ),
          SheetAction(
            icon: Icons.emergency_outlined,
            label: 'new_recovery_code'.tr,
            onTap: () async {
              Get.back();
              final ok = await Dialogs.confirm(title: 'new_recovery_code'.tr, message: 'new_recovery_code_body'.tr);
              if (!ok || !v.isOpen) return;
              final code = await v.newRecoveryCode();
              await Get.to<void>(() => _NewCode(code: code));
            },
          ),
          const SizedBox(height: Gap.md),
        ],
      );
    }),
  );
}

class _NewCode extends StatelessWidget {
  const _NewCode({required this.code});
  final String code;
  @override
  Widget build(BuildContext context) => PrivateScreen(
    child: Scaffold(
      appBar: AppBar(title: Text('new_recovery_code'.tr)),
      body: ListView(
        padding: const EdgeInsets.all(Gap.xl),
        children: [RecoveryCodeCard(code: code, onDone: Get.back)],
      ),
    ),
  );
}

class _Intro extends StatelessWidget {
  const _Intro();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('private_space'.tr)),
    body: Center(
      child: SingleChildScrollView(
        child: EmptyState(
          illustration: Illustration.privacy,
          title: 'private_intro_title'.tr,
          body: 'private_intro_body'.tr,
          action: FilledButton.icon(
            onPressed: () => Get.to<bool>(() => const VaultSetupView()),
            icon: const Icon(Icons.lock_rounded),
            label: Text('set_up'.tr),
          ),
        ),
      ),
    ),
  );
}

class _Notes extends StatefulWidget {
  const _Notes();
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  late final _stream = sl<NoteRepository>().watchNotes(const NoteQuery(private: true));

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Note>>(
    stream: _stream,
    builder: (context, snap) {
      final notes = snap.data;
      if (notes == null) return const SkeletonList();
      if (notes.isEmpty) {
        return EmptyState(illustration: Illustration.privacy, title: 'private_empty'.tr, body: 'private_empty_body'.tr);
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, 110),
        itemCount: notes.length,
        separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
        itemBuilder: (_, i) => NoteCard(note: notes[i], list: true, onLongPress: () => NoteActions.sheet(notes[i])),
      );
    },
  );
}
