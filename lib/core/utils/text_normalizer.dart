/// Search normalization shared by indexing and querying.
///
/// Arabic: strips tashkeel and tatweel, unifies alef forms (أ إ آ ٱ → ا),
/// alef maqsura (ى → ي) and taa marbuta (ة → ه), and maps Arabic-Indic
/// digits to ASCII. Latin: lowercases (FTS5 handles Latin diacritics).
abstract final class TextNormalizer {
  static final _tashkeel = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');
  static final _alef = RegExp('[\u0622\u0623\u0625\u0671]');
  static final _space = RegExp(r'\s+');

  static String normalize(String input) {
    if (input.isEmpty) return input;
    var s = input.toLowerCase();
    s = s.replaceAll(_tashkeel, '');
    s = s.replaceAll(_alef, '\u0627');
    s = s.replaceAll('\u0649', '\u064A');
    s = s.replaceAll('\u0629', '\u0647');
    s = _arabicDigitsToAscii(s);
    return s.replaceAll(_space, ' ').trim();
  }

  static String _arabicDigitsToAscii(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        b.writeCharCode(0x30 + r - 0x0660);
      } else if (r >= 0x06F0 && r <= 0x06F9) {
        b.writeCharCode(0x30 + r - 0x06F0);
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  /// Builds a safe FTS5 MATCH expression: every term becomes a quoted prefix
  /// query, so user input can never inject FTS operators or syntax errors.
  static String? toFtsQuery(String raw) {
    final terms = normalize(raw)
        .split(' ')
        .map((t) => t.replaceAll('"', '').trim())
        .where((t) => t.isNotEmpty)
        .take(8)
        .toList();
    if (terms.isEmpty) return null;
    return terms.map((t) => '"$t"*').join(' AND ');
  }
}
