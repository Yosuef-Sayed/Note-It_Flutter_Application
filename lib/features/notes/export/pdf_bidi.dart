/// Arabic letter joining and right-to-left ordering for PDF export.
///
/// A PDF stores glyphs in the order they are painted, so the app has to do
/// what a text engine normally does: pick each letter's joined shape, then
/// put every line in visual order. Both steps keep the link back to the
/// logical position, which is what lets bold, code or an emoji in the middle
/// of an Arabic sentence stay on the right words.
library;

/// Joining letters: base → first presentation form and how many follow it
/// (isolated, final, initial, medial). Two forms = joins only to the letter
/// before it.
const _forms = <int, (int, int)>{
  0x0621: (0xFE80, 1),
  0x0622: (0xFE81, 2),
  0x0623: (0xFE83, 2),
  0x0624: (0xFE85, 2),
  0x0625: (0xFE87, 2),
  0x0626: (0xFE89, 4),
  0x0627: (0xFE8D, 2),
  0x0628: (0xFE8F, 4),
  0x0629: (0xFE93, 2),
  0x062A: (0xFE95, 4),
  0x062B: (0xFE99, 4),
  0x062C: (0xFE9D, 4),
  0x062D: (0xFEA1, 4),
  0x062E: (0xFEA5, 4),
  0x062F: (0xFEA9, 2),
  0x0630: (0xFEAB, 2),
  0x0631: (0xFEAD, 2),
  0x0632: (0xFEAF, 2),
  0x0633: (0xFEB1, 4),
  0x0634: (0xFEB5, 4),
  0x0635: (0xFEB9, 4),
  0x0636: (0xFEBD, 4),
  0x0637: (0xFEC1, 4),
  0x0638: (0xFEC5, 4),
  0x0639: (0xFEC9, 4),
  0x063A: (0xFECD, 4),
  0x0641: (0xFED1, 4),
  0x0642: (0xFED5, 4),
  0x0643: (0xFED9, 4),
  0x0644: (0xFEDD, 4),
  0x0645: (0xFEE1, 4),
  0x0646: (0xFEE5, 4),
  0x0647: (0xFEE9, 4),
  0x0648: (0xFEED, 2),
  0x0649: (0xFEEF, 2),
  0x064A: (0xFEF1, 4),
  0x0679: (0xFB66, 4),
  0x067E: (0xFB56, 4),
  0x0686: (0xFB7A, 4),
  0x0698: (0xFB8A, 2),
  0x06A4: (0xFB6A, 4),
  0x06A9: (0xFB8E, 4),
  0x06AF: (0xFB92, 4),
  0x06BE: (0xFBAA, 4),
  0x06C1: (0xFBA6, 4),
  0x06CC: (0xFBFC, 4),
};

/// Alef variant → isolated lam-alef ligature (the joined one follows it).
const _lamAlef = {0x0622: 0xFEF5, 0x0623: 0xFEF7, 0x0625: 0xFEF9, 0x0627: 0xFEFB};
const _lam = 0x0644, _tatweel = 0x0640;

bool isArabicMark(int c) =>
    (c >= 0x064B && c <= 0x065F) || c == 0x0670 || (c >= 0x06D6 && c <= 0x06DC) || (c >= 0x06DF && c <= 0x06E8);

/// One painted unit: a letter in its final shape, with the vowel marks that
/// sit on it, pointing at the logical [index] it came from.
class Glyph {
  Glyph(this.rune, this.index, [this.marks = const []]);
  int rune;
  final int index;
  final List<int> marks;
  int level = 0;
}

