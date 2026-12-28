import 'dart:convert';

import '../../core/utils/text_normalizer.dart';
import '../entities/entities.dart';
import 'evidence.dart';
import 'transcript_gate.dart';
import 'when_parser.dart';

/// What the on-device model is asked for, and nothing more: which words
/// belong together, what kind of thing they are, and a short title. Dates,
/// times, reminders and priority are worked out by the app from the person's
/// own words, so the model has no way to get them wrong.
const Map<String, dynamic> organizerSchema = {
  'type': 'object',
  'properties': {
    'items': {
      'type': 'array',
      // "Nothing to keep" is said with an entry of type "chat". Without that
      // label a small model either makes something up to fill the list or
      // returns it empty for everything.
      'minItems': 1,
      'maxItems': 16,
      'items': {
        'type': 'object',
        'properties': {
          'quote': {'type': 'string', 'maxLength': 600},
          'type': {
            'type': 'string',
            'enum': ['task', 'reminder', 'event', 'shopping', 'idea', 'note', 'chat'],
          },
          'title': {'type': 'string', 'maxLength': 100},
          'list': {
            'type': 'array',
            'maxItems': 20,
            'items': {'type': 'string', 'maxLength': 60},
          },
        },
        'required': ['quote', 'type', 'title', 'list'],
      },
    },
  },
  'required': ['items'],
};

const organizerSystemPrompt = '''
You split what a person said into parts and label each part. You only copy; you never add.

Go through the whole text from start to end. For each part return:
- "quote": the person's exact words for this part, copied letter for letter, including any words about when.
- "type":
  "task" = something the person has to do or wants to do
  "reminder" = the person asks to be reminded of it
  "event" = an appointment, meeting, visit, trip or occasion
  "shopping" = things to buy
  "idea" = an idea the person had
  "note" = a fact, thought or piece of information worth keeping
  "chat" = greetings, small talk, stories about the past, unfinished sentences
- "title": 2 to 8 words taken from the quote, in the same language and alphabet. Never translate. "" for chat.
- "list": the separate things to buy, or the steps the person listed. Otherwise [].

Two different things are two parts. One thing said once is one part.
Return JSON only.''';

/// Worked examples, given as earlier turns of the conversation. A model that
/// copies them instead of reading gets nowhere: their words are not in the
/// person's text, so the validator throws the copies away.
const organizerExamplesEnglish = <(String, String)>[
  (
    'hello hello, is this working? okay good',
    '{"items":[{"quote":"hello hello, is this working? okay good","type":"chat","title":"","list":[]}]}',
  ),
  (
    'So I went to see Omar yesterday, it was fun. Anyway I have to renew my licence next month, get batteries and tape, '
        'and remind me to water the plants tonight. The plumber comes on Tuesday at 4 pm. Maybe one day I could write a book about trains',
    '{"items":[{"quote":"So I went to see Omar yesterday, it was fun.","type":"chat","title":"","list":[]},'
        '{"quote":"I have to renew my licence next month","type":"task","title":"Renew my licence","list":[]},'
        '{"quote":"get batteries and tape","type":"shopping","title":"Batteries and tape","list":["batteries","tape"]},'
        '{"quote":"remind me to water the plants tonight","type":"reminder","title":"Water the plants","list":[]},'
        '{"quote":"The plumber comes on Tuesday at 4 pm","type":"event","title":"The plumber comes","list":[]},'
        '{"quote":"Maybe one day I could write a book about trains","type":"idea","title":"Write a book about trains","list":[]}]}',
  ),
];

const organizerExamplesArabic = <(String, String)>[
  ('ألو ألو، سامعني؟ تمام كده', '{"items":[{"quote":"ألو ألو، سامعني؟ تمام كده","type":"chat","title":"","list":[]}]}'),
  (
    'امبارح قابلت عمر وكانت قعدة حلوة. المهم لازم أجدد الرخصة الشهر الجاي وعايز أجيب بطاريات ولزق وفكرني أسقي الزرع بالليل. '
        'السباك جاي يوم التلات الساعة ٤ العصر. وممكن في يوم أكتب كتاب عن القطارات',
    '{"items":[{"quote":"امبارح قابلت عمر وكانت قعدة حلوة.","type":"chat","title":"","list":[]},'
        '{"quote":"لازم أجدد الرخصة الشهر الجاي","type":"task","title":"أجدد الرخصة","list":[]},'
        '{"quote":"عايز أجيب بطاريات ولزق","type":"shopping","title":"بطاريات ولزق","list":["بطاريات","لزق"]},'
        '{"quote":"فكرني أسقي الزرع بالليل","type":"reminder","title":"أسقي الزرع","list":[]},'
        '{"quote":"السباك جاي يوم التلات الساعة ٤ العصر","type":"event","title":"السباك جاي","list":[]},'
        '{"quote":"ممكن في يوم أكتب كتاب عن القطارات","type":"idea","title":"أكتب كتاب عن القطارات","list":[]}]}',
  ),
];

enum OrganizedKind {
  task,
  reminder,
  event,
  shopping,
  idea,
  note;

