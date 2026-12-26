import '../../core/utils/text_normalizer.dart';

class Token {
  const Token(this.start, this.end, this.norm, this.stem);
  final int start;
  final int end;
  final String norm;
  final String stem;
}

/// Finds out whether words a language model produced were really said.
class Evidence {
  Evidence(this.source) : tokens = tokenize(source);

  final String source;
  final List<Token> tokens;

  static final _word = RegExp(r"[\p{L}\p{N}][\p{L}\p{M}\p{N}'’]*", unicode: true);

  static List<Token> tokenize(String s) => [
    for (final m in _word.allMatches(s))
      if (TextNormalizer.normalize(m[0]!) case final n when n.isNotEmpty) Token(m.start, m.end, n, stem(n)),
  ];

  static final _arabic = RegExp(r'[\u0621-\u064A]');

  /// Light stemming: enough to see that «هشتري» and «شراء», "buying" and
  /// "buy" are the same word without a dictionary.
  static String stem(String w) {
    if (_arabic.hasMatch(w)) {
      var s = w;
      for (final p in const ['وال', 'بال', 'فال', 'كال', 'لل', 'ال']) {
        if (s.startsWith(p) && s.length - p.length >= 2) {
          s = s.substring(p.length);
          break;
        }
      }
      if (s.length >= 5 && RegExp('^[وفبلهح][ايتن]').hasMatch(s)) s = s.substring(1);
      if (s.length >= 4 && RegExp('^[وفبلايتنهح]').hasMatch(s)) s = s.substring(1);
      for (final x in const ['ها', 'هم', 'ني', 'نا', 'كم', 'ات', 'ين', 'ون', 'وا', 'ه', 'ي', 'ك', 'ا']) {
        if (s.endsWith(x) && s.length - x.length >= 3) {
          s = s.substring(0, s.length - x.length);
          break;
        }
      }
      return s;
    }
    var s = w.replaceAll(RegExp(r"['’](s|re|ll|ve|m|d)?$"), '');
    for (final x in const ['ing', 'ies', 'ed', 'es', 's']) {
      if (s.endsWith(x) && s.length - x.length >= 3) {
        s = s.substring(0, s.length - x.length);
        break;
      }
    }
    return s;
  }

  static bool sameWord(Token a, Token b) {
    if (a.norm == b.norm || a.stem == b.stem) return true;
    final x = a.stem, y = b.stem;
    if (RegExp(r'\d').hasMatch(x + y)) return false; // 3 is not 30
    final shorter = x.length < y.length ? x : y, longer = x.length < y.length ? y : x;
    if (shorter.length >= 3 && longer.contains(shorter) && longer.length - shorter.length <= 3) return true;
    return shorter.length >= 4 && _nearly(x, y);
  }

  /// At most one letter different, missing or extra.
  static bool _nearly(String a, String b) {
    if ((a.length - b.length).abs() > 1) return false;
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    var j = 0;
    while (j < a.length - i && j < b.length - i && a[a.length - 1 - j] == b[b.length - 1 - j]) {
      j++;
    }
    return a.length - i - j <= 1 && b.length - i - j <= 1;
  }

  /// Where [quote] occurs in the source, as character positions, or null
  /// when too little of it was said ([minimum] = share of its words, in
  /// order, inside one stretch of text).
  (int, int)? locate(String quote, {double minimum = 0.75, int from = 0}) {
    final q = tokenize(quote);
    if (q.isEmpty || tokens.isEmpty) return null;
    final exact = source.indexOf(quote.trim(), from);
    if (exact >= 0) return (exact, exact + quote.trim().length);

    (int, int)? best;
    var bestScore = 0.0;
    for (var i = 0; i < tokens.length; i++) {
      if (tokens[i].start < from || !sameWord(tokens[i], q.first) && !(q.length > 1 && sameWord(tokens[i], q[1])))
        continue;
      final limit = (i + q.length + 2 + q.length ~/ 4).clamp(0, tokens.length);
      var hits = 0, last = i, at = i;
      for (final w in q) {
        for (var k = at; k < limit; k++) {
          if (sameWord(tokens[k], w)) {
            hits++;
            last = k;
            at = k + 1;
            break;
          }
        }
      }
      final score = hits / q.length;
      if (score > bestScore) {
        bestScore = score;
        best = (tokens[i].start, tokens[last].end);
      }
    }
    if (best == null) return from > 0 ? locate(quote, minimum: minimum) : null;
    return bestScore >= minimum ? best : null;
  }

  static const _filler = {
    // Words a title may add or drop without changing what was said.
    'a', 'an', 'the', 'to', 'for', 'of', 'and', 'or', 'on', 'in', 'at', 'by', 'with', 'from', 'my', 'me', 'i', 'it', //
    'is', 'are', 'be', 'that', 'this', 'new', 'some', 'about', 'up', 'get', 'do', 'make',
    'task', 'note', 'idea', 'reminder', 'event', 'list', 'shopping', 'thought', 'remember',
    'في', 'من', 'علي', 'عن', 'مع', 'الي', 'او', 'و', 'ان', 'انا', 'ده', 'دي', 'هذا', 'هذه', 'يا', 'ما', 'لا', //
    'مهمه', 'ملاحظه', 'فكره', 'تذكير', 'موعد', 'قائمه', 'قايمه', 'مشتريات', 'عمل',
  };

  static const _hedges = {
    'was',
    'were',
    'like',
    'you',
    'know',
    'thing',
    'things',
    'going',
    'gonna',
    'say',
    'said',
    'so',
    'well',
    'okay',
    'ok', //
    'um',
    'uh',
    'just',
    'then',
    'there',
    'mean',
    'maybe',
    'also',
    'have',
    'need',
    'want',
    'must',
    'should',
    'we',
    'they',
    'really', 'very', 'important', 'urgent', 'please', 'today', 'not', 'but', 'think', 'had', 'has', 'can', 'will',
    'يعني', 'المفروض', 'كنت', 'كان', 'هقول', 'اقول', 'بقول', 'حاجه', 'كده', 'بص', 'طيب', 'بس', 'اه', 'لازم', 'عايز', //
    'عايزه', 'عاوز', 'كمان', 'برضه', 'اللي', 'هو', 'هي', 'احنا', 'مهم', 'مهمه', 'جدا', 'اوي', 'ضروري', 'مستعجل',
    'فيه', 'مش', 'لو', 'سمحت', 'الموضوع', 'المهم', 'بعدين', 'اخر', 'اول', 'ثم', 'يجب', 'اريد',
  };

  /// Words between [start] and [end] that carry meaning of their own. "So I
  /// was like, you know" has none: there is nothing there to save.
  int contentWords(int start, int end) => tokens
      .where((t) => t.start >= start && t.end <= end && !_filler.contains(t.norm) && !_hedges.contains(t.norm))
      .length;

  /// Share of [text]'s meaningful words that occur between [start] and [end].
  double support(String text, int start, int end) {
    final want = tokenize(text).where((t) => !_filler.contains(t.norm)).toList();
    if (want.isEmpty) return 1;
    final said = tokens.where((t) => t.start >= start && t.end <= end).toList();
    return want.where((w) => said.any((s) => sameWord(s, w))).length / want.length;
  }

  /// Every number in [text] was said between [start] and [end].
  bool numbersHold(String text, int start, int end) {
    final part = TextNormalizer.normalize(source.substring(start, end));
    final said = RegExp(r'\d+').allMatches(part).map((m) => m[0]).toSet();
    return RegExp(r'\d+').allMatches(TextNormalizer.normalize(text)).every((m) => said.contains(m[0]));
  }
}
