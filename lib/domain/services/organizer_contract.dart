import '../../core/utils/text_normalizer.dart';
import '../entities/entities.dart';
import 'date_resolver.dart';

/// JSON schema the on-device model is grammar-constrained to.
///
/// Dates are deliberately *not* requested as values: the model quotes the
/// words it relied on (`when`) and the app computes the date
/// deterministically. Reminders are only created when the person explicitly
/// asked for one (`remind`, cross-checked against the transcript).
const Map<String, dynamic> organizerSchema = {
  'type': 'object',
  'properties': {
    'items': {
      'type': 'array',
      'minItems': 1,
      'maxItems': 16,
      'items': {
        'type': 'object',
        'properties': {
          'kind': {
            'type': 'string',
            'enum': ['task', 'note'],
          },
          'title': {'type': 'string', 'maxLength': 120},
          'details': {'type': 'string', 'maxLength': 2000},
          'when': {'type': 'string', 'maxLength': 80},
          'remind': {'type': 'boolean'},
          'priority': {
            'type': 'string',
            'enum': ['none', 'low', 'medium', 'high'],
          },
          'urgent': {'type': 'boolean'},
          'category': {'type': 'string', 'maxLength': 40},
          'tags': {
            'type': 'array',
            'maxItems': 4,
            'items': {'type': 'string', 'maxLength': 30},
          },
          'subtasks': {
            'type': 'array',
            'maxItems': 10,
            'items': {'type': 'string', 'maxLength': 140},
          },
        },
        'required': [
          'kind',
          'title',
          'details',
          'when',
          'remind',
          'priority',
          'urgent',
          'category',
          'tags',
          'subtasks',
        ],
      },
    },
  },
  'required': ['items'],
};

const organizerSystemPrompt = '''
You turn a person's spoken or written thoughts into separate, complete entries for a notes and to-do app. Inputs can be short commands or long, rambling paragraphs that mix several intentions.

Rules:
- Split the input into independent items. Never merge unrelated things. Never drop useful details: put context, reasons, names, numbers, links and steps into "details".
- kind "task": something the person must do. kind "note": an idea, fact, plan or information to keep.
- title: short and clear (max 10 words), in the SAME language the person used. Do not translate.
- details: everything else the person said about that item, in their language; "" if nothing.
- when: copy the EXACT words that say when it is due (e.g. "tomorrow evening", "next Friday", "in the middle of next month"). "" if no time is mentioned. Never invent or convert dates.
- remind: true only if the person explicitly asks to be reminded, alerted or notified.
- priority: "high" if they say it is important, critical or must not be missed; "medium" if it matters; "low" if optional; otherwise "none".
- urgent: true only if they say it is urgent, ASAP, today or very soon.
- category: one short word for the area of life (work, study, home, health, shopping, finance, family, ideas…) or "".
- tags: up to 4 short topic words.
- subtasks: concrete steps the person listed for a task; [] otherwise.
Return only JSON.''';

/// Few-shot example kept short for small models.
const organizerExampleUser =
    'I need to finish my Flutter project tomorrow, it is really important because the client demo is on Sunday. '
    'Buy groceries on Friday: milk, eggs and bread. And remind me to call the dentist next Monday morning. '
    'Also I want to remember this idea for a new application that tracks plants.';
const organizerExampleAssistant =
    '{"items":['
    '{"kind":"task","title":"Finish the Flutter project","details":"The client demo is on Sunday.","when":"tomorrow","remind":false,"priority":"high","urgent":true,"category":"work","tags":["flutter"],"subtasks":[]},'
    '{"kind":"task","title":"Buy groceries","details":"","when":"on Friday","remind":false,"priority":"none","urgent":false,"category":"shopping","tags":[],"subtasks":["Milk","Eggs","Bread"]},'
    '{"kind":"task","title":"Call the dentist","details":"","when":"next Monday morning","remind":true,"priority":"medium","urgent":false,"category":"health","tags":[],"subtasks":[]},'
    '{"kind":"note","title":"App idea: plant tracker","details":"A new application that tracks plants.","when":"","remind":false,"priority":"none","urgent":false,"category":"ideas","tags":["app idea"],"subtasks":[]}'
    ']}';

enum OrganizedKind { task, note }

class OrganizedItem {
  const OrganizedItem({
    required this.kind,
    required this.title,
    this.details = '',
    this.whenPhrase = '',
    this.date,
    this.minute,
    this.remind = false,
    this.priority = TaskPriority.none,
    this.urgent = false,
    this.category = '',
    this.tags = const [],
    this.subtasks = const [],
  });

  final OrganizedKind kind;
  final String title;
  final String details;

