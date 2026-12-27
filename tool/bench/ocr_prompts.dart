// Prompts and scoring shared by the scanner benches.
import 'dart:math' as math;

const ocrPrompts = {
  'nuqta':
      'Transcribe the Arabic text in this image exactly as written. Include only the diacritics (tashkeel) that are '
      'visible in the image.',
  'paddle': 'OCR:',
  'markdown':
      'Read all the text on this page exactly as written, in reading order. Do not translate, correct or add '
      'anything. Write headings with #, list items with -, and tables as Markdown tables.',
  'qari':
      'Below is the image of one page of a document. Just return the plain text representation of this document as if '
      'you were reading it naturally. Do not hallucinate.',
};

/// Only the words and numbers, so layout and punctuation marks don't count.
String plain(String s) => s
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll(RegExp('[\u064B-\u0652\u0640\u200e\u200f\u2066-\u2069]'), '')
    .replaceAllMapped(RegExp('[\u0660-\u0669]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim()
    .toLowerCase();

int distance<T>(List<T> a, List<T> b) {
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final row = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      row[j] = math.min(math.min(row[j - 1], prev[j]) + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
    }
    prev = row;
  }
  return prev.last;
}
