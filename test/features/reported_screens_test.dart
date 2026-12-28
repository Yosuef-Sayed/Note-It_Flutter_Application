import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/services/settings_service.dart';
import 'package:nauta/core/theme/app_theme.dart';
import 'package:nauta/core/widgets/common.dart';
import 'package:nauta/core/widgets/filters.dart';
import 'package:nauta/core/widgets/ink_icons.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/ai_assistant/note_ai_tools.dart';
import 'package:nauta/features/ai_assistant/proposal_card.dart';
import 'package:nauta/features/counters/counters_view.dart';
import 'package:nauta/features/flashcards/deck_view.dart';
import 'package:nauta/features/notes/code/code_note_view.dart';
import 'package:nauta/features/notes/note_editor_view.dart';
import 'package:nauta/features/notes/notes_view.dart';
import 'package:nauta/features/settings/settings_view.dart';
import 'package:nauta/features/shared/tags_filter.dart';
import 'package:nauta/features/shell/home_shell.dart';
import 'package:nauta/features/tasks/tasks_view.dart';
import 'package:nauta/features/voice_recording/capture_view.dart';

import '../support/harness.dart';

/// Changes data while a screen is showing it. The screen's own queries run on
/// the test's clock, so the change has to as well.
Future<void> change(WidgetTester tester, Future<void> Function() body) async {
  var done = false;
  unawaited(body().whenComplete(() => done = true));
  for (var i = 0; i < 40 && !done; i++) {
    await Harness.settle(tester, 1);
  }
  expect(done, isTrue);
  await Harness.settle(tester);
}

