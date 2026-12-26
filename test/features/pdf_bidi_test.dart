import 'package:bidi/bidi.dart' as reference;
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/notes/export/pdf_bidi.dart';

String visual(String s, {bool rtl = true}) {
  final p = shapeArabic(s.runes.toList());
  resolveLevels(p, rtl: rtl);
  return String.fromCharCodes([for (final g in visualOrder(p, rtl: rtl)) g.rune]);
}

/// The same line through an independent implementation.
String expected(String s, {bool rtl = true}) {
  final p = reference.BidiString.fromLogical('${rtl ? '\u200F' : '\u200E'}$s').paragraphs.single;
  return String.fromCharCodes(p.bidiText);
}

void main() {
  group('matches the reference implementation', () {
    for (final s in [
      'أنا إسلام ولا مشكلة',
      'مراجعة الكود يوم الخميس',
      'Flutter مشروع v2.0 يوم 25',
      'الساعة 5:30 PM',
      'ابعت email لأحمد بكرة',
      'سعر المنتج 250 جنيه',
      'لأن الآن الإجابة لا',
      'پیام چای گل',
    ]) {
      test(s, () => expect(visual(s), expected(s)));
    }
    test('Arabic inside an English line', () {
      const s = 'Meeting with محمد at 5';
      expect(visual(s, rtl: false), expected(s, rtl: false));
    });
  });

  test('letters join and lam-alef becomes one glyph', () {
    // س initial, ل + ا ligature joined, م isolated.
    expect(shapeArabic('سلام'.runes.toList()).map((g) => g.rune), [0xFEB3, 0xFEFC, 0xFEE1]);
  });

  test('positions survive the lam-alef ligature', () {
    // Everything after لا must still point at its own logical letter.
    expect(shapeArabic('ولا بس'.runes.toList()).map((g) => g.index), [0, 1, 3, 4, 5]);
  });

  test('vowel marks stay on their letter', () {
    final g = shapeArabic('مُحَمَّد'.runes.toList());
    expect(g.length, 4);
    expect(g[2].marks, unorderedEquals([0x0651, 0x064E]));
  });

  test('brackets hold together', () {
    expect(visual('مشروع (Flutter)').startsWith('(Flutter)'), isTrue);
    expect(visual('(مهم) جدا').endsWith('(${String.fromCharCodes([0xFEE2, 0xFEEC, 0xFEE3])})'), isTrue);
  });
}
