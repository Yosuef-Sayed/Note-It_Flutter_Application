import 'package:llamadart/llamadart.dart';

import '../../domain/services/evidence.dart';
import '../../domain/services/organizer_contract.dart';
import '../../domain/services/transcript_gate.dart';

/// Organizes a transcript that passed [TranscriptGate]: long ones piece by
/// piece, then once more for whatever the first pass skipped.
///
/// All answers are validated together against the whole transcript, so an
/// entry can always be traced to its place in it.
Future<OrganizerResult> organizeWith(LlamaEngine engine, TranscriptCheck check, OrganizerContext context) async {
  final validator = OrganizerValidator(check.text, context);
  final answers = <Object?>[];
  Future<void> ask(String part) async {
    final j = OrganizerValidator.decode(await askOrganizer(engine, part, TranscriptGate.detect(part)));
    if (j?['items'] case final List<Object?> items) answers.addAll(items);
  }

  for (final part in OrganizerValidator.chunk(check.text)) {
    await ask(part);
  }
  var result = validator.validate({'items': answers}, check);
  final missed = result.leftover.where((l) => Evidence(l).contentWords(0, l.length) >= 2).take(6).toList();
  // Nothing found at all means the whole text was judged to be chat.
  // Asking again word for word would only press for a different answer.
  if (missed.isNotEmpty && result.items.isNotEmpty) {
    for (final part in missed) {
      await ask(part);
    }
    result = validator.validate({'items': answers}, check);
  }
  return result;
}

bool arabicExamples(SpokenLanguage l) => l == SpokenLanguage.arabic || l == SpokenLanguage.mixed;

List<LlamaChatMessage> _messages(String text, SpokenLanguage language) => [
  LlamaChatMessage.fromText(role: LlamaChatRole.system, text: organizerSystemPrompt),
  for (final (said, answer) in arabicExamples(language) ? organizerExamplesArabic : organizerExamplesEnglish) ...[
    LlamaChatMessage.fromText(role: LlamaChatRole.user, text: said),
    LlamaChatMessage.fromText(role: LlamaChatRole.assistant, text: answer),
  ],
  LlamaChatMessage.fromText(role: LlamaChatRole.user, text: text),
];

/// The part of the prompt that is the same for every recording, as the model
/// sees it.
Future<String> organizerPrefix(LlamaEngine engine, SpokenLanguage language) async {
  const mark = '\u2402';
  final all = await engine.chatTemplate(_messages(mark, language), enableThinking: false);
  final at = all.prompt.lastIndexOf(mark);
  return at < 0 ? '' : all.prompt.substring(0, at);
}

/// Asks a loaded model to split [text] into entries and returns its raw
/// answer. Shared by the app and the benchmark in `tool/bench`, so the
/// numbers there describe what the app really does.
///
/// Decoding is greedy: the same recording gives the same result.
Future<String> askOrganizer(LlamaEngine engine, String text, SpokenLanguage language) async {
  final out = StringBuffer();
  final stream = engine.create(
    _messages(text, language),
    // The answer repeats the text once, plus a title and a little JSON for
    // each entry. Arabic takes more tokens per letter.
    params: GenerationParams(maxTokens: (200 + text.length * 2).clamp(300, 2200), temp: 0),
    responseFormat: LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(
      schema: organizerSchema,
      decoder: (j) => j,
      name: 'entries',
    ).responseFormat,
    enableThinking: false,
  );
  await for (final chunk in stream) {
    out.write(chunk.choices.firstOrNull?.delta.content ?? '');
  }
  return out.toString();
}
