// Renders note cards in every edge style to a picture, to judge them by eye:
//
//   OUT=/some/dir flutter test tool/render/cards_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/theme/app_colors.dart';
import 'package:note_it/core/theme/app_theme.dart';
import 'package:note_it/core/theme/card_styles.dart';
import 'package:note_it/core/widgets/card_edge.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/notes/widgets/note_card.dart';

import '../../test/support/harness.dart';

void main() {
  testWidgets('cards', (tester) async {
    final out = Platform.environment['OUT'] ?? Directory.systemTemp.path;
    tester.view
      ..physicalSize = const Size(1500, 2400)
      ..devicePixelRatio = 2;
    await tester.runAsync(() async {
      await Harness.setUp();
      for (final (family, file) in [
        ('Readex', 'assets/fonts/ReadexPro-Variable.ttf'),
        ('Fraunces', 'assets/fonts/Fraunces-Variable.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
      for (final s in CardStyle.values) {
        await EdgeArt.instance.load(s);
      }
    });
    final now = DateTime.now();
    for (final (name, dark, rtl) in [('light', false, false), ('dark', true, true)]) {
      Note note(int i) => Note(
        id: '$i',
        title: rtl ? 'رحلة الإسكندرية' : 'Trip to Alexandria',
        body: '',
        plainText: rtl
            ? 'حجز القطار يوم الخميس الساعة ٨ الصبح، والفندق قريب من البحر. أحتاج شاحن وكاميرا وكتاب.'
            : 'Book the train for Thursday at 8, and a hotel near the sea. Bring a charger, the camera and a book.',
        tint: i % AppColors.noteTints.length,
        createdAt: now,
        updatedAt: now,
      );
      final key = GlobalKey();
      final theme = AppTheme.build(
        brightness: dark ? Brightness.dark : Brightness.light,
        accent: AccentOption.iris,
        compact: true,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: RepaintBoundary(
              key: key,
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final (i, s) in CardStyle.values.indexed)
                            SizedBox(
                              width: 170,
                              height: 188,
                              child: NoteCard(note: note(i < 6 ? 0 : i), tryStyle: (s.name,)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final s in [CardStyle.lace, CardStyle.grain])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SizedBox(
                            width: 370,
                            child: NoteCard(note: note(0), list: true, tryStyle: (s.name,)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/cards_$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(Harness.tearDown);
  });
}