  /// The quoted timing phrase. Kept even when it could not be resolved, so
  /// nothing the person said is lost.
  final String whenPhrase;
  final LocalDate? date;
  final int? minute;
  final bool remind;
  final TaskPriority priority;
  final bool urgent;
  final String category;
  final List<String> tags;
  final List<String> subtasks;

  bool get hasUnresolvedTiming => whenPhrase.isNotEmpty && date == null;

  OrganizedItem copyWith({
    String? title,
    String? details,
    List<String>? subtasks,
    List<String>? tags,
    String? category,
  }) => OrganizedItem(
    kind: kind,
    title: title ?? this.title,
    details: details ?? this.details,
    whenPhrase: whenPhrase,
    date: date,
    minute: minute,
    remind: remind,
    priority: priority,
    urgent: urgent,
    category: category ?? this.category,
    tags: tags ?? this.tags,
    subtasks: subtasks ?? this.subtasks,
  );

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'title': title,
    'details': details,
    'when': whenPhrase,
    'date': date?.key,
    'minute': minute,
    'remind': remind,
    'priority': priority.index,
    'urgent': urgent,
    'category': category,
    'tags': tags,
    'subtasks': subtasks,
  };
}

/// Validates untrusted model output against the source text.
abstract final class OrganizerValidator {
  static final _control = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F\u200B-\u200F\u202A-\u202E\u2066-\u2069]');

  static String clean(Object? v, int max) {
    if (v is! String) return '';
    var s = v.replaceAll(_control, '').replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    if (s.length > max) s = s.substring(0, max).trim();
    return s;
  }

  static List<String> _strings(Object? v, int maxItems, int maxLen) => [
    if (v is List)
      for (final x in v.take(maxItems))
        if (clean(x, maxLen).replaceAll('#', '').trim() case final c when c.length >= 2) c,
  ];

  /// Converts decoded JSON into safe items. Anything malformed is dropped;
  /// if nothing valid remains the text becomes one note.
  ///
  /// [source] is the text the model actually saw (used to verify quoted
  /// date phrases). [reminderSource] is the person's own words (used to
  /// confirm an explicit reminder request); defaults to [source].
  static List<OrganizedItem> validate(
    Object? json,
    String source,
    LocalDate today, {
    String? reminderSource,
    int weekStart = 6,
  }) {
    final out = <OrganizedItem>[];
    final normSource = TextNormalizer.normalize(source);
    final explicitReminder = DateResolver.wantsReminder(reminderSource ?? source);
    final seen = <String>{};
    final rawItems = json is Map ? json['items'] : null;
    if (rawItems is List) {
      for (final raw in rawItems.take(16)) {
        if (raw is! Map) continue;
        final title = clean(raw['title'], 120);
        if (title.length < 2) continue;
        final key = TextNormalizer.normalize(title);
        if (!seen.add(key)) continue;
        final kind = raw['kind'] == 'task' ? OrganizedKind.task : OrganizedKind.note;
        final details = clean(raw['details'], 2000);
        var when = clean(raw['when'], 80);

        LocalDate? date;
        int? minute;
        // The quoted phrase must actually occur in the text; otherwise the
        // model made it up and we ignore it.
        if (when.isNotEmpty && normSource.contains(TextNormalizer.normalize(when))) {
          final r = DateResolver.resolve(when, today, weekStart: weekStart);
          date = r.date;
          minute = r.minute;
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
        final isTask = kind == OrganizedKind.task;
        out.add(
          OrganizedItem(
            kind: kind,
            title: title,
            details: details,
            whenPhrase: when,
            date: date,
            minute: minute,
            // Only when asked AND a date to anchor it exists.
            remind: isTask && raw['remind'] == true && explicitReminder && date != null,
            priority: isTask ? priority : TaskPriority.none,
            urgent: isTask && raw['urgent'] == true,
            category: clean(raw['category'], 40),
            tags: _strings(raw['tags'], 4, 30),
            subtasks: isTask ? _strings(raw['subtasks'], 10, 140) : const [],
          ),
        );
      }
    }
    if (out.isEmpty && source.trim().isNotEmpty) return [fallbackNote(reminderSource ?? source)];
    return out;
  }

  /// Used when no organizer model is installed or output was unusable.
  static OrganizedItem fallbackNote(String transcript) {
    final cleaned = clean(transcript, 20000);
    final words = cleaned.split(RegExp(r'\s+'));
    final title = words.take(8).join(' ');
    return OrganizedItem(
      kind: OrganizedKind.note,
      title: title.length < cleaned.length ? '$title…' : title,
      details: cleaned,
    );
  }

  /// Splits long input into chunks the model's context can handle, breaking
  /// on paragraph/sentence boundaries so items are never cut in half.
  static List<String> chunk(String transcript, {int maxChars = 4000}) {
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