/// Joins Arabic letters. Everything else passes through unchanged.
List<Glyph> shapeArabic(List<int> text) {
  final letters = <Glyph>[];
  for (var i = 0; i < text.length; i++) {
    if (isArabicMark(text[i]) && letters.isNotEmpty) {
      final last = letters.removeLast();
      letters.add(Glyph(last.rune, last.index, [...last.marks, text[i]]));
    } else {
      letters.add(Glyph(text[i], i));
    }
  }
  bool joinsNext(int c) => c == _tatweel || (_forms[c]?.$2 == 4);
  bool joinsPrevious(int c) => c == _tatweel || (_forms[c]?.$2 ?? 0) >= 2;

  final out = <Glyph>[];
  for (var i = 0; i < letters.length; i++) {
    final g = letters[i], c = g.rune;
    final before = i > 0 && joinsNext(letters[i - 1].rune) && joinsPrevious(c);
    final next = i + 1 < letters.length ? letters[i + 1].rune : 0;
    if (c == _lam && _lamAlef.containsKey(next)) {
      out.add(Glyph(_lamAlef[next]! + (before ? 1 : 0), g.index, [...g.marks, ...letters[i + 1].marks]));
      i++;
      continue;
    }
    final f = _forms[c];
    if (f == null) {
      out.add(g);
      continue;
    }
    final after = f.$2 == 4 && joinsPrevious(next);
    final form = after ? (before ? 3 : 2) : (before && f.$2 >= 2 ? 1 : 0);
    out.add(Glyph(f.$1 + form, g.index, g.marks));
  }
  return out;
}

enum _T { l, r, al, en, an, es, et, cs, ws, on }

_T _typeOf(int c) {
  if (c >= 0x30 && c <= 0x39 || (c >= 0x06F0 && c <= 0x06F9)) return _T.en;
  if (c >= 0x0660 && c <= 0x0669 || c == 0x066B || c == 0x066C) return _T.an;
  if (c == 0x2B || c == 0x2D) return _T.es;
  if (c == 0x2C || c == 0x2E || c == 0x2F || c == 0x3A || c == 0xA0) return _T.cs;
  if ((c >= 0x23 && c <= 0x25) ||
      (c >= 0xA2 && c <= 0xA5) ||
      c == 0xB0 ||
      c == 0x066A ||
      (c >= 0x20A0 && c <= 0x20CF)) {
    return _T.et;
  }
  if (c == 0x20 || c == 0x09 || (c >= 0x2000 && c <= 0x200A)) return _T.ws;
  if (c == 0x060C) return _T.cs;
  if ((c >= 0x0590 && c <= 0x05FF) || (c >= 0xFB1D && c <= 0xFB4F)) return _T.r;
  if ((c >= 0x0600 && c <= 0x08FF) || (c >= 0xFB50 && c <= 0xFDFF) || (c >= 0xFE70 && c <= 0xFEFC)) return _T.al;
  final letter =
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      c == 0xAA ||
      c == 0xB5 ||
      c == 0xBA ||
      (c >= 0xC0 && c != 0xD7 && c != 0xF7 && c < 0x2000) ||
      (c >= 0x3040 && c < 0xE000);
  return letter ? _T.l : _T.on;
}

const _brackets = {0x28: 0x29, 0x5B: 0x5D, 0x7B: 0x7D, 0xAB: 0xBB};
const _mirror = {
  0x28: 0x29,
  0x29: 0x28,
  0x5B: 0x5D,
  0x5D: 0x5B,
  0x7B: 0x7D,
  0x7D: 0x7B,
  0x3C: 0x3E,
  0x3E: 0x3C,
  0xAB: 0xBB,
  0xBB: 0xAB,
};

