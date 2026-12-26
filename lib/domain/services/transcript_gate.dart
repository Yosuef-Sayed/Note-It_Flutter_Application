import 'dart:math' as math;

import '../../core/utils/text_normalizer.dart';

enum SpokenLanguage {
  arabic,
  english,

  /// Arabic and English in the same recording.
  mixed,

  /// Arabic written in Latin letters: "3ayez a5alas el report bokra".
  arabizi,

  /// Neither, or too little text to tell.
  unknown,
}

enum TranscriptProblem {
  /// Nothing at all, or only punctuation such as ".".
  empty,

  /// Fewer than two real words, or far fewer than the recording's length.
  tooShort,

  /// Phrases speech recognition produces from silence and music.
  phantom,

  /// The same words over and over, a known recognition failure.
  repetition,

  /// Mostly symbols, stray letters or a script the app doesn't handle.
  garbled,
}

class TranscriptCheck {
  const TranscriptCheck({required this.text, required this.language, required this.quality, this.problem});

  /// The transcript with phantom phrases and stutters removed.
  final String text;
  final SpokenLanguage language;

  /// 0–1. How much the text looks like real speech.
  final double quality;

  /// Set when the text must not be organized.
  final TranscriptProblem? problem;

  bool get usable => problem == null;

  /// Usable, but worth a second look by the person.
  bool get doubtful => usable && quality < 0.6;
}

/// Decides whether a transcript is worth organizing, before any language
/// model sees it. A model asked to organize "." will happily make something
/// up, so it is never asked.
abstract final class TranscriptGate {
  static final _word = RegExp(r'[\p{L}\p{N}][\p{L}\p{M}\p{N}]*', unicode: true);
  static final _arabic = RegExp(r'[\u0621-\u064A\u0671-\u06D3]');
  static final _latin = RegExp(r'[A-Za-zÀ-ÿ]');
  static final _otherScript = RegExp(
    r'[\u0400-\u052F\u0900-\u0DFF\u0E00-\u0E7F\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]',
  );

  /// Output whisper is known to produce for silence, music and noise.
  static final _phantoms = [
    RegExp(r'\b(?:thanks?|thank you)(?: so much| very much)? for (?:watching|listening)[.! ]*', caseSensitive: false),
    RegExp(r'\b(?:please )?(?:like and )?subscribe(?: to (?:my|the|our) channel)?[.! ]*$', caseSensitive: false),
    RegExp(r'\bsubtitles? (?:by|provided by)[^.\n]*', caseSensitive: false),
    RegExp(r'\b(?:www\.)?amara\.org\b[^.\n]*', caseSensitive: false),
    RegExp(r'(?:ترجمة|ترجمه) نانسي قنقر[.! ]*'),
    RegExp(r'(?:لا تنسوا|لا تنسى|ما تنسوش) (?:الاشتراك|الإشتراك)[^.\n]*'),
    RegExp(r'(?:اشتركوا|اشترك|اشتركو) (?:في|فى|بـ|ب) ?(?:القناة|القناه|قناتي)[^.\n]*'),
    RegExp(r'شكر[اًا]* (?:على|علي|لـ|ل) ?(?:المشاهدة|المشاهده|مشاهدتكم|الاستماع)[.! ]*'),
    RegExp(r'\[[^\]]{0,40}\]|\((?:music|applause|laughter|موسيقى|تصفيق)\)|♪+', caseSensitive: false),
  ];

