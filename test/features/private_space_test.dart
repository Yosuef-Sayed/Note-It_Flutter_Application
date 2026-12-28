import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/notes/note_editor_view.dart';
import 'package:note_it/features/privacy/private_space_view.dart';
import 'package:note_it/features/privacy/unlock_panel.dart';
import 'package:note_it/features/privacy/vault_service.dart';
import 'package:note_it/features/search/search_view.dart';
import 'package:note_it/features/settings/settings_view.dart';
import 'package:note_it/features/shell/home_shell.dart';
import 'package:note_it/features/shell/tools_hub.dart';

import '../support/harness.dart';

void main() {
  Future<void> make(WidgetTester tester) async {
    await tester.runAsync(() async {
      await VaultService.to.create(VaultMethod.pin, '482913');
      final repo = sl<NoteRepository>();
      final locked = await repo.create(title: 'Bank safe', plainText: 'the code is 7731');
      await repo.setLock(locked.id, LockLevel.locked);
      final hidden = await repo.create(title: 'Surprise party', plainText: 'for Mona');
      await repo.setLock(hidden.id, LockLevel.hidden);
      await repo.create(title: 'Groceries', plainText: 'milk');
    });
  }

  for (final (locale, notes) in [(const Locale('en'), 'Notes'), (const Locale('ar'), 'الملاحظات')]) {
    appTest('nobody looking around finds it, its owner does (${locale.languageCode})', (tester) async {
      await Harness.pump(tester, const Scaffold(), locale: locale);
      ToolsHub.open();
      await Harness.settle(tester);
      expect(find.text('private_space'.tr), findsOneWidget, reason: 'offered until it is set up');
      Get.back<void>();
      await Harness.settle(tester);

      await make(tester);
      await tester.runAsync(VaultService.to.close);
      await Harness.pump(tester, const Scaffold(), locale: locale);
      ToolsHub.open();
      await Harness.settle(tester);
      expect(find.text('archive'.tr), findsWidgets);
      expect(find.text('private_space'.tr), findsNothing);
      Get.back<void>();
      await Harness.settle(tester);
      await Harness.pump(tester, const SettingsView(), locale: locale);
      expect(find.text('private_space'.tr, skipOffstage: false), findsNothing);

      await Harness.pump(tester, const HomeShell(), locale: locale);
      await tester.longPress(find.descendant(of: find.byType(InkDock), matching: find.text(notes)));
      await Harness.settle(tester);
      expect(find.byType(PrivateSpaceView), findsOneWidget);
      expect(find.byType(UnlockPanel), findsOneWidget);
      expect(find.textContaining('Surprise'), findsNothing);
    });
  }

  appTest('private words turn up nowhere outside, even while it is open', (tester) async {
    await make(tester);
    expect(VaultService.to.isOpen, isTrue);
    await Harness.pump(tester, const HomeShell());
    for (final tab in ['Today', 'Notes']) {
      await tester.tap(find.descendant(of: find.byType(InkDock), matching: find.text(tab)));
      await Harness.settle(tester);
      expect(find.textContaining('Bank safe'), findsNothing, reason: tab);
      expect(find.textContaining('7731'), findsNothing, reason: tab);
      expect(find.textContaining('Surprise'), findsNothing, reason: tab);
    }
    await Harness.pump(tester, const SearchView());
    for (final q in ['7731', 'Surprise', 'Mona', 'Bank']) {
      await tester.enterText(find.byType(TextField).first, q);
      await tester.pump(const Duration(milliseconds: 500));
      await Harness.settle(tester);
      expect(find.textContaining('party'), findsNothing);
      expect(find.textContaining('the code'), findsNothing);
    }
    await tester.enterText(find.byType(TextField).first, 'milk');
    await tester.pump(const Duration(milliseconds: 500));
    await Harness.settle(tester);
    expect(find.textContaining('Groceries', findRichText: true), findsWidgets);
  });

  appTest('left alone, an open private note closes and shows nothing', (tester) async {
    await make(tester);
    await Harness.pump(tester, const HomeShell());
    Get.to<void>(() => const PrivateSpaceView());
    await Harness.settle(tester);
    await tester.tap(find.textContaining('Bank safe'));
    await Harness.settle(tester);
    expect(find.byType(NoteEditorView), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
    await Harness.settle(tester);
    expect(VaultService.to.isOpen, isFalse);
    expect(find.byType(NoteEditorView), findsNothing);
    expect(find.textContaining('7731', findRichText: true), findsNothing);
  });
}