  /// Saved as a note rather than as something to do.
  bool get isNote => this == idea || this == note;
}

/// Something only the person can settle. Asked on the result screen; until
/// then the entry is saved without the unclear part.
enum Clarify {
  /// "at 5": morning or evening?
  halfDay,

  /// A time without a day.
  day,

  /// "next Friday": this one or the one after?
  whichDate,

  /// "next month", "in a few days": no exact day was said.
  exactDate,
}

class Clarification {
  const Clarification(this.kind, this.phrase, {this.options = const []});
  final Clarify kind;

  /// The person's words that are unclear.
  final String phrase;

  /// Possible answers as (date, minute).
  final List<(LocalDate?, int?)> options;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'phrase': phrase,
    'options': [
      for (final (d, m) in options) {'date': d?.key, 'minute': m},
    ],
  };

  static Clarification? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = Clarify.values.asNameMap()[j['kind']];
    if (kind == null) return null;
    return Clarification(
      kind,
      '${j['phrase'] ?? ''}',
      options: [
        if (j['options'] case final List<Object?> o)
          for (final x in o.whereType<Map<Object?, Object?>>())
            (LocalDate.tryParse(x['date'] as String?), (x['minute'] as num?)?.toInt()),
      ],
    );
  }
}

class OrganizedItem {
  const OrganizedItem({
    required this.kind,
    required this.title,
    required this.quote,
    this.start = 0,
    this.end = 0,
    this.details = '',
    this.whenPhrase = '',
    this.date,
    this.minute,
    this.isDeadline = false,
    this.remind = false,
    this.remindDate,
    this.remindMinute,
    this.remindLead,
    this.repeat,
    this.priority = TaskPriority.none,
    this.urgent = false,
    this.steps = const [],
    this.folderId,
    this.tagIds = const [],
    this.newFolder,
    this.confidence = 1,
    this.clarify = const [],
  });

  final OrganizedKind kind;
  final String title;

  /// The person's own words this entry comes from, and where they are in the
  /// transcript.
  final String quote;
  final int start;
  final int end;

  /// What was said beyond the title. Always verbatim.
  final String details;

  /// The exact words about timing, kept next to the calculated date.
  final String whenPhrase;
  final LocalDate? date;
  final int? minute;

  /// "by Friday" rather than "on Friday".
  final bool isDeadline;

  /// Only ever true when the person asked to be reminded.
  final bool remind;

  /// When to remind, if that is a different moment from [date].
  final LocalDate? remindDate;
  final int? remindMinute;

  /// "an hour before", in minutes.
  final int? remindLead;
  final RecurrenceRule? repeat;
  final TaskPriority priority;
  final bool urgent;
  final List<String> steps;

  /// Existing folder and tags that fit; nothing is created on a guess.
  final String? folderId;
  final List<String> tagIds;

  /// Only when the person said to make one.
  final String? newFolder;

  /// 0–1: how well the words support this entry.
  final double confidence;
  final List<Clarification> clarify;

  bool get needsAnswer => clarify.isNotEmpty;

  OrganizedItem copyWith({String? title, LocalDate? date, int? minute, List<Clarification>? clarify}) => OrganizedItem(
    kind: kind,
    title: title ?? this.title,
    quote: quote,
    start: start,
    end: end,
    details: details,
    whenPhrase: whenPhrase,
    date: date ?? this.date,
    minute: minute ?? this.minute,
    isDeadline: isDeadline,
    remind: remind,
    remindDate: remindDate,
    remindMinute: remindMinute,
    remindLead: remindLead,
    repeat: repeat,
    priority: priority,
    urgent: urgent,
    steps: steps,
    folderId: folderId,
    tagIds: tagIds,
    newFolder: newFolder,
    confidence: confidence,
    clarify: clarify ?? this.clarify,
  );

  /// With the answer to [asked]; null leaves that part open.
  OrganizedItem answered(Clarification asked, (LocalDate?, int?)? option) => copyWith(
    date: option?.$1,
    minute: option?.$2,
    clarify: [
      for (final c in clarify)
        if (c != asked) c,
    ],
  );

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'title': title,
    'quote': quote,
    'when': whenPhrase,
    'date': date?.key,
    'minute': minute,
    'deadline': isDeadline,
    'remind': remind,
    'confidence': confidence,
    'clarify': [for (final c in clarify) c.toJson()],
  };
}

/// Everything known about one recording after organizing it.
class OrganizerResult {
  const OrganizerResult({required this.check, this.items = const [], this.leftover = const [], this.rejected = 0});

  /// Whether the transcript could be used, its language and quality.
  final TranscriptCheck check;
  final List<OrganizedItem> items;

  /// Parts of the transcript no entry covers, so nothing said goes missing.
  final List<String> leftover;

  /// Entries the model proposed that the person never said.
  final int rejected;

  bool get usable => check.usable;
}

/// What already exists on the device and may be reused.
class OrganizerContext {
  const OrganizerContext({required this.recordedAt, this.weekStart = 6, this.folders = const [], this.tags = const []});

  /// Relative dates count from here, not from when the recording is
  /// processed: "tomorrow" said last night is today.
  final DateTime recordedAt;
  final int weekStart;
  final List<Folder> folders;
  final List<Tag> tags;
}