  static TranscriptCheck check(String raw, {Duration? audio}) {
    var text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final before = text;
    for (final p in _phantoms) {
      text = text.replaceAll(p, ' ');
    }
    final hadPhantom = text.length != before.length;
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final spoken = [for (final m in _word.allMatches(text)) TextNormalizer.normalize(m[0]!)];
    final looped = spoken.length >= 10 && spoken.toSet().length <= spoken.length * 0.2;
    text = _collapseStutter(text);

    TranscriptCheck bad(TranscriptProblem p) =>
        TranscriptCheck(text: before, language: SpokenLanguage.unknown, quality: 0, problem: p);

    final words = [for (final m in _word.allMatches(text)) m[0]!];
    if (words.isEmpty) return bad(hadPhantom ? TranscriptProblem.phantom : TranscriptProblem.empty);

    if (looped) return bad(TranscriptProblem.repetition);

    final letters = RegExp(r'\p{L}', unicode: true).allMatches(text).length;
    if (letters < 2) return bad(TranscriptProblem.tooShort);
    if (_otherScript.allMatches(text).length > letters * 0.3) return bad(TranscriptProblem.garbled);

    final solid = text.replaceAll(' ', '').length;
    final known =
        _arabic.allMatches(text).length + _latin.allMatches(text).length + RegExp(r'\d|[٠-٩]').allMatches(text).length;
    if (known < solid * 0.5) return bad(TranscriptProblem.garbled);
    // "a e t k s": recognition falling apart into letters.
    final stray = words.where((w) => w.length == 1 && !RegExp(r'[\d٠-٩aiAIوم]').hasMatch(w)).length;
    if (words.length >= 4 && stray > words.length * 0.6) return bad(TranscriptProblem.garbled);

    final normal = [for (final w in words) TextNormalizer.normalize(w)];
    final variety = normal.toSet().length / normal.length;

    // One word can be a valid thought ("groceries"), one syllable is noise.
    if (words.length == 1 && letters < 4) return bad(TranscriptProblem.tooShort);

    var quality = 1.0;
    if (normal.length >= 10 && variety < 0.45) quality -= 0.35;
    if (words.length < 3) quality -= 0.3;
    if (stray > words.length * 0.25) quality -= 0.3;
    if (hadPhantom) quality -= 0.15;
    if (audio != null && audio.inSeconds >= 8) {
      // Normal speech is around two words a second. Two words out of half a
      // minute means most of it was not understood.
      final rate = words.length / audio.inSeconds;
      if (rate < 0.12) return bad(TranscriptProblem.tooShort);
      if (rate < 0.4) quality -= 0.3;
    }
    return TranscriptCheck(text: text, language: detect(text), quality: math.max(0, math.min(1, quality)));
  }

  /// "لا لا لا لا لا" → "لا": four or more repeats of the same one to four words.
  static String _collapseStutter(String s) => s.replaceAllMapped(
    RegExp(r'(?<![\p{L}\p{N}])((?:[\p{L}\p{M}\p{N}]+[,،.]? ?){1,4}?)(?:\s*\1){3,}(?![\p{L}\p{N}])', unicode: true),
    (m) => m[1]!.trim(),
  );

  static final _arabizi = RegExp(
    r"\b(?:[a-z]*[a-z][23578][a-z]+|[3579][a-z]{2,}|bokra|bukra|lazem|lazm|kaman|msh|mesh|mish|enaharda|elnaharda|ana|"
    r'w?ba3d|fakarny|fakkarni|shwaya|delwa2ty|dlw2ty|elly|elli|ashtry|ashteri|aklem|akallem|nefsy|nefsi)\b',
    caseSensitive: false,
  );

  static SpokenLanguage detect(String text) {
    final ar = _arabic.allMatches(text).length, en = _latin.allMatches(text).length;
    if (ar + en < 2) return SpokenLanguage.unknown;
    if (ar == 0) {
      final words = _word.allMatches(text).length;
      final hits = _arabizi.allMatches(text).length;
      return hits >= 2 || (hits == 1 && words <= 4) ? SpokenLanguage.arabizi : SpokenLanguage.english;
    }
    if (en == 0) return SpokenLanguage.arabic;
    final share = ar / (ar + en);
    // One brand name doesn't make a sentence bilingual.
    return share > 0.92 ? SpokenLanguage.arabic : (share < 0.08 ? SpokenLanguage.english : SpokenLanguage.mixed);
  }
}
