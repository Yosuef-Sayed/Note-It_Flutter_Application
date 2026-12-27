import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/widgets/ink_slider.dart';
import 'package:note_it/core/widgets/paper.dart';

import '../support/harness.dart';

void main() {
  // A screen reader used to call every task's checkbox dimmed, without a name.
  appTest('a checkbox is announced by name and as usable', (tester) async {
    final semantics = tester.ensureSemantics();
    await Harness.pump(
      tester,
      Scaffold(
        body: InkCheck(value: false, label: 'Call the dentist', onChanged: (_) {}),
      ),
    );
    final data = tester.getSemantics(find.byType(InkCheck)).getSemanticsData();
    expect(data.label, 'Call the dentist');
    expect(data.flagsCollection.isChecked.toString(), contains('isFalse'));
    expect(data.flagsCollection.isEnabled.toString(), contains('isTrue'));
    semantics.dispose();
  });

  // Flutter's slider also leaves a second, nameless part in the app's top
  // layer; on iOS that emptied the page for VoiceOver once it was scrolled.
  appTest('a slider is one control with a name, a value and steps', (tester) async {
    final semantics = tester.ensureSemantics();
    var value = 0.5;
    await Harness.pump(
      tester,
      StatefulBuilder(
        builder: (_, set) => Scaffold(
          body: InkSlider(name: 'Display size', value: value, divisions: 10, onChanged: (v) => set(() => value = v)),
        ),
      ),
    );
    final node = tester.getSemantics(find.byType(InkSlider));
    expect(node.getSemanticsData().label, 'Display size');
    expect(node.getSemanticsData().value, '50%');
    expect(node.childrenCount, 0);
    final parents = <Object>{}, parts = <Object>{};
    bool visit(SemanticsNode n) {
      if (n.traversalParentIdentifier case final Object id) parents.add(id);
      if (n.traversalChildIdentifier case final Object id) parts.add(id);
      n.visitChildren(visit);
      return true;
    }

    visit(node.owner!.rootSemanticsNode!);
    expect(parents.intersection(parts), isEmpty);
    node.owner!.performAction(node.id, SemanticsAction.increase);
    await Harness.settle(tester);
    expect(value, closeTo(0.6, 0.001));
    semantics.dispose();
  });
}