/// Turns untrusted model output into entries that can be traced back, word
/// for word, to what the person said. Anything that can't is dropped.
class OrganizerValidator {
  OrganizerValidator(this.source, this.context)
    : _evidence = Evidence(source),
      _whens = WhenParser(context.recordedAt, weekStart: context.weekStart).findAll(source);

  final String source;
  final OrganizerContext context;
  final Evidence _evidence;
  final List<WhenMention> _whens;

  /// Share of the quoted words that must really occur, in order.
  static const minQuote = 0.75;

  /// Share of the title's words that must come from the quote.
  static const minTitle = 0.7;

  LocalDate get _today => LocalDate.fromDateTime(context.recordedAt);

  OrganizerResult validate(Object? json, TranscriptCheck check) {
    final raw = json is Map ? json['items'] : null;
    var rejected = 0;
    final drafts = <_Draft>[];
    if (raw is List) {
      for (final r in raw.take(64)) {
        if (r is Map && r['type'] == 'chat') continue;
        final d = r is Map ? _draft(r) : null;
        d == null ? rejected++ : drafts.addAll(_splitByDate(d));
      }
    }
    // "…, it's really important" belongs to the entry before it, whose
    // clause is searched for it anyway.
    drafts.removeWhere((d) => _evidence.contentWords(d.start, d.end) == 0);
    drafts.sort((a, b) => a.start.compareTo(b.start));
    final kept = <_Draft>[];
    for (final d in drafts) {
      // Two entries out of the same words are one thing said once.
      final twin = kept.indexWhere((k) => _overlap(k, d) > 0.6);
      if (twin < 0) {
        kept.add(d);
      } else {
        rejected++;
        if (d.end - d.start > kept[twin].end - kept[twin].start && d.kind == kept[twin].kind) kept[twin] = d;
      }
    }
    final assigned = _assignWhens(kept);
    final items = <OrganizedItem>[];
    for (var i = 0; i < kept.length; i++) {
      final item = _finish(kept[i], assigned[i], check);
      item == null ? rejected++ : items.add(item);
    }
    return OrganizerResult(check: check, items: items, leftover: _leftover(items), rejected: rejected);
  }

  static double _overlap(_Draft a, _Draft b) {
    final s = a.start > b.start ? a.start : b.start, e = a.end < b.end ? a.end : b.end;
    if (e <= s) return 0;
    final shorter = (a.end - a.start) < (b.end - b.start) ? a.end - a.start : b.end - b.start;
    return shorter == 0 ? 1 : (e - s) / shorter;
  }

  _Draft? _draft(Map<Object?, Object?> r) {
    final quote = clean(r['quote'], 600);
    if (quote.isEmpty) return null;
    final at = _evidence.locate(quote, minimum: minQuote);
    if (at == null) return null;
    final (start, end) = at;
    if (Evidence.tokenize(source.substring(start, end)).isEmpty) return null;
    final kind = OrganizedKind.values.asNameMap()[r['type']] ?? OrganizedKind.note;
    return _Draft(start, end, kind, clean(r['title'], 100), [
      if (r['list'] case final List<Object?> l)
        for (final x in l.take(20))
          if (clean(x, 60) case final s when s.isNotEmpty) s,
    ]);
  }

  /// "Review the code today and then present it on Monday", taken as one
  /// entry, holds two things: each has its own day and its own words.
  List<_Draft> _splitByDate(_Draft d) {
    final dated = [
      for (final w in _whens)
        if (w.date != null && !w.past && w.start >= d.start && w.end <= d.end) w,
    ];
    if (dated.length < 2 || WhenParser.wantsReminder(source.substring(d.start, d.end))) return [d];
    final out = <_Draft>[];
    var from = d.start;
    for (var i = 1; i < dated.length; i++) {
      final gapStart = dated[i - 1].end, gapEnd = dated[i].start;
      final cut = _clauseBreak.firstMatch(source.substring(gapStart, gapEnd));
      if (cut == null) continue;
      final at = gapStart + cut.start;
      final firstHolds = _evidence.contentWords(from, at) > Evidence.tokenize(dated[i - 1].text).length;
      if (!firstHolds || _evidence.contentWords(gapStart + cut.end, gapEnd) == 0) continue;
      out.add(_Draft(from, at, d.kind, out.isEmpty ? d.title : '', d.list));
      from = gapStart + cut.end;
    }
    out.add(_Draft(from, d.end, d.kind, out.isEmpty ? d.title : '', d.list));
    return out;
  }

  // ---------------------------------------------------------------- when

