import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/scanner/page_text.dart';

void main() {
  test('takes away what is around the text', () {
    expect(PageText.tidy('<think>hm</think>\n```markdown\n# Title\nText\n```'), '# Title\nText');
    expect(PageText.tidy('A\n![logo](x.png)\n\n\n\nB<br>'), 'A\n\nB');
    expect(PageText.tidy('H<sub>2</sub>O and 3 < 5 > 2'), contains('3 < 5 > 2'));
    expect(PageText.tidy('<table><tr><td>a</td><td>b</td></tr></table>'), contains('| a | b |'));
  });

  test('stops a model that repeats itself', () {
    const start = 'المادة الأولى: يلتزم الطرفان بما يلي\n';
    expect(PageText.withoutLoop(start + 'شهد ' * 40), startsWith(start.trim()));
    expect(PageText.withoutLoop(start + 'شهد ' * 40)!.length, lessThan(start.length + 8));
    expect(PageText.withoutLoop('$start${'.' * 200}')!.length, lessThan(start.length + 4));
  });

  test('leaves real repetition alone', () {
    for (final s in [
      'Name: ........................................',
      '| 0 | 0 | 0 | 0 |',
      'ha ha ha ha',
      'سبحان الله\nسبحان الله\nسبحان الله',
      '0045 7781 2093 0000 0000',
    ]) {
      expect(PageText.withoutLoop(s), isNull, reason: s);
    }
  });

  test('the first heading becomes the title, tables become tables', () {
    final n = PageText.toNote(['## قائمة الأسعار\n\n| الصنف | السعر |\n|---|---|\n| قلم | 8 |', '- اتصل بأحمد']);
    expect(n.title, 'قائمة الأسعار');
    expect(n.body, contains('"table"'));
    expect(n.plainText, contains('اتصل بأحمد'));
    expect(n.plainText, isNot(contains('##')));
  });
}
