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
}