  /// Gives every date expression to the entry it was said with.
  List<List<WhenMention>> _assignWhens(List<_Draft> drafts) {
    final out = [for (final _ in drafts) <WhenMention>[]];
    for (final m in _whens) {
      final inside = drafts.indexWhere((d) => m.start >= d.start && m.end <= d.end);
      if (inside >= 0) {
        out[inside].add(m);
        continue;
      }
      // The quote stopped short of the date. It still belongs to a
      // neighbour in the same clause, never to one in another sentence.
      final before = drafts.lastIndexWhere((d) => d.start <= m.start);
      final after = drafts.indexWhere((d) => d.start >= m.start);
      // «وبعد بكرة» opens a new clause: the "and" is part of the word.
      final joinsBefore = before >= 0 && source[m.start] != 'و' && _connected(drafts[before].end, m.start);
      final joinsAfter = after >= 0 && _connected(m.end, drafts[after].start);
      if (joinsBefore) {
        out[before].add(m);
      } else if (joinsAfter) {
        out[after].add(m);
      }
    }
    // "Tomorrow I have to buy bread and call Ahmed": a day said first counts
    // for everything that follows in that sentence.
    for (var i = 1; i < drafts.length; i++) {
      if (out[i].isNotEmpty || out[i - 1].isEmpty) continue;
      final lead = out[i - 1].first;
      final leads =
          lead.date != null && lead.minute == null && !lead.past && lead.start <= _contentStart(drafts[i - 1]);
      // Counted from the day itself: the entry may already contain the full
      // stop that ends its sentence.
      if (leads && _sameSentence(lead.end, drafts[i].start)) out[i].add(lead);
    }
    return out;
  }

  static final _clauseBreak = RegExp(
    r'[.!?؟\n;؛،,]|(?<![\p{L}\p{N}])(?:and|then|also|but|و|وكمان|وبعدين|بعدين|بس|we?|wkaman|ba3den)(?![\p{L}\p{N}])',
    unicode: true,
  );
  static final _sentenceBreak = RegExp(r'[.!?؟\n;؛]');

  bool _connected(int from, int to) =>
      from >= to || (to - from <= 40 && !_clauseBreak.hasMatch(source.substring(from, to)));
  bool _sameSentence(int from, int to) => from >= to || !_sentenceBreak.hasMatch(source.substring(from, to));

  int _contentStart(_Draft d) {
    final s = source.substring(d.start, d.end);
    final m = RegExp(r'[\p{L}\p{N}]', unicode: true).firstMatch(s);
    return d.start + (m?.start ?? 0) + 12;
  }

  // ---------------------------------------------------------------- entry

  OrganizedItem? _finish(_Draft d, List<WhenMention> whens, TranscriptCheck check) {
    // Stretch over the date words that belong to this entry.
    var start = d.start, end = d.end;
    for (final w in whens) {
      if (w.start < start && _connected(w.end, start)) start = w.start;
      if (w.end > end && _connected(end, w.start)) end = w.end;
    }
    final quote = source.substring(start, end).trim();
    final clause = _clauseAround(start, end);

    // Something that already happened is not something to do.
    if (!d.kind.isNote && whens.isNotEmpty && whens.every((w) => w.past)) return null;

    var kind = d.kind;
    final asked = WhenParser.wantsReminder(clause);
    if (kind == OrganizedKind.reminder && !asked) kind = OrganizedKind.task;
    if (kind == OrganizedKind.task && asked) kind = OrganizedKind.reminder;

    var steps = [
      for (final s in d.list)
        if (_evidence.support(s, start, end) >= 0.99 && _evidence.numbersHold(s, start, end)) s,
    ];
    final seen = <String>{};
    steps = [
      for (final s in steps)
        if (seen.add(TextNormalizer.normalize(s))) s,
    ];
    final folded = TextNormalizer.normalize(quote);
    if (kind == OrganizedKind.task || kind == OrganizedKind.shopping) {
      final bought = _purchases(quote, whens);
      if (bought.length >= 2) {
        kind = OrganizedKind.shopping;
        if (steps.length < bought.length) steps = bought;
      }
    }
    if (kind == OrganizedKind.shopping && (steps.isEmpty || (steps.length < 2 && !_buy.hasMatch(folded)))) {
      kind = OrganizedKind.task;
      steps = const [];
    }
    if (kind == OrganizedKind.note && asked) kind = OrganizedKind.reminder;
    if (kind == OrganizedKind.note && _mustDo.hasMatch(folded)) kind = OrganizedKind.task;
    if (kind == OrganizedKind.event && _duty.hasMatch(folded) && !_occasion.hasMatch(folded)) kind = OrganizedKind.task;
    if (kind == OrganizedKind.task && !_duty.hasMatch(folded) && _occasion.hasMatch(folded) && whens.isNotEmpty) {
      kind = OrganizedKind.event;
    }
    if (kind == OrganizedKind.note && _idea.hasMatch(folded)) kind = OrganizedKind.idea;
    // "I want to remember this idea" is no task, "I need to present my idea" is.
    if (kind == OrganizedKind.task && whens.isEmpty && _keepsIdea.hasMatch(folded)) kind = OrganizedKind.idea;
    if (kind.isNote) steps = const [];

    var title = _title(d.title, start, end, whens);
    var confidence = 0.55 + 0.45 * check.quality;
    if (title == null) {
      title = titleFrom(quote, whens: [for (final w in whens) w.text]);
      confidence -= 0.15;
    }
    if (title.isEmpty) return null;
    if (kind != OrganizedKind.shopping) {
      final words = {for (final w in Evidence.tokenize(title)) w.norm};
      // One step made of the title's own words adds nothing.
      steps = steps.length == 1 && Evidence.tokenize(steps.single).every((w) => words.contains(w.norm))
          ? const []
          : [
              for (final s in steps)
                if (TextNormalizer.normalize(s) != TextNormalizer.normalize(title)) s,
            ];
    }

    final when = _when(kind, whens, clause);
    if (when.clarify.isNotEmpty) confidence -= 0.1;
    final said = Evidence.tokenize(quote).length, short = Evidence.tokenize(title).length;
    return OrganizedItem(
      kind: kind,
      title: title,
      quote: quote,
      start: start,
      end: end,
      // Everything else that was said, word for word.
      details: said > short + 3 || kind.isNote ? quote : '',
      whenPhrase: when.phrase,
      date: when.date,
      minute: when.minute,
      isDeadline: when.deadline,
      remind: asked && !kind.isNote,
      remindDate: when.remindDate,
      remindMinute: when.remindMinute,
      remindLead: asked ? WhenParser.reminderLead(clause) : null,
      repeat: when.repeat,
      priority: kind.isNote ? TaskPriority.none : _priority(clause),
      urgent: !kind.isNote && _urgent.hasMatch(TextNormalizer.normalize(clause)),
      steps: steps,
      folderId: _folder(quote),
      tagIds: _tags(quote),
      newFolder: _newFolder(clause),
      confidence: confidence.clamp(0, 1).toDouble(),
      clarify: when.clarify,
    );
  }

