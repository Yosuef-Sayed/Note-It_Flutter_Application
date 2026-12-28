import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/features/shell/start_failed.dart';

void main() {
  for (final (lang, title) in [('en', "\u2068نوتة\u2069 couldn't open"), ('ar', 'تعذّر فتح')]) {
    testWidgets('a failed start is explained and can be tried again ($lang)', (tester) async {
      tester.platformDispatcher.localeTestValue = Locale(lang);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      addTearDown(tester.view.reset);

      var tries = 0;
      await tester.pumpWidget(StartFailed(error: StateError('a private title'), retry: () async => tries++));
      await tester.pump();
      expect(find.textContaining(title), findsOneWidget);
      expect(find.textContaining('a private title'), findsNothing);
      expect(
        Directionality.of(tester.element(find.textContaining(title))),
        {'en': TextDirection.ltr, 'ar': TextDirection.rtl}[lang],
      );

      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(tries, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