/// Assigns embedding levels to a paragraph (Unicode Bidirectional Algorithm,
/// without explicit embedding characters, which the exporter strips).
void resolveLevels(List<Glyph> p, {required bool rtl}) {
  final n = p.length;
  final base = rtl ? 1 : 0;
  final sor = rtl ? _T.r : _T.l;
  final t = [for (final g in p) _typeOf(g.rune)];

  // Numbers after Arabic letters, separators inside numbers, currency signs.
  var strong = sor;
  for (var i = 0; i < n; i++) {
    if (t[i] == _T.l || t[i] == _T.r || t[i] == _T.al) strong = t[i];
    if (t[i] == _T.en && strong == _T.al) t[i] = _T.an;
  }
  for (var i = 0; i < n; i++) {
    if (t[i] == _T.al) t[i] = _T.r;
  }
  for (var i = 1; i < n - 1; i++) {
    if ((t[i] == _T.es || t[i] == _T.cs) && t[i - 1] == _T.en && t[i + 1] == _T.en) t[i] = _T.en;
    if (t[i] == _T.cs && t[i - 1] == _T.an && t[i + 1] == _T.an) t[i] = _T.an;
  }
  for (var i = 0; i < n; i++) {
    if (t[i] != _T.et) continue;
    var j = i;
    while (j < n && t[j] == _T.et) {
      j++;
    }
    final byNumber = (i > 0 && t[i - 1] == _T.en) || (j < n && t[j] == _T.en);
    t.fillRange(i, j, byNumber ? _T.en : _T.on);
    i = j - 1;
  }
  strong = sor;
  for (var i = 0; i < n; i++) {
    if (t[i] == _T.es || t[i] == _T.cs) t[i] = _T.on;
    if (t[i] == _T.l || t[i] == _T.r) strong = t[i];
    if (t[i] == _T.en && strong == _T.l) t[i] = _T.l;
  }

  _T direction(_T x) => x == _T.l ? _T.l : _T.r;
  bool isStrong(_T x) => x == _T.l || x == _T.r || x == _T.en || x == _T.an;

  // Brackets take the direction of what they enclose, so "(Flutter)" stays
  // whole inside an Arabic sentence.
  final open = <(int, int)>[];
  final pairs = <(int, int)>[];
  for (var i = 0; i < n; i++) {
    if (t[i] != _T.on) continue;
    final c = p[i].rune;
    if (_brackets[c] case final close?) {
      open.add((i, close));
    } else {
      final k = open.lastIndexWhere((o) => o.$2 == c);
      if (k >= 0) {
        pairs.add((open[k].$1, i));
        open.removeRange(k, open.length);
      }
    }
  }
  pairs.sort((a, b) => a.$1.compareTo(b.$1));
  for (final (a, b) in pairs) {
    final inside = [
      for (var i = a + 1; i < b; i++)
        if (isStrong(t[i])) direction(t[i]),
    ];
    if (inside.isEmpty) continue;
    var d = sor;
    if (!inside.contains(sor)) {
      var before = sor;
      for (var i = a - 1; i >= 0; i--) {
        if (isStrong(t[i])) {
          before = direction(t[i]);
          break;
        }
      }
      d = before;
    }
    t[a] = t[b] = d;
  }

  // Spaces and punctuation: between two runs of one direction they join it,
  // otherwise they follow the paragraph.
  for (var i = 0; i < n; i++) {
    if (isStrong(t[i])) continue;
    var j = i;
    while (j < n && !isStrong(t[j])) {
      j++;
    }
    final before = i == 0 ? sor : direction(t[i - 1]);
    final after = j == n ? sor : direction(t[j]);
    t.fillRange(i, j, before == after ? before : sor);
    i = j - 1;
  }

  for (var i = 0; i < n; i++) {
    p[i].level = switch (t[i]) {
      _T.r => 1,
      _T.l => rtl ? 2 : 0,
      _ => 2,
    };
  }
  assert(base <= 1);
}

/// Puts one line of a resolved paragraph in left-to-right painting order.
List<Glyph> visualOrder(List<Glyph> line, {required bool rtl}) {
  if (line.isEmpty) return line;
  final base = rtl ? 1 : 0;
  final g = [...line];
  // Trailing spaces belong to the paragraph, not to the last word.
  for (var i = g.length - 1; i >= 0 && _typeOf(g[i].rune) == _T.ws; i--) {
    g[i].level = base;
  }
  var highest = 0, lowestOdd = 9;
  for (final x in g) {
    if (x.level > highest) highest = x.level;
    if (x.level.isOdd && x.level < lowestOdd) lowestOdd = x.level;
  }
  for (var level = highest; level >= lowestOdd; level--) {
    for (var i = 0; i < g.length; i++) {
      if (g[i].level < level) continue;
      var j = i;
      while (j < g.length && g[j].level >= level) {
        j++;
      }
      g.setRange(i, j, g.sublist(i, j).reversed.toList());
      i = j;
    }
  }
  for (final x in g) {
    if (x.level.isOdd) x.rune = _mirror[x.rune] ?? x.rune;
  }
  return g;
}