  /// The person called it an idea.
  static final _idea = RegExp(r'\bidea\b|\bfekra\b|(?<![\p{L}])و?(?:ال)?فكره(?![\p{L}])', unicode: true);

  static final _keepsIdea = RegExp(
    r'\b(?:remember|have|had|got|save|keep|write down|note down|here is) (?:this|an?|the|my)(?: \w+)? idea\b|'
    r'(?<![\p{L}])و?(?:عندي|عندنا|لدي|جالي|جاتلي|جتلي|افتكر|اتذكر|احفظ|اكتب|سجل) (?:ال)?فكره(?![\p{L}])',
    unicode: true,
  );

  /// Words that make something a duty rather than an occasion.
  static final _duty = RegExp(
    r"\b(?:have to|need to|must|should|got to|gotta|want to|don'?t forget)\b|\b(?:lazem|lazm|3ayez|3ayz)\b|"
    r'(?<![\p{L}])(?:لازم|يجب|علي ان|عايزه?|عاوزه?|محتاجه?|ضروري|المفروض|اريد|احتاج|ه[ابن][\p{L}]{2,})(?![\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Only the unmistakable ones: "I should sleep more" may well be a thought.
  static final _mustDo = RegExp(
    r"\b(?:i|we) (?:(?:have|need) to|must)\b|\blaze?m\b|(?<![\p{L}])(?:و?لازم|يجب ان|يجب علي)(?![\p{L}])",
    caseSensitive: false,
    unicode: true,
  );

  static final _occasion = RegExp(
    r'\b(?:meeting|appointment|interview|wedding|party|flight|trip|concert|exam|conference|birthday|visit(?:ing)?|dinner|lunch|match)\b|'
    r'(?<![\p{L}])(?:ال)?(?:معاد|ميعاد|موعد|اجتماع|مقابله|انترفيو|فرح|حفله|رحله|سفر|امتحان|مؤتمر|عيد ميلاد|زياره|عزومه|ماتش|طياره|ميتنج)(?![\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  static final _buy = RegExp(
    r'(?:\b(?:buy|get|grab|pick up|purchase)\b|\b(?:ashtr[iy]|ashter[iy]|ageb)\b|'
    r'(?<![\p{L}])(?:ا?شتري|هشتري|نشتري|اجيب|هجيب|نجيب|هات|هاتلي|شراء)(?![\p{L}]))[\s:]*',
    caseSensitive: false,
    unicode: true,
  );

  /// "buy milk, eggs and bread" → the three things. Only when at least two
  /// short things are named: "buy a gift for my sister and call her" has one.
  List<String> _purchases(String quote, List<WhenMention> whens) {
    // Same length as the original, so positions carry over.
    final folded = quote.toLowerCase().replaceAll(RegExp('[أإآ]'), 'ا');
    final verb = _buy.firstMatch(folded);
    if (verb == null) return const [];
    var rest = quote.substring(verb.end);
    for (final w in whens) {
      rest = rest.replaceFirst(w.text, ',');
    }
    rest = rest.split(_sentenceBreak).first;
    final colon = rest.indexOf(':');
    if (colon >= 0) rest = rest.substring(colon + 1);
    final parts = [
      for (final x in rest.split(RegExp(r'[،,]|\s+and\s+|\s+w\s+|\s+و\s+|\s+و(?=[\p{L}]{2})', unicode: true)))
        if (_trimEdges(x) case final t when t.isNotEmpty) t,
    ];
    return parts.length >= 2 &&
            parts.every(
              (x) =>
                  x.split(RegExp(r'\s+')).length <= 4 &&
                  !_buy.hasMatch(x) &&
                  !_duty.hasMatch(TextNormalizer.normalize(x)),
            )
        ? parts
        : const [];
  }

  /// The sentence around an entry, where "it's urgent" or "remind me" may be.
  String _clauseAround(int start, int end) {
    var s = start, e = end;
    while (s > 0 && !_sentenceBreak.hasMatch(source[s - 1]) && start - s < 60) {
      s--;
    }
    while (e < source.length && !_sentenceBreak.hasMatch(source[e]) && e - end < 60) {
      e++;
    }
    // Never reach into the words of a neighbouring thing.
    final left = source.substring(s, start), right = source.substring(end, e);
    final cutLeft = _clauseBreak.allMatches(left).lastOrNull?.end ?? 0;
    final cutRight = _clauseBreak.firstMatch(right)?.start ?? right.length;
    return left.substring(cutLeft) + source.substring(start, end) + right.substring(0, cutRight);
  }

  /// The model's title, if its words were really said.
  String? _title(String proposed, int start, int end, List<WhenMention> whens) {
    var t = proposed.replaceAll(RegExp(r'^["“«]+|["”».،,]+$'), '').trim();
    for (final w in whens) {
      final i = t.indexOf(w.text);
      if (i >= 0) t = '${t.substring(0, i)}${t.substring(i + w.text.length)}';
    }
    t = _trimEdges(t);
    if (Evidence.tokenize(t).isEmpty || Evidence.tokenize(t).length > 14) return null;
    if (_evidence.support(t, start, end) < minTitle || !_evidence.numbersHold(t, start, end)) return null;
    return _capital(t);
  }

  static final _lead = RegExp(
    r'^(?:(?:so|and|also|then|anyway|okay|ok|well|please|um|uh|i (?:(?:really|also|just|still) )*(?:have|need|want|got|would like) to|(?:remember |save |keep )?(?:this|an?|the|my)(?: \w+)? idea (?:for|about|of|to)|i(?:’|'
    "'"
    r')?d like to|i must|i should|i gotta|gotta|don.?t forget to|remember to|remind me (?:to|about|that)|remind me|'
    r'و?(?:انا )?(?:كمان|برضه|بعدين|المهم|طيب|يعني|لازم|محتاجه?|عايزه?|عاوزه?|نفسي|اريد ان|اريد|احتاج ان|يجب ان|يجب علي ان|علي ان|'
    r'فكرني(?: ان)?|ذكرني(?: بـ?| ان)?|نبهني(?: ان)?|ما تنساش|متنساش)|'
    r'w?(?:lazem|lazm|3ayez|3ayz|3awez|3ayza|kaman|fakk?arny|fakk?arni))[\s,،]+)+',
    caseSensitive: false,
  );

  static final _edge = RegExp(
    r'^[\s,،.;:–-]+|[\s,،.;:–-]+$|\s+(?:on|at|by|in|before|due|and|to|في|يوم|قبل|الساعة|الساعه|على|لحد|و)$',
    caseSensitive: false,
  );

  static String _trimEdges(String s) {
    var t = s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    for (var i = 0; i < 4; i++) {
      final n = t.replaceAll(_edge, '').trim();
      if (n == t) break;
      t = n;
    }
    return t;
  }

  static String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// A title made only of the person's words.
  static String titleFrom(String quote, {List<String> whens = const []}) {
    var t = quote;
    for (final w in whens) {
      final i = t.indexOf(w);
      if (i >= 0) t = '${t.substring(0, i)} ${t.substring(i + w.length)}';
    }
    t = _trimEdges(t);
    // Match on folded letters, cut the original: the folding keeps length
    // except for vowel marks, which speech recognition doesn't write.
    final folded = t.toLowerCase().replaceAll(RegExp('[أإآ]'), 'ا');
    final lead = _lead.firstMatch(folded);
    if (lead != null && lead.end < t.length) t = _trimEdges(t.substring(lead.end));
    if (t.isEmpty) t = _trimEdges(quote);
    final words = t.split(RegExp(r'\s+'));
    if (words.length > 10) t = '${words.take(9).join(' ')}…';
    return _capital(t.length > 90 ? '${t.substring(0, 89).trim()}…' : t);
  }

  static final _high = RegExp(
    r"\b(?:very |really |super )?important\b|\bcritical\b|\bcrucial\b|\btop priority\b|\bmust not (?:forget|miss)\b|\bcan'?t miss\b|"
    r'(?<![\p{L}])(?:مهمه?|مهم|مهم جدا|ضروري|ضروريه|حيوي|اولويه)(?: (?:جدا|اوي|قوي))?(?![\p{L}])|\bmohem\b|\bdarory\b|\bdaroori\b',
    caseSensitive: false,
    unicode: true,
  );
  static final _notImportant = RegExp(
    r"\bnot (?:that |very |so |really )?(?:important|urgent)\b|\bno rush\b|\bwhenever\b|\bif i have time\b|"
    r'مش مهم|مش ضروري|مش مستعجل|لو فاضي|لو في وقت|علي مهلي|غير مهم',
    caseSensitive: false,
  );
  static final _urgent = RegExp(
    r"\burgent(?:ly)?\b(?<!not urgent)|\basap\b|\bas soon as possible\b|\bright away\b|\bimmediately\b|"
    r'(?<!مش )(?:مستعجل|مستعجله|عاجل|عاجله|فورا|باسرع وقت|في اسرع وقت|حالا)',
    caseSensitive: false,
  );

  static TaskPriority _priority(String clause) {
    final s = TextNormalizer.normalize(clause);
    if (_notImportant.hasMatch(s)) return TaskPriority.low;
    if (_high.hasMatch(s) || _urgent.hasMatch(s)) return TaskPriority.high;
    return TaskPriority.none;
  }

  // ---------------------------------------------------------------- timing

  _When _when(OrganizedKind kind, List<WhenMention> all, String clause) {
    final whens = [
      for (final w in all)
        if (!w.past) w,
    ];
    if (whens.isEmpty) return const _When();
    var main = whens.first;
    WhenMention? remindAt;
    if (whens.length > 1) {
      final dated = [
        for (final w in whens)
          if (w.date != null) w,
      ];
      if (WhenParser.wantsReminder(clause) && dated.length > 1) {
        // "Remind me tomorrow about the report due Friday".
        final due = dated.where((w) => w.role == WhenRole.deadline).firstOrNull;
        if (due != null) {
          main = due;
          remindAt = dated.firstWhere((w) => w != due);
        } else {
          main = dated.first;
        }
      } else if (dated.isNotEmpty) {
        main = dated.first;
      }
      // A day and a time said apart from each other in one breath.
      if (main.date != null && !main.hasTime) {
        final time = whens.where((w) => w.date == null && w.minute != null).firstOrNull;
        if (time != null) {
          main = WhenMention(
            start: main.start,
            end: main.end,
            text: '${main.text} ${time.text}',
            date: main.date,
            minute: time.minute,
            halfDayUnclear: time.halfDayUnclear,
            role: main.role,
            vague: main.vague,
            otherDate: main.otherDate,
            repeat: main.repeat,
            repeatWeekday: main.repeatWeekday,
          );
        }
      }
    }

    final ask = <Clarification>[];
    var date = main.date;
    var minute = main.minute;
    if (main.repeat != null) date ??= _today;
    if (date != null && _today.daysUntil(date) > 5 * 366) date = null;
    if (main.vague && main.repeat == null) {
      // "Next month" is a hint, not a day. Keep the words, ask for the day.
      ask.add(Clarification(Clarify.exactDate, main.text, options: [if (date != null) (date, minute)]));
      date = null;
      minute = null;
    } else if (main.otherDate != null) {
      ask.add(Clarification(Clarify.whichDate, main.text, options: [(date, minute), (main.otherDate, minute)]));
    } else if (date == null && minute != null) {
      final now = context.recordedAt.hour * 60 + context.recordedAt.minute;
      ask.add(
        Clarification(
          Clarify.day,
          main.text,
          options: [
            if (minute > now) (_today, minute),
            (_today.addDays(1), minute),
            if (main.halfDayUnclear) (_today.addDays(1), (minute + 720) % 1440),
          ],
        ),
      );
      minute = null;
    }
    if (date != null && minute != null && main.halfDayUnclear) {
      ask.add(Clarification(Clarify.halfDay, main.text, options: [(date, minute), (date, (minute + 720) % 1440)]));
      minute = null;
    }
    return _When(
      phrase: main.text,
      date: date,
      minute: minute,
      deadline: main.role == WhenRole.deadline,
      remindDate: remindAt?.date,
      remindMinute: remindAt != null && !remindAt.halfDayUnclear ? remindAt.minute : null,
      clarify: ask,
      repeat: switch (main.repeat) {
        null => null,
        RepeatEvery.day => RecurrenceRule(frequency: RecurrenceFrequency.daily, start: date ?? _today),
        RepeatEvery.week => RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          start: date ?? _today,
          weekdays: {?main.repeatWeekday},
        ),
        RepeatEvery.month => RecurrenceRule(frequency: RecurrenceFrequency.monthly, start: date ?? _today),
      },
    );
  }

