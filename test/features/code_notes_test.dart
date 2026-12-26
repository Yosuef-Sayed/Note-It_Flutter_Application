import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/notes/code/code_languages.dart';

void main() {
  test('detects common languages', () {
    expect(detectLanguage('def add(a, b):\n    return a + b\n\nprint(add(1, 2))'), 'python');
    expect(detectLanguage('public class Main {\n  public static void main(String[] a) {}\n}'), 'java');
    expect(detectLanguage('<!DOCTYPE html>\n<html><body></body></html>'), 'html');
    expect(detectLanguage('{"a": 1, "b": [true]}'), 'json');
    expect(detectLanguage('just a sentence'), isNull);
  });

  test('stays fast on huge and pathological input (used to freeze the editor)', () {
    final inputs = [
      // No semicolons: the old CSS rule rescanned the rest of the file per line.
      List.generate(20000, (i) => 'key-$i: value number $i').join('\n'),
      '\n' * 200000,
      List.filled(20000, '        ').join('\n'),
      'a' * 500000,
    ];
    for (final s in inputs) {
      final sw = Stopwatch()..start();
      detectLanguage(s);
      expect(sw.elapsedMilliseconds, lessThan(200));
    }
  });
}