/// What the person using the app reported, one test per point.
void main() {
  Finder pill(String label) => find.byWidgetPredicate((w) => w is FilterPill && w.label == label);
  int? countOn(WidgetTester tester, String label) => tester.widget<FilterPill>(pill(label)).count;

  group('one Create button', () {
    Future<void> notes(WidgetTester tester, {Locale locale = const Locale('en')}) async {
      await tester.runAsync(() => sl<NoteRepository>().create(title: 'Budget', plainText: 'x'));
      await Harness.pump(tester, const HomeShell(), locale: locale);
      Get.find<ShellController>().go(1);
      await Harness.settle(tester);
    }

    for (final locale in const [Locale('en'), Locale('ar')]) {
      appTest('opens two choices above itself and closes beside it ($locale)', (tester) async {
        await notes(tester, locale: locale);
        final main = find.widgetWithText(FloatingActionButton, 'create'.tr);
        final at = tester.getRect(main);
        expect(find.text('new_code_note'.tr), findsNothing);

        await tester.tap(main);
        await Harness.settle(tester);
        final note = tester.getRect(find.widgetWithText(FloatingActionButton, 'new_note'.tr));
        final code = tester.getRect(find.widgetWithText(FloatingActionButton, 'new_code_note'.tr));
        expect(note.bottom, lessThanOrEqualTo(code.top));
        expect(code.bottom, lessThanOrEqualTo(at.top));
        // The button did not move when it opened.
        expect(tester.getRect(main.last), at);
        // Everything lines up on the button's own side.
        final rtl = locale.languageCode == 'ar';
        for (final r in [note, code]) {
          expect(rtl ? r.left : r.right, moreOrLessEquals(rtl ? at.left : at.right, epsilon: 0.5));
        }

        await tester.tapAt(const Offset(195, 200));
        await Harness.settle(tester);
        expect(find.text('new_code_note'.tr), findsNothing);
        expect(find.byType(NoteEditorView), findsNothing);
      });
    }

    appTest('starts a note or a code file', (tester) async {
      await notes(tester);
      for (final (label, page) in [('New note', NoteEditorView), ('New code file', CodeNoteView)]) {
        await tester.tap(find.widgetWithText(FloatingActionButton, 'Create'));
        await Harness.settle(tester);
        await tester.tap(find.text(label));
        await Harness.settle(tester, 20);
        expect(find.byType(page), findsOneWidget, reason: label);
        await tester.binding.handlePopRoute();
        await Harness.settle(tester, 20);
      }
    });
  });

  appTest('note filters show how many notes each would leave', (tester) async {
    final notes = sl<NoteRepository>();
    late String folder, work, home;
    await tester.runAsync(() async {
      final org = sl<OrganizationRepository>();
      folder = (await org.createFolder('Uni', 0xFF5B4BE0)).id;
      work = (await org.createTag('work', 0xFF5B4BE0)).id;
      home = (await org.createTag('home', 0xFF2E8B57)).id;
      final a = await notes.create(title: 'A', plainText: 'x', folderId: folder, tagIds: [work]);
      await notes.setFavorite(a.id, true);
      await notes.create(title: 'B', plainText: 'x', tagIds: [work, home]);
      await notes.create(title: 'C', plainText: 'x', folderId: folder);
    });
    await Harness.pump(tester, const Scaffold(body: NotesView()), size: const Size(900, 844));
    expect(countOn(tester, 'All'), 3);
    expect(countOn(tester, 'Favorites'), 1);
    expect(countOn(tester, 'Uni'), 2);
    expect(find.text('(3)'), findsOneWidget);

    // Tags are one entry with a menu, however many there are.
    expect(find.text(tagLabel('work')), findsNothing);
    await tester.tap(pill('Tags'));
    await Harness.settle(tester);
    final rows = find.byType(CheckboxMenuButton);
    expect(rows, findsNWidgets(2));
    String rowCount(String name) => tester
        .widget<Text>(
          find
              .descendant(of: find.widgetWithText(CheckboxMenuButton, tagLabel(name)), matching: find.byType(Text))
              .last,
        )
        .data!;
    expect(rowCount('work'), '2');
    expect(rowCount('home'), '1');
    await tester.tap(find.widgetWithText(CheckboxMenuButton, tagLabel('work')));
    await Harness.settle(tester);
    // Still open, so another can be ticked right away.
    expect(rows, findsNWidgets(2));
    expect(Get.find<NotesController>().tagIds, {work});
    expect(countOn(tester, tagLabel('work')), 2);
    expect(countOn(tester, 'Uni'), 1, reason: 'counts go with the chosen tag');
    await tester.tap(find.widgetWithText(CheckboxMenuButton, tagLabel('home')));
    await Harness.settle(tester);
    expect(countOn(tester, '${tagLabel('home')} +1'), 1);
    await tester.tap(find.text('Clear tags'));
    await Harness.settle(tester);
    expect(Get.find<NotesController>().tagIds, isEmpty);

    // Adding, editing and removing are counted at once.
    late String d;
    await change(tester, () async {
      d = (await notes.create(title: 'D', plainText: 'x', folderId: folder)).id;
      await notes.setFavorite(d, true);
    });
    expect((countOn(tester, 'All'), countOn(tester, 'Favorites'), countOn(tester, 'Uni')), (4, 2, 3));
    await change(tester, () => notes.trash(d));
    expect((countOn(tester, 'All'), countOn(tester, 'Favorites'), countOn(tester, 'Uni')), (3, 1, 2));
  });

  appTest('task filters show counts and one Tags entry', (tester) async {
    await tester.runAsync(() async {
      final org = sl<OrganizationRepository>();
      final tags = [for (var i = 0; i < 12; i++) await org.createTag('t$i', 0xFF5B4BE0)];
      final tasks = sl<TaskRepository>();
      await tasks.create(title: 'one', tagIds: [tags.first.id]);
      await tasks.create(title: 'two');
    });
    await Harness.pump(tester, const Scaffold(body: TasksView()), size: const Size(1200, 844));
    expect(countOn(tester, 'All'), 2);
    expect(countOn(tester, 'Someday'), 2);
    expect(countOn(tester, 'Overdue'), 0);
    expect(find.byType(TagsFilter), findsOneWidget);
    await tester.tap(pill('Tags'));
    await Harness.settle(tester);
    await tester.tap(find.widgetWithText(CheckboxMenuButton, tagLabel('t0')));
    await Harness.settle(tester);
    expect(countOn(tester, 'All'), 1);
    expect(countOn(tester, tagLabel('t0')), 1);
  });

  group('messages sit at the bottom', () {
    Finder bar() => find.byKey(const ValueKey('toast'));

    appTest('right above the dock, and the button makes room', (tester) async {
      await tester.runAsync(() => sl<NoteRepository>().create(title: 'Budget', plainText: 'x'));
      await Harness.pump(tester, const HomeShell());
      Get.find<ShellController>().go(1);
      await Harness.settle(tester);
      final fab = find.widgetWithText(FloatingActionButton, 'Create');
      final before = tester.getRect(fab);
      Toast.show('Moved to Trash', actionLabel: 'Undo', onAction: () {});
      await Harness.settle(tester);
      final r = tester.getRect(bar());
      final dock = tester.getRect(find.byType(InkDock));
      expect(dock.top - r.bottom, inInclusiveRange(0, 12));
      expect(tester.getRect(fab).bottom, lessThanOrEqualTo(r.top));
      await tester.pump(const Duration(seconds: 4));
      expect(bar(), findsOneWidget, reason: 'Undo keeps its time');
      await tester.pump(const Duration(seconds: 1));
      await Harness.settle(tester);
      expect(bar(), findsNothing);
      expect(tester.getRect(fab), before);
    });

    appTest('at the very bottom of a plain page, above the keyboard and a toolbar', (tester) async {
      await Harness.pump(tester, const Scaffold(body: SizedBox.expand()));
      Toast.show('Saved');
      await Harness.settle(tester);
      expect(844 - tester.getRect(bar()).bottom, inInclusiveRange(4, 12));
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await Harness.settle(tester);
      expect(544 - tester.getRect(bar()).bottom, inInclusiveRange(4, 12));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump(const Duration(seconds: 3));
      await Harness.settle(tester);
      expect(bar(), findsNothing, reason: 'an ordinary message goes sooner than one with Undo');

      Get.to<void>(() => const NoteEditorView());
      await Harness.settle(tester, 20);
      Toast.show('Copied');
      await Harness.settle(tester);
      final toolbar = tester.getRect(find.byIcon(Icons.auto_awesome_rounded));
      expect(toolbar.top - tester.getRect(bar()).bottom, inInclusiveRange(0, 40));
    });
  });

  appTest('Back from Settings leads to where it was opened', (tester) async {
    await Harness.pump(tester, const HomeShell());
    final hub = find.byType(HubButton).hitTestable().first;
    await tester.tap(hub);
    await Harness.settle(tester);
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byIcon(Icons.tune_rounded)));
    await Harness.settle(tester, 20);
    expect(find.byType(SettingsView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await Harness.settle(tester, 20);
    expect(find.byType(BottomSheet), findsOneWidget, reason: 'the Tools sheet is still open');
    await tester.binding.handlePopRoute();
    await Harness.settle(tester, 20);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.longPress(hub);
    await Harness.settle(tester, 20);
    expect(find.byType(SettingsView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await Harness.settle(tester, 20);
    expect(find.byType(SettingsView), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  test('undo and redo are not mirrored in Arabic', () {
    expect(InkIcons.undo.matchTextDirection, isFalse);
    expect(InkIcons.redo.matchTextDirection, isFalse);
    // The same drawings as Flutter's own.
    expect(InkIcons.undo.codePoint, Icons.undo_rounded.codePoint);
    expect(InkIcons.redo.codePoint, Icons.redo_rounded.codePoint);
  });

  for (final b in Brightness.values) {
    appTest('the recording screen is ${b.name} in ${b.name} mode', (tester) async {
      await Harness.pump(tester, const CaptureView(), brightness: b);
      final page = tester.element(find.byType(CaptureView));
      final bg = tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor!;
      expect(bg.computeLuminance() > 0.5, b == Brightness.light);
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        final c = text.style?.color;
        if (c == null) continue;
        final (hi, lo) = c.computeLuminance() > bg.computeLuminance()
            ? (c.computeLuminance(), bg.computeLuminance())
            : (bg.computeLuminance(), c.computeLuminance());
        expect((hi + 0.05) / (lo + 0.05), greaterThan(4.5), reason: text.data);
      }
      expect(page.tokens.paper, bg);
    });
  }

  appTest('the review chart names its days and numbers', (tester) async {
    await Harness.pump(tester, const Scaffold(body: ReviewForecast([3, 0, 1, 0, 0, 12, 0])));
    expect(find.text('Cards to review in the next 7 days'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(4));
  });

  appTest('vibration strength has no Off; an earlier Off turns the switch off', (tester) async {
    final s = Get.find<SettingsService>();
    await tester.runAsync(() async {
      s.apply({'pref.vibration': 'off'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(s.haptics.value, isFalse);
    expect(s.vibration.value, 'normal');
    await tester.runAsync(() async {
      await s.setHaptics(true);
      await s.load();
    });
    expect(s.haptics.value, isTrue, reason: 'turning it back on lasts');
  });

  appTest('counters open without errors in Arabic', (tester) async {
    await Harness.pump(tester, const CountersView(), locale: const Locale('ar'));
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    appTest('tasks found in a note are shown first, saved on request, and can be taken back ($locale)', (tester) async {
      const body =
          '[{"insert":"Book the train"},{"insert":"\\n","attributes":{"list":"checked"}},'
          '{"insert":"Call the hotel"},{"insert":"\\n","attributes":{"list":"unchecked"}},'
          '{"insert":"احجز المركب"},{"insert":"\\n","attributes":{"list":"unchecked"}}]';
      final n = (await tester.runAsync(
        () => sl<NoteRepository>().create(title: 'Trip', body: body, plainText: 'Book the train'),
      ))!;
      await Harness.pump(tester, const HomeShell(), locale: locale);
      unawaited(Get.to<void>(() => const NoteEditorView(), arguments: n.id));
      await Harness.settle(tester);
      Future<List<TaskItem>> tasks() async => (await tester.runAsync(() => sl<TaskRepository>().allActive()))!;

      await tester.tap(find.byTooltip('ai_tools'.tr));
      await Harness.settle(tester);
      await tester.scrollUntilVisible(
        find.widgetWithText(ActionChip, 'note_to_tasks'.tr),
        120,
        scrollable: find.descendant(of: find.byType(EditorAiPanel), matching: find.byType(Scrollable)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, 'note_to_tasks'.tr));
      for (var i = 0; i < 20 && find.byType(ProposalCard).evaluate().isEmpty; i++) {
        await Harness.settle(tester, 1);
      }
      await Harness.settle(tester);
      expect(find.byType(ProposalCard), findsNWidgets(2));
      expect(await tasks(), isEmpty);

      await tester.tap(find.byType(Checkbox).last);
      await Harness.settle(tester);
      await change(tester, () => tester.tap(find.widgetWithText(FilledButton, 'save'.tr)));
      expect((await tasks()).map((t) => t.title), ['Call the hotel']);
      expect(find.byType(ProposalCard), findsNothing);

      await change(tester, () => tester.tap(find.text('undo'.tr)));
      expect(await tasks(), isEmpty);
    });
  }
}