  // ---------------------------------------------------------------- places

  /// An existing folder whose name was said. Folder names of one or two
  /// letters are too easy to hit by accident.
  String? _folder(String quote) {
    for (final f in context.folders) {
      if (_named(quote, f.name)) return f.id;
    }
    return null;
  }

  List<String> _tags(String quote) => [
    for (final t in context.tags)
      if (_named(quote, t.name)) t.id,
  ].take(4).toList();

  bool _named(String quote, String name) {
    final want = Evidence.tokenize(name).where((t) => t.norm.length >= 3).toList();
    if (want.isEmpty) return false;
    final said = Evidence.tokenize(quote);
    return want.every((w) => said.any((s) => s.norm == w.norm || (s.stem == w.stem && s.stem.length >= 3)));
  }

  static final _folderAsk = RegExp(
    r'(?:(?:make|create|new|add)(?: me)?(?: a| the)?(?: new)? folder (?:called |named |for )|'
    r'(?:اعمل|انشئ|افتح|عايز)(?:لي)? (?:فولدر|مجلد)(?: جديد)?(?: اسمه| باسم| ل)? ?)([\p{L}\p{N}]+(?: [\p{L}\p{N}]+)?)',
    caseSensitive: false,
    unicode: true,
  );

  String? _newFolder(String clause) {
    final folded = clause.replaceAll(RegExp('[أإآ]'), 'ا');
    final m = _folderAsk.firstMatch(folded);
    if (m == null) return null;
    final at = m.end - m[1]!.length;
    final name = clause.substring(at, m.end).trim();
    final exists = context.folders.any((f) => TextNormalizer.normalize(f.name) == TextNormalizer.normalize(name));
    return exists || name.isEmpty ? null : name;
  }

