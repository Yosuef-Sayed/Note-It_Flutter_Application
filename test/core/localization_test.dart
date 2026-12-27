import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/localization/strings_ar.dart';
import 'package:note_it/core/localization/strings_en.dart';

void main() {
  test('English and Arabic have exactly the same keys', () {
    expect(arStrings.keys.toSet().difference(enStrings.keys.toSet()), isEmpty, reason: 'keys only in Arabic');
    expect(enStrings.keys.toSet().difference(arStrings.keys.toSet()), isEmpty, reason: 'keys missing in Arabic');
  });

  test('placeholders match between languages', () {
    final re = RegExp(r'@[a-z]+');
    for (final k in enStrings.keys) {
      final en = re.allMatches(enStrings[k]!).map((m) => m[0]).toSet();
      final ar = re.allMatches(arStrings[k]!).map((m) => m[0]).toSet();
      expect(ar, en, reason: 'placeholder mismatch for "$k"');
    }
  });

  test('no empty translations', () {
    for (final e in [...enStrings.entries, ...arStrings.entries]) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
    }
  });

  // A key that is used but was never written shows up as "n_notes" on screen.
  test('every text the app asks for exists', () {
    final used = RegExp(r"'([a-z][a-z0-9_]*)'\s*\.(tr|trWith|trParams|trCount)\b");
    final missing = <String>{};
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in used.allMatches(f.readAsStringSync())) {
        final key = m[1]!;
        final found = enStrings.containsKey(key) || (m[2] == 'trCount' && enStrings.containsKey('${key}_other'));
        if (!found) missing.add('$key (${f.path})');
      }
    }
    expect(missing, isEmpty);
  });

  test('the exclamation mark of the name stays on its right side in Arabic', () {
    for (final e in arStrings.entries) {
      expect(RegExp('Note It!(?!\u200E)').hasMatch(e.value), isFalse, reason: e.key);
    }
  });
}
