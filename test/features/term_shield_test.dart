import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/ai_assistant/translation.dart';

void main() {
  test('Arabic terms are protected with attached prefixes kept outside', () {
    final s = TermShield(mergeGlossary(const []));
    final p = s.protect('لازم أخلص البروجكت وأرفعه على جيت هب', from: 'ar');
    expect(p.contains('بروجكت'), isFalse);
    expect(p.contains('ال⟦'), isTrue, reason: 'the ال prefix stays in the sentence');
    expect(s.restore(p), 'لازم أخلص الproject وأرفعه على GitHub');
  });

  test('English terms match whole words only', () {
    final s = TermShield(const [('تطبيق', 'app')]);
    final p = s.protect('A happy app', from: 'en');
    expect(p, startsWith('A happy '));
    expect(s.restore(p), 'A happy تطبيق');
  });

  test('numbers are kept verbatim as ASCII', () {
    final s = TermShield(const []);
    final p = s.protect('الساعة ٥:٣٠ يوم 24/12', from: 'ar');
    expect(s.restore(p), 'الساعة 5:30 يوم 24/12');
  });

  test('personal entries override built-ins and longer terms win', () {
    final g = mergeGlossary(const [('جافا', 'Java SE')]);
    expect(g.firstWhere((e) => e.$1 == 'جافا').$2, 'Java SE');
    final i = g.indexWhere((e) => e.$1 == 'جافا سكريبت');
    final j = g.indexWhere((e) => e.$1 == 'جافا');
    expect(i < j, isTrue);
  });
}