  // ---------------------------------------------------------------- rest

  List<String> _leftover(List<OrganizedItem> items) {
    final out = <String>[];
    for (final m in RegExp(r'[^.!?؟\n]+[.!?؟]*').allMatches(source)) {
      var from = m.start;
      final inside = items.where((i) => i.end > m.start && i.start < m.end).toList()..sort((a, b) => a.start - b.start);
      final gaps = <String>[];
      for (final i in inside) {
        if (i.start > from) gaps.add(source.substring(from, i.start));
        if (i.end > from) from = i.end;
      }
      if (from < m.end) gaps.add(source.substring(from, m.end));
      for (final g in gaps) {
        final said = Evidence(g);
        if (said.tokens.length >= 4 && said.contentWords(0, g.length) > 0) out.add(_trimEdges(g));
      }
    }
    return out;
  }

  // ---------------------------------------------------------------- helpers

  static final _control = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F\u200B-\u200F\u202A-\u202E\u2066-\u2069]');

  static String clean(Object? v, int max) {
    if (v is! String) return '';
    var s = v.replaceAll(_control, '').replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    if (s.length > max) s = s.substring(0, max).trim();
    return s;
  }

  /// Reads a model answer. If it was cut off or decorated, whole entries are
  /// recovered from it; half an entry is never completed.
  static Map<String, dynamic>? decode(String raw) {
    final text = raw
        .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
        .replaceAll(RegExp(r'```(?:json)?'), '')
        .trim();
    try {
      final j = jsonDecode(text);
      if (j is Map<String, dynamic>) return j;
      if (j is List) return {'items': j};
    } on FormatException {
      // Fall through to recovery.
    }
    final open = text.indexOf('[');
    if (open < 0) return null;
    final items = <Object?>[];
    var depth = 0, start = -1;
    var inString = false, escaped = false;
    for (var i = open + 1; i < text.length; i++) {
      final c = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (c == r'\') {
          escaped = true;
        } else if (c == '"') {
          inString = false;
        }
        continue;
      }
      if (c == '"') {
        inString = true;
      } else if (c == '{') {
        if (depth++ == 0) start = i;
      } else if (c == '}' && depth > 0) {
        if (--depth == 0) {
          try {
            items.add(jsonDecode(text.substring(start, i + 1)));
          } on FormatException {
            // Skip a broken entry, keep the good ones.
          }
        }
      }
    }
    return items.isEmpty ? null : {'items': items};
  }

  /// The whole text as one note, for "keep it as a note".
  static OrganizedItem wholeNote(String transcript) {
    final cleaned = clean(transcript, 20000);
    return OrganizedItem(
      kind: OrganizedKind.note,
      title: titleFrom(cleaned),
      quote: cleaned,
      end: cleaned.length,
      details: cleaned,
    );
  }

  /// Splits long input into pieces the model's context can handle, at
  /// sentence ends, so an entry is never cut in half.
  static List<String> chunk(String transcript, {int maxChars = 1800}) {
    final t = transcript.trim();
    if (t.length <= maxChars) return [t];
    final chunks = <String>[];
    var from = 0;
    while (t.length - from > maxChars) {
      final window = t.substring(from, from + maxChars);
      var cut = 0;
      for (final p in [RegExp(r'[.!?؟\n](?=\s)'), RegExp(r'[،,;؛](?=\s)'), RegExp(r'\s')]) {
        cut = p.allMatches(window).lastOrNull?.end ?? 0;
        if (cut > maxChars ~/ 3) break;
      }
      if (cut <= 0) cut = maxChars;
      chunks.add(t.substring(from, from + cut).trim());
      from += cut;
    }
    final rest = t.substring(from).trim();
    if (rest.isNotEmpty) chunks.add(rest);
    return chunks;
  }
}

class _Draft {
  _Draft(this.start, this.end, this.kind, this.title, this.list);
  final int start;
  final int end;
  final OrganizedKind kind;
  final String title;
  final List<String> list;
}

class _When {
  const _When({
    this.phrase = '',
    this.date,
    this.minute,
    this.deadline = false,
    this.remindDate,
    this.remindMinute,
    this.clarify = const [],
    this.repeat,
  });
  final String phrase;
  final LocalDate? date;
  final int? minute;
  final bool deadline;
  final LocalDate? remindDate;
  final int? remindMinute;
  final List<Clarification> clarify;
  final RecurrenceRule? repeat;
}
