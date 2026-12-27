import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/data/repositories/counter_repository.dart';
import 'package:note_it/data/repositories/flashcard_repository.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/routes/app_routes.dart';

import '../support/harness.dart';

/// Opens every screen with real data on a small phone with large text, in
/// both languages. Text that doesn't fit its box fails the test.
void main() {
  final screens = <String, Object? Function(Map<String, String> ids)>{
    Routes.onboarding: (_) => null,
    Routes.home: (_) => null,
    Routes.note: (ids) => ids['note'],
    Routes.task: (ids) => ids['task'],
    Routes.routines: (_) => null,
    Routes.capture: (_) => null,
    Routes.captures: (_) => null,
    Routes.scan: (_) => null,
    Routes.models: (_) => null,
    Routes.search: (_) => null,
    Routes.organize: (_) => null,
    Routes.files: (_) => null,
    Routes.settings: (_) => null,
    Routes.backup: (_) => null,
    Routes.account: (_) => null,
    Routes.purchase: (_) => null,
    Routes.trash: (_) => null,
    Routes.archive: (_) => null,
    Routes.privateSpace: (_) => null,
    Routes.reminders: (_) => null,
    Routes.flashcards: (_) => null,
    Routes.deck: (ids) => ids['deck'],
    Routes.study: (ids) => ids['deck'],
    Routes.clock: (_) => null,
    Routes.pomodoro: (_) => null,
    Routes.counters: (_) => null,
    Routes.matrix: (_) => null,
  };

  for (final lang in ['en', 'ar']) {
    for (final MapEntry(key: route, value: args) in screens.entries) {
      appTest('$route fits a small phone with large text ($lang)', (tester) async {
        late Map<String, String> ids;
        await tester.runAsync(() async => ids = await _seed());
        await Harness.pump(
          tester,
          const Scaffold(),
          locale: Locale(lang),
          size: const Size(360, 640),
          textScale: 1.3,
          brightness: lang == 'ar' ? Brightness.dark : Brightness.light,
        );
        Get.toNamed<void>(route, arguments: args(ids));
        await Harness.settle(tester);
        expect(tester.takeException(), isNull);
        // Lower parts of long screens are only laid out once scrolled to.
        final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        if (lists.evaluate().isNotEmpty) {
          for (var i = 0; i < 6; i++) {
            await tester.drag(lists.first, const Offset(0, -400), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 80));
            expect(tester.takeException(), isNull);
          }
        }
      });
    }
  }
}

Future<Map<String, String>> _seed() async {
  final org = sl<OrganizationRepository>();
  final notes = sl<NoteRepository>();
  final tasks = sl<TaskRepository>();
  final today = LocalDate.today();
  final folder = await org.createFolder('مشروع التخرج النهائي', 0xFF5B4BE0);
  final tag = await org.createTag('important-things', 0xFFE07A4B);
  final n = await notes.create(
    title: 'A fairly long note title that needs more than one line to show',
    plainText: 'نص عربي طويل مع English words في نفس الجملة لاختبار الشكل ' * 3,
    folderId: folder.id,
    tagIds: [tag.id],
  );
  await notes.create(title: 'main.py', plainText: 'print("hi")', kind: NoteKind.code, codeLanguage: 'python');
  await notes.setPinned(n.id, true);
  final t = await tasks.create(
    title: 'مراجعة الفصل الثالث من كتاب الرياضيات قبل الامتحان',
    notes: 'Details',
    dueDate: today,
    dueMinute: 17 * 60,
    priority: TaskPriority.high,
    folderId: folder.id,
    tagIds: [tag.id],
  );
  await tasks.create(title: 'Overdue task with a long English title to wrap', dueDate: today.addDays(-2));
  await tasks.create(
    title: 'Gym',
    recurrence: RecurrenceRule(frequency: RecurrenceFrequency.daily, start: today),
  );
  final cards = sl<FlashcardRepository>();
  final deck = await cards.createDeck(name: 'English vocabulary for travelling', color: 0xFF5B4BE0);
  await cards.createCard(deckId: deck.id, front: 'Airport', back: 'مطار');
  await sl<CounterRepository>().create(name: 'سبحان الله وبحمده', color: 0xFF5B4BE0, target: 33);
  return {'note': n.id, 'task': t.id, 'deck': deck.id};
}
