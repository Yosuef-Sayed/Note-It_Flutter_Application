import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/core/widgets/common.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/tasks/task_detail_view.dart';

import '../support/harness.dart';

void main() {
  appTest('a new tag can be created from task details', (tester) async {
    final repo = sl<TaskRepository>();
    late String id;
    await tester.runAsync(() async => id = (await repo.create(title: 'Buy milk')).id);
    await Harness.pump(tester, const Scaffold(body: SizedBox()));
    Get.to<void>(() => const TaskDetailView(), arguments: id);
    await Harness.settle(tester);
    await tester.scrollUntilVisible(find.text('Tags'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Tags'));
    await Harness.settle(tester);
    // The keyboard slides up and rebuilds the task screen behind the sheet.
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    tester.element(find.byType(TaskDetailView, skipOffstage: false)).markNeedsBuild();
    await Harness.settle(tester);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).last, 'home');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await Harness.settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text(tagLabel('home')), findsWidgets);
    await tester.tap(find.text('Done'));
    await Harness.settle(tester);
    expect(tester.takeException(), isNull);
    final saved = await tester.runAsync(() => repo.getTask(id));
    expect(saved!.tagIds, hasLength(1));
  });
}
