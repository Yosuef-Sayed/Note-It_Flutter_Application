import 'dart:async';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/core/localization/app_translations.dart';
import 'package:note_it/core/services/settings_service.dart';
import 'package:note_it/core/utils/formatters.dart';
import 'package:note_it/core/widgets/common.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/data/repositories/empty_items.dart';
import 'package:note_it/data/repositories/flashcard_repository.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/dashboard/today_view.dart';
import 'package:note_it/features/flashcards/deck_view.dart';
import 'package:note_it/features/flashcards/study_view.dart';
import 'package:note_it/features/notes/notes_view.dart';
import 'package:note_it/features/settings/settings_view.dart';
import 'package:note_it/features/shell/home_shell.dart';
import 'package:note_it/features/tasks/task_actions.dart';
import 'package:note_it/routes/app_routes.dart';

import '../support/harness.dart';

void main() {
  group('language', () {
    test('System picks the first phone language the app speaks', () {
      expect(SettingsService.deviceLanguage(const [Locale('en', 'EG')]), 'en');
      expect(SettingsService.deviceLanguage(const [Locale('fr'), Locale('ar', 'EG'), Locale('en')]), 'ar');
      expect(SettingsService.deviceLanguage(const [Locale('fr')]), 'en');
    });

    appTest('choosing System in Settings really clears the fixed language', (tester) async {
      final s = Get.find<SettingsService>();
      s.localeCode.value = 'en';
      await Harness.pump(tester, const SettingsView());
      await tester.scrollUntilVisible(find.byIcon(Icons.language_rounded), 300);
      await tester.ensureVisible(find.byIcon(Icons.language_rounded));
      await Harness.settle(tester);
      await tester.tap(find.byIcon(Icons.language_rounded));
      await Harness.settle(tester);
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('language_system'.tr)).first);
      await Harness.settle(tester);
      expect(s.localeCode.value, isNull);
    });
  });

  appTest('switching between grid and list keeps the notes, filter and sorting', (tester) async {
    await tester.runAsync(() async {
      final org = sl<OrganizationRepository>();
      final tag = await org.createTag('work', 0xFF5B4BE0);
      await sl<NoteRepository>().create(title: 'Budget', plainText: 'x', tagIds: [tag.id]);
      await sl<NoteRepository>().create(title: 'Recipes', plainText: 'y');
    });
    await Harness.pump(tester, const Scaffold(body: NotesView()));
    await Harness.settle(tester);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Recipes'), findsOneWidget);

    final c = Get.find<NotesController>();
    final settings = Get.find<SettingsService>();
    final grid = settings.notesGrid.value;
    final sort = c.sort.value;
    final tag = await tester.runAsync(() => sl<OrganizationRepository>().watchTags().first);
    c.toggleTag(tag!.single.id);
    await Harness.settle(tester);
    expect(find.text('Recipes'), findsNothing);

    for (var i = 0; i < 2; i++) {
      await tester.runAsync(() => settings.setNotesGrid(!settings.notesGrid.value));
      await Harness.settle(tester);
      expect(find.text('Budget'), findsOneWidget, reason: 'the filtered note stays visible');
      expect(find.text('Recipes'), findsNothing, reason: 'the filter stays on');
      expect(c.sort.value, sort);
    }
    expect(settings.notesGrid.value, grid);
  });

  appTest('all of the record button can be tapped, and nothing beside it is covered', (tester) async {
    await Harness.pump(tester, const HomeShell());
    await Harness.settle(tester, 5);
    final button = tester.getRect(find.byType(CaptureButton));
    bool onButton(Offset at) {
      final target = tester.renderObject(find.byType(CaptureButton));
      final hit = tester.hitTestOnBinding(at).path.map((e) => e.target).toSet();
      var found = false;
      void visit(RenderObject o) {
        found = found || hit.contains(o);
        o.visitChildren(visit);
      }

      visit(target);
      return found;
    }

    expect(button.width, button.height);
    expect(onButton(button.topCenter + const Offset(0, 6)), isTrue);
    expect(onButton(button.bottomCenter - const Offset(0, 6)), isTrue);
    // Next to the raised part, a touch goes to the page.
    final beside = button.topLeft + const Offset(-40, 10);
    final page = tester.renderObject(find.byType(FadeThroughStack));
    expect(tester.hitTestOnBinding(beside).path.any((e) => e.target == page || e.target is RenderIndexedStack), isTrue);
  });

  appTest('reviewing an empty deck says the deck is empty', (tester) async {
    final deck = await tester.runAsync(() => sl<FlashcardRepository>().createDeck(name: 'New', color: 0xFF5B4BE0));
    await Harness.pump(tester, const Scaffold());
    Get.toNamed<void>(Routes.study, arguments: StudyArgs.review(deckId: deck!.id));
    await Harness.settle(tester);
    expect(find.text('deck_empty_title'.tr), findsOneWidget);
    expect(find.text('all_caught_up'.tr), findsNothing);
  });

  appTest('saving a blank flashcard explains what is missing', (tester) async {
    final deck = await tester.runAsync(() => sl<FlashcardRepository>().createDeck(name: 'New', color: 0xFF5B4BE0));
    await Harness.pump(tester, const Scaffold());
    CardEditor.show(deckId: deck!.id);
    await Harness.settle(tester);
    await tester.tap(find.text('save'.tr));
    await Harness.settle(tester);
    expect(find.text('field_required'.tr), findsOneWidget);
    final n = await tester.runAsync(() => sl<FlashcardRepository>().countCards(deckId: deck.id));
    expect(n, 0);
  });

  appTest('blank leftovers are removed; drafts, files and history are not', (tester) async {
    await tester.runAsync(() async {
      final notes = sl<NoteRepository>();
      final db = sl<AppDatabase>();
      final blank = await notes.create(title: '', plainText: '');
      final titled = await notes.create(title: 'Idea', plainText: '');
      final fresh = await notes.create(title: '', plainText: '');
      final old = DateTime.now().toUtc().subtract(const Duration(days: 1));
      for (final id in [blank.id, titled.id]) {
        await db.customUpdate(
          'UPDATE notes SET updated_at = ? WHERE id = ?',
          variables: [Variable<DateTime>(old), Variable<String>(id)],
        );
      }
      final removed = await EmptyItems(db, notes, sl(), sl()).sweep();
      expect(removed, 1);
      expect(await notes.getNote(blank.id), isNull);
      expect(await notes.getNote(titled.id), isNotNull);
      expect(await notes.getNote(fresh.id), isNotNull, reason: 'someone may still be writing in it');
    });
  });

  appTest('subtasks keep the order they are dragged into', (tester) async {
    await tester.runAsync(() async {
      final tasks = sl<TaskRepository>();
      final parent = await tasks.create(title: 'Trip');
      final a = await tasks.create(title: 'a', parentId: parent.id);
      final b = await tasks.create(title: 'b', parentId: parent.id);
      final c = await tasks.create(title: 'c', parentId: parent.id);
      await tasks.setDone(b.id, true);
      await TaskActions.reorder(c, null, a);
      Future<String> order() async => (await tasks.watchSubtasks(parent.id).first).map((TaskItem t) => t.title).join();
      expect(await order(), 'cab');
      await TaskActions.reorder(b, c, a);
      expect(await order(), 'cba');
    });
  });

  appTest('adding nothing on Today or as a step says what is missing', (tester) async {
    await Harness.pump(tester, const Scaffold(body: TodayView()));
    await tester.tap(find.byTooltip('add'.tr).first);
    await Harness.settle(tester);
    expect(find.text('field_required'.tr), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Milk');
    await Harness.settle(tester);
    expect(find.text('field_required'.tr), findsNothing);
  });

  appTest('the reminder to type something stays while typing there, and goes on leaving', (tester) async {
    await Harness.pump(tester, const Scaffold(body: TodayView()));
    await tester.tap(find.byType(TextField).first);
    await Harness.settle(tester);
    // The keyboard's own Send button gives up the focus by itself.
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await Harness.settle(tester);
    expect(find.text('field_required'.tr), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await Harness.settle(tester);
    expect(find.text('field_required'.tr), findsNothing);
  });

  appTest('a note started while looking at a folder is filed there', (tester) async {
    final folder = await tester.runAsync(() => sl<OrganizationRepository>().createFolder('Work', 0xFF5B4BE0));
    await Harness.pump(tester, const Scaffold(body: NotesView()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await Harness.settle(tester);
    await tester.tap(find.text('Work'));
    await Harness.settle(tester);
    unawaited(Get.find<NotesController>().create());
    await Harness.settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Plan');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await Harness.settle(tester);
    final all = await tester.runAsync(() => sl<NoteRepository>().watchNotes(const NoteQuery()).first);
    expect(all!.single.title, 'Plan');
    expect(all.single.folderId, folder!.id);
  });

  appTest('a long sheet leaves room above it to tap it away', (tester) async {
    await Harness.pump(tester, const Scaffold());
    unawaited(Dialogs.sheet<void>(const SizedBox(height: 5000, child: Text('Long'))));
    await Harness.settle(tester);
    expect(find.text('Long'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThanOrEqualTo(56));
    await tester.tapAt(const Offset(40, 40));
    await Harness.settle(tester);
    expect(find.text('Long'), findsNothing);
  });

  appTest('a task shows whether it is an event or a deadline, and what was said', (tester) async {
    final tasks = sl<TaskRepository>();
    final report = await tester.runAsync(
      () => tasks.create(
        title: 'Report',
        dueDate: LocalDate.today().addDays(1),
        isDeadline: true,
        whenPhrase: 'by tomorrow',
        remindAt: DateTime.now().add(const Duration(hours: 3)),
      ),
    );
    await Harness.pump(tester, const Scaffold());
    expect(Fmt.due(report!), 'By tomorrow');
    Get.toNamed<void>(Routes.task, arguments: report.id);
    await Harness.settle(tester);
    expect(find.text('deadline_on'.tr), findsOneWidget);
    expect(find.text('date_from'.trWith({'phrase': 'by tomorrow'})), findsOneWidget);

    await tester.tap(find.text('item_kind'.tr));
    await Harness.settle(tester);
    await tester.tap(find.text('item_event'.tr));
    await Harness.settle(tester);
    final saved = await tester.runAsync(() => tasks.getTask(report.id));
    expect(saved!.isEvent, isTrue);
    expect(find.text('deadline'.tr), findsNothing, reason: 'an event has a date, not a deadline');
  });
}
