import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/services/transcript_gate.dart';

void main() {
  TranscriptProblem? p(String s, {int? seconds}) =>
      TranscriptGate.check(s, audio: seconds == null ? null : Duration(seconds: seconds)).problem;

  test('nothing said is never organized', () {
    for (final s in ['', ' ', '.', '..', '…', '؟', '!!', '،', '- - -', '\n']) {
      expect(p(s), TranscriptProblem.empty, reason: '"$s"');
    }
  });

  test('phrases recognition invents from silence', () {
    for (final s in [
      'Thank you for watching!',
      'Thanks for watching.',
      '[Music]',
      '♪♪♪',
      'ترجمة نانسي قنقر',
      'اشتركوا في القناة',
      'شكرا على المشاهدة',
      '[BLANK_AUDIO]',
    ]) {
      expect(p(s), TranscriptProblem.phantom, reason: s);
    }
  });

  test('a phantom at the end is cut off, the rest is kept', () {
    final c = TranscriptGate.check('لازم أكلم ماما بكرة. اشتركوا في القناة');
    expect(c.usable, isTrue);
    expect(c.text, 'لازم أكلم ماما بكرة.');
  });

  test('stutters and loops', () {
    expect(p(List.filled(30, 'the').join(' ')), isNotNull);
    expect(p(List.filled(12, 'لا إله').join(' ')), isNotNull);
    expect(TranscriptGate.check('buy milk buy milk buy milk buy milk buy milk tomorrow').text, 'buy milk tomorrow');
  });

  test('garbage and other scripts', () {
    expect(p('a e t k s r p q'), TranscriptProblem.garbled);
    expect(p('ご視聴ありがとうございました'), TranscriptProblem.garbled);
    expect(p('%% ## @@ ab'), isNotNull);
    expect(p('uh'), TranscriptProblem.tooShort);
  });

  test('two words out of half a minute were not understood', () {
    expect(p('okay so', seconds: 30), TranscriptProblem.tooShort);
    expect(p('buy milk', seconds: 3), isNull);
    expect(TranscriptGate.check('call the bank please now', audio: const Duration(seconds: 20)).doubtful, isFalse);
    expect(TranscriptGate.check('call bank', audio: const Duration(seconds: 12)).doubtful, isTrue);
  });

  test('ordinary speech passes', () {
    for (final s in ['buy milk', 'لازم أخلص المشروع بكرة', 'groceries', 'Meeting at 5', 'الصيدلية']) {
      expect(p(s), isNull, reason: s);
    }
  });

  test('languages', () {
    SpokenLanguage l(String s) => TranscriptGate.detect(s);
    expect(l('buy milk tomorrow'), SpokenLanguage.english);
    expect(l('لازم أشتري لبن بكرة'), SpokenLanguage.arabic);
    expect(l('عندي meeting بكرة مع الـ team'), SpokenLanguage.mixed);
    expect(l('lazem a5alas el report bokra'), SpokenLanguage.arabizi);
    expect(l('3ayez ashtry 3esh'), SpokenLanguage.arabizi);
    expect(l('.'), SpokenLanguage.unknown);
  });
}
