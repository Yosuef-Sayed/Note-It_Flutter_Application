import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/services/settings_service.dart';
import 'package:nauta/core/theme/app_theme.dart';
import 'package:nauta/core/widgets/common.dart';
import 'package:nauta/core/widgets/filters.dart';
import 'package:nauta/core/widgets/ink_icons.dart';
import 'package:nauta/core/widgets/ink_slider.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/ai_assistant/note_ai_tools.dart';
import 'package:nauta/features/ai_assistant/proposal_card.dart';
import 'package:nauta/features/clock/clock_view.dart';
import 'package:nauta/features/clock/world_cities.dart';
import 'package:nauta/features/counters/counters_view.dart';
import 'package:nauta/features/flashcards/deck_view.dart';
import 'package:nauta/features/notes/code/code_note_view.dart';
import 'package:nauta/features/notes/note_editor_view.dart';
import 'package:nauta/features/notes/notes_view.dart';
import 'package:nauta/features/onboarding/onboarding_view.dart';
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
    expect(countOn(tester, '${tagLabel('home')} +1'), 2, reason: 'work or home');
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

  /// One entry for each way of carrying the tags Work, Personal and Uni.
  const carried = {
    'only work': ['work'],
    'only uni': ['uni'],
    'work and personal': ['work', 'personal'],
    'all three': ['work', 'personal', 'uni'],
    'work and another': ['work', 'other'],
    'only another': ['other'],
    'no tag': <String>[],
  };

  for (final kind in ['notes', 'tasks']) {
    appTest('several tags show $kind with any of them, within folder and favorites', (tester) async {
      final ids = <String, String>{};
      late String folder;
      await tester.runAsync(() async {
        final org = sl<OrganizationRepository>();
        folder = (await org.createFolder('Uni work', 0xFF5B4BE0)).id;
        for (final t in ['work', 'personal', 'uni', 'other']) {
          ids[t] = (await org.createTag(t, 0xFF5B4BE0)).id;
        }
        for (final MapEntry(key: title, value: tags) in carried.entries) {
          final tagIds = [for (final t in tags) ids[t]!];
          final inFolder = title == 'all three' || title == 'only another' ? folder : null;
          if (kind == 'notes') {
            final n = await sl<NoteRepository>().create(
              title: title,
              plainText: 'x',
              tagIds: tagIds,
              folderId: inFolder,
            );
            if (title == 'only work' || title == 'no tag') await sl<NoteRepository>().setFavorite(n.id, true);
          } else {
            await sl<TaskRepository>().create(title: title, tagIds: tagIds, folderId: inFolder);
          }
        }
      });
      final notes = kind == 'notes';
      await Harness.pump(
        tester,
        Scaffold(body: notes ? const NotesView() : const TasksView()),
        size: const Size(1200, 1600),
      );
      void expectShown(Set<String> titles) {
        for (final t in carried.keys) {
          expect(find.text(t), titles.contains(t) ? findsOneWidget : findsNothing, reason: t);
        }
      }

      Future<void> pick(List<String> names) async {
        await tester.tap(find.byType(TagsFilter));
        await Harness.settle(tester);
        for (final n in names) {
          await tester.tap(find.widgetWithText(CheckboxMenuButton, tagLabel(n)));
          await Harness.settle(tester);
        }
        await tester.tapAt(const Offset(1190, 1500));
        await Harness.settle(tester);
      }

      expectShown(carried.keys.toSet());
      await pick(['work']);
      expectShown({'only work', 'work and personal', 'all three', 'work and another'});
      await pick(['personal', 'uni']);
      const any = {'only work', 'only uni', 'work and personal', 'all three', 'work and another'};
      expectShown(any);
      expect(tester.widget<TagsFilter>(find.byType(TagsFilter)).shown, any.length);

      // A folder and favorites narrow that down.
      final n = notes ? Get.find<NotesController>() : null;
      n == null ? Get.find<TasksController>().folderId.value = folder : n.folderId.value = folder;
      await Harness.settle(tester);
      expectShown({'all three'});
      n == null ? Get.find<TasksController>().folderId.value = null : n.folderId.value = null;
      if (n != null) {
        n.favoritesOnly.value = true;
        await Harness.settle(tester);
        expectShown({'only work'});
        n.favoritesOnly.value = false;
      }
      await pick(['work', 'personal', 'uni']);
      expectShown(carried.keys.toSet());
    });
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    appTest('a world clock goes with its button, and stays gone (${locale.languageCode})', (tester) async {
      final db = sl<AppDatabase>();
      await tester.runAsync(WorldCities.load);
      await tester.runAsync(() => db.setKv('clock.zones', jsonEncode(['Asia/Tokyo', 'Europe/London', 'Asia/Dubai'])));
      Future<List<Object?>> saved() async =>
          (await tester.runAsync(() async => jsonDecode((await db.getKv('clock.zones'))!) as List))!;
      await Harness.pump(tester, const ClockView(), locale: locale, size: const Size(390, 1200), textScale: 1.3);
      await Harness.settle(tester, 20);
      final remove = find.byIcon(Icons.close_rounded);
      expect(remove, findsNWidgets(3));
      expect(tester.getSize(find.ancestor(of: remove.at(1), matching: find.byType(IconButton))).shortestSide, 48);
      await tester.tap(remove.at(1));
      await Harness.settle(tester);
      expect(remove, findsNWidgets(2), reason: 'at once');
      expect(await saved(), ['Asia/Tokyo', 'Asia/Dubai']);
      await tester.tap(find.text('undo'.tr));
      await Harness.settle(tester);
      expect(await saved(), ['Asia/Tokyo', 'Europe/London', 'Asia/Dubai'], reason: 'back in its place');
      await tester.tap(remove.first);
      await Harness.settle(tester);
      await tester.pump(const Duration(seconds: 6));
      await Harness.settle(tester);

      // Opened again, as after a restart.
      await tester.pumpWidget(const SizedBox());
      await Harness.pump(tester, const ClockView(), locale: locale, size: const Size(390, 1200));
      await Harness.settle(tester, 20);
      expect(remove, findsNWidgets(2));
      expect(await saved(), ['Europe/London', 'Asia/Dubai']);
    });
  }

  for (final (tap, code) in [('العربية', 'ar'), ('English', 'en')]) {
    appTest('choosing $tap at the start only chooses it', (tester) async {
      await Harness.pump(tester, const OnboardingView(), locale: Locale(code == 'ar' ? 'en' : 'ar'));
      final pages = find.byType(PageView);
      double page() => tester.widget<PageView>(pages).controller!.page!;
      await tester.tap(find.text(tap));
      await Harness.settle(tester, 25);
      expect(page(), 0, reason: 'still here, to look at the choice');
      expect(Get.locale?.languageCode, code);
      expect(Get.find<SettingsService>().localeCode.value, code);
      expect(Directionality.of(tester.element(pages)), code == 'ar' ? TextDirection.rtl : TextDirection.ltr);
      await tester.tap(find.text('continue'.tr));
      await Harness.settle(tester, 25);
      expect(page(), 1);
      expect(find.text('continue'.tr), findsWidgets);
    });
  }

  appTest('sliders have no dots along the track', (tester) async {
    await Harness.pump(
      tester,
      Scaffold(
        body: InkSlider(name: 'Size', value: 3, min: 1, max: 9, divisions: 8, onChanged: (_) {}),
      ),
    );
    final slider = find.byType(Slider);
    expect(SliderTheme.of(tester.element(slider)).tickMarkShape, SliderTickMarkShape.noTickMark);
    expect(tester.widget<Slider>(slider).divisions, 8, reason: 'it still stops at whole steps');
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

    for (final locale in const [Locale('en'), Locale('ar')]) {
      appTest('on Notes at the very bottom, and nothing moves (${locale.languageCode})', (tester) async {
        await tester.runAsync(() => sl<NoteRepository>().create(title: 'Budget', plainText: 'x'));
        await Harness.pump(tester, const HomeShell(), locale: locale);
        tester.view.viewPadding = const FakeViewPadding(bottom: 48);
        tester.view.padding = const FakeViewPadding(bottom: 48);
        Get.find<ShellController>().go(1);
        await Harness.settle(tester);
        final parts = [find.byType(FloatingActionButton).hitTestable(), find.byType(InkDock), find.text('Budget')];
        final before = [for (final f in parts) tester.getRect(f)];
        for (final undo in [true, false]) {
          Toast.show('Moved', actionLabel: undo ? 'Undo' : null, onAction: undo ? () {} : null);
          for (var i = 0; i < 12; i++) {
            await Harness.settle(tester, 1);
            expect([for (final f in parts) tester.getRect(f)], before);
          }
          final r = tester.getRect(bar());
          expect(844 - 24 - r.bottom, inInclusiveRange(4, 12), reason: 'just above the system\'s own bar');
          expect(before.first.overlaps(r), isFalse, reason: 'Create stays in reach');
          await tester.pump(const Duration(seconds: 2));
          await Harness.settle(tester, 6);
          expect(bar(), undo ? findsOneWidget : findsNothing, reason: 'Undo keeps its time');
          await tester.pump(const Duration(seconds: 3));
          await Harness.settle(tester);
          expect(bar(), findsNothing);
          expect([for (final f in parts) tester.getRect(f)], before);
        }
      });
    }

    appTest('above the keyboard when it is up', (tester) async {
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
