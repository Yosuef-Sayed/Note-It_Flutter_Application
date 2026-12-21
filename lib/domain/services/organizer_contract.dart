import '../../core/utils/text_normalizer.dart';
import '../entities/entities.dart';
import 'date_resolver.dart';

/// The JSON schema the on-device model is grammar-constrained to. Dates are
/// deliberately *not* requested as values: the model quotes the phrase it
/// relied on (`when`) and the app computes the date deterministically.
const Map<String, dynamic> organizerSchema = {
  'type': 'object',
  'properties': {
    'items': {
      'type': 'array',
      'minItems': 1,
      'maxItems': 12,
      'items': {
        'type': 'object',
        'properties': {
          'kind': {
            'type': 'string',
            'enum': ['task', 'note'],
          },
          'title': {'type': 'string', 'maxLength': 120},
          'details': {'type': 'string', 'maxLength': 1500},
          'when': {'type': 'string', 'maxLength': 60},
          'priority': {
            'type': 'string',
            'enum': ['none', 'low', 'medium', 'high'],
          },
          'tags': {
            'type': 'array',
            'maxItems': 3,
            'items': {'type': 'string', 'maxLength': 30},
          },
        },
        'required': ['kind', 'title', 'details', 'when', 'priority', 'tags'],
      },
    },
  },
  'required': ['items'],
};

const organizerSystemPrompt = '''
You organize a person's spoken thoughts into separate entries for a notes and to-do app.

Rules:
- Split the transcript into independent items. Never merge unrelated things into one item.
- kind "task": something the person must do (verbs like need to, have to, remember to, buy, call, finish; Arabic: لازم، محتاج، عايز أعمل، افتكر، اشتري، اتصل، أخلص).
- kind "note": an idea, fact, thought or information to keep.
- title: short and clear, max 10 words, in the SAME language the person used for that item. Do not translate.
- details: extra context from the transcript for that item, or "".
- when: copy the EXACT words from the transcript that say when it is due (for example "tomorrow", "on Friday at 5", "بكرة", "يوم الجمعة"). Use "" if no time is mentioned. Never invent or convert dates.
- priority: "high" only if the person says it is urgent or important, otherwise "none".
- tags: up to 3 short topic words, or [].
Return only JSON.''';

/// Few-shot example kept short for small models.
const organizerExampleUser =
    'I need to finish my Flutter project tomorrow, buy groceries on Friday, and I also want to remember this idea for a new application that tracks plants.';
const organizerExampleAssistant =
    '{"items":[{"kind":"task","title":"Finish the Flutter project","details":"","when":"tomorrow","priority":"none","tags":["work"]},'
    '{"kind":"task","title":"Buy groceries","details":"","when":"on Friday","priority":"none","tags":["shopping"]},'
    '{"kind":"note","title":"App idea: plant tracker","details":"A new application that tracks plants.","when":"","priority":"none","tags":["ideas"]}]}';

enum OrganizedKind { task, note }

class OrganizedItem {
  const OrganizedItem({
    required this.kind,
    required this.title,
    this.details = '',
    this.whenPhrase = '',
    this.date,
    this.minute,
    this.priority = TaskPriority.none,
    this.tags = const [],
  });

  final OrganizedKind kind;
  final String title;
  final String details;
  final String whenPhrase;
  final LocalDate? date;
  final int? minute;
  final TaskPriority priority;
  final List<String> tags;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'title': title,
    'details': details,
    'when': whenPhrase,
    'date': date?.key,
    'minute': minute,
    'priority': priority.index,
    'tags': tags,
  };
}

/// Validates untrusted model output against the transcript.
abstract final class OrganizerValidator {
  static final _control = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F\u200B-\u200F\u202A-\u202E\u2066-\u2069]');

  static String _clean(Object? v, int max) {
    if (v is! String) return '';
    var s = v.replaceAll(_control, '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (s.length > max) s = s.substring(0, max).trim();
    return s;
  }

  /// Converts the decoded JSON into safe items. Anything malformed is
  /// dropped; if nothing valid remains the transcript becomes one note.
  static List<OrganizedItem> validate(Object? json, String transcript, LocalDate today) {
    final out = <OrganizedItem>[];
    final normTranscript = TextNormalizer.normalize(transcript);
    final seen = <String>{};
    final rawItems = json is Map ? json['items'] : null;
    if (rawItems is List) {
      for (final raw in rawItems.take(12)) {
        if (raw is! Map) continue;
        final title = _clean(raw['title'], 120);
        if (title.length < 2) continue;
        final key = TextNormalizer.normalize(title);
        if (!seen.add(key)) continue; // duplicates
        final kind = raw['kind'] == 'task' ? OrganizedKind.task : OrganizedKind.note;
        final details = _clean(raw['details'], 1500);
        var when = _clean(raw['when'], 60);

        LocalDate? date;
        int? minute;
        // The quoted phrase must actually occur in what the person said;
        // otherwise the model made it up and we ignore it.
        if (when.isNotEmpty && normTranscript.contains(TextNormalizer.normalize(when))) {
          final r = DateResolver.resolve(when, today);
          date = r.date;
          minute = r.minute;
          // Sanity bounds: nothing in the past, nothing absurdly far.
          if (date != null && (date.isBefore(today) || today.daysUntil(date) > 3 * 366)) {
            date = null;
            minute = null;
          }
        } else {
          when = '';
        }

        final priority = switch (raw['priority']) {
          'high' => TaskPriority.high,
          'medium' => TaskPriority.medium,
          'low' => TaskPriority.low,
          _ => TaskPriority.none,
        };
        final tags = <String>[
          if (raw['tags'] is List)
            for (final t in (raw['tags'] as List).take(3))
              if (_clean(t, 30).replaceAll('#', '') case final c when c.length >= 2) c,
        ];

        out.add(
          OrganizedItem(
            kind: kind,
            title: title,
            details: details,
            whenPhrase: when,
            date: date,
            minute: minute,
            priority: kind == OrganizedKind.task ? priority : TaskPriority.none,
            tags: tags,
          ),
        );
      }
    }
    if (out.isEmpty && transcript.trim().isNotEmpty) return [fallbackNote(transcript)];
    return out;
  }

  /// Used when no organizer model is installed or output was unusable.
  static OrganizedItem fallbackNote(String transcript) {
    final clean = _clean(transcript, 20000);
    final words = clean.split(' ');
    final title = words.take(8).join(' ');
    return OrganizedItem(
      kind: OrganizedKind.note,
      title: title.length < clean.length ? '$title…' : title,
      details: clean,
    );
  }

  /// Splits long transcripts into chunks the small context can handle,
  /// breaking on sentence boundaries.
  static List<String> chunk(String transcript, {int maxChars = 3200}) {
    final t = transcript.trim();
    if (t.length <= maxChars) return [t];
    final sentences = t.split(RegExp(r'(?<=[.!?؟。\n])\s+'));
    final chunks = <String>[];
    final buf = StringBuffer();
    for (final s in sentences) {
      if (buf.length + s.length + 1 > maxChars && buf.isNotEmpty) {
        chunks.add(buf.toString().trim());
        buf.clear();
      }
      if (s.length > maxChars) {
        for (var i = 0; i < s.length; i += maxChars) {
          chunks.add(s.substring(i, (i + maxChars).clamp(0, s.length)));
        }
      } else {
        buf.write('$s ');
      }
    }
    if (buf.isNotEmpty) chunks.add(buf.toString().trim());
    return chunks;
  }
}
