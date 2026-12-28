// The real app with made-up content in it, for store pictures and for trying
// every screen. Never shipped: nothing in lib/ refers to it.
//
//   flutter build apk --profile --target-platform android-arm64 -t tool/demo/demo_main.dart \
//     --dart-define=DEMO_LANG=ar --dart-define=DEMO_THEME=dark
//
// It fills an empty database, or replaces what an earlier run put there. A
// database with anything else in it is left alone.
// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Value;
import 'package:nauta/features/clock/alarm_service.dart';
import 'package:nauta/features/clock/time_services.dart';
import 'package:nauta/app.dart';
import 'package:nauta/bootstrap.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/core/services/settings_service.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/data/repositories/counter_repository.dart';
import 'package:nauta/data/repositories/flashcard_repository.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/flashcards/study_view.dart';
import 'package:nauta/features/model_management/model_catalog.dart';
import 'package:nauta/features/model_management/model_manager.dart';
import 'package:nauta/features/notes/appearance_sheet.dart';
import 'package:nauta/features/plans/billing_service.dart';
import 'package:nauta/features/plans/plan.dart';
import 'package:nauta/features/scanner/page_reader.dart';
import 'package:nauta/features/scanner/scan_controller.dart';
import 'package:nauta/features/scanner/scan_view.dart';
import 'package:nauta/features/shell/home_shell.dart';
import 'package:nauta/features/shell/tools_hub.dart';
import 'package:nauta/features/tasks/tasks_view.dart';
import 'package:nauta/features/voice_recording/capture_pipeline.dart';
import 'package:nauta/features/security/app_lock.dart';
import 'package:nauta/routes/app_routes.dart';
import 'package:path_provider/path_provider.dart';

// A file demo.txt (one word per line) in the app's documents on the simulator,
// or in its external folder on a phone, changes these without a new build.
var _lang = const String.fromEnvironment('DEMO_LANG', defaultValue: 'en');
var _theme = const String.fromEnvironment('DEMO_THEME', defaultValue: 'light');
var _tour = const String.fromEnvironment('DEMO_TOUR');
File? _out;

/// Where the scripts can put files: photos, recordings, models, demo.txt.
Future<String> _exchange() async =>
    (Platform.isAndroid ? (await getExternalStorageDirectory())! : await getApplicationDocumentsDirectory()).path;

Future<void> _options() async {
  final dir = await _exchange(), f = File('$dir/demo.txt');
  if (!f.existsSync()) return;
  final [lang, theme, tour, ...] = [...f.readAsLinesSync(), '', '', ''];
  if (lang.isNotEmpty) _lang = lang;
  if (theme.isNotEmpty) _theme = theme;
  _tour = tour;
  _out = File('$dir/tour.txt')..writeAsStringSync('');
}

const _version = '3';
const _tables = [
  'notes', 'note_revisions', 'tasks', 'task_completions', 'folders', 'tags', 'decks', 'cards', 'card_reviews', //
  'counters', 'counter_events', 'pomodoro_sessions', 'captures', 'sync_outbox',
];

/// To the log, and on the simulator to a file the script reads.
void say(String line) {
  print(line);
  _out?.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}

String t(String en, String ar) => _lang == 'ar' ? ar : en;

/// Lines of a note: `# ` a heading, `- ` a bullet, `[x] `/`[ ] ` a checkbox.
(String body, String plain) page(String text) {
  final ops = <Map<String, Object>>[], plain = StringBuffer();
  for (final line in text.trim().split('\n')) {
    final m = RegExp(r'^(# |- |\[x\] |\[ \] )?(.*)$').firstMatch(line.trim())!;
    if (m[2]!.isNotEmpty) ops.add({'insert': m[2]!});
    final attributes = switch (m[1]) {
      '# ' => {'header': 2},
      '- ' => {'list': 'bullet'},
      '[x] ' => {'list': 'checked'},
      '[ ] ' => {'list': 'unchecked'},
      _ => null,
    };
    ops.add({'insert': '\n', 'attributes': ?attributes});
    plain.writeln(m[2]);
  }
  return (jsonEncode(ops), plain.toString().trim());
}

Future<bool> _makeRoom(AppDatabase db) async {
  final mine = await db.getKv('demo.content');
  if (mine == '$_lang$_version') return false;
  if (mine == null) {
    final n = await db
        .customSelect('SELECT (SELECT count(*) FROM notes) + (SELECT count(*) FROM tasks) AS n')
        .getSingle();
    if (n.read<int>('n') > 0) {
      say('DEMO this database has other content, nothing was changed');
      return false;
    }
  }
  for (final table in _tables) {
    await db.customStatement('DELETE FROM $table');
  }
  await db.customStatement('DELETE FROM search_index');
  return true;
}

Future<void> _fill(AppDatabase db) async {
  final notes = sl<NoteRepository>(), tasks = sl<TaskRepository>(), org = sl<OrganizationRepository>();
  final today = LocalDate.today();
  const iris = 0xFF5B4CF0, sun = 0xFFE8A400, mint = 0xFF2FA58A, coral = 0xFFE0607E, sky = 0xFF3C8CE7;

  final work = await org.createFolder(t('Work', 'الشغل'), iris);
  final home = await org.createFolder(t('Home', 'البيت'), mint);
  final study = await org.createFolder(t('Study', 'المذاكرة'), sky);
  final ideas = await org.createFolder(t('Ideas', 'أفكار'), sun);
  final travel = await org.createTag(t('travel', 'سفر'), coral);
  final reading = await org.createTag(t('reading', 'قراءة'), sky);
  final design = await org.createTag(t('design', 'تصميم'), iris);
  final food = await org.createTag(t('food', 'أكل'), sun);

  Future<void> note(
    String title,
    String text, {
    Folder? folder,
    List<Tag> tags = const [],
    int tint = 0,
    String? style,
    bool pinned = false,
    bool favorite = false,
    int hoursAgo = 1,
    NoteSource source = NoteSource.manual,
  }) async {
    final (body, plain) = page(text);
    final n = await notes.create(
      title: title,
      body: body,
      plainText: plain,
      folderId: folder?.id,
      tagIds: [for (final x in tags) x.id],
      source: source,
    );
    await notes.save(n.copyWith(tint: tint, cardStyle: style, isPinned: pinned, isFavorite: favorite));
    final at = DateTime.now().subtract(Duration(hours: hoursAgo)).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement('UPDATE notes SET updated_at = ?, created_at = ? WHERE id = ?', [at, at, n.id]);
  }

  await note(
    t('Books for the new year', 'كتب السنة الجديدة'),
    t(
      'One a month, no hurry.\n[x] The Little Prince\n[x] Palace Walk\n[ ] Season of Migration to the North\n[ ] Invisible Cities\n[ ] The Book of Tea',
      'كتاب كل شهر، من غير استعجال.\n[x] الأمير الصغير\n[x] بين القصرين\n[ ] موسم الهجرة إلى الشمال\n[ ] مدن لا مرئية\n[ ] كتاب الشاي',
    ),
    folder: study,
    tags: [reading],
    tint: 3,
    hoursAgo: 96,
  );
  await note(
    t('Lentil soup', 'شوربة عدس'),
    t(
      '# You need\n- 2 cups of red lentils\n- 1 onion, 1 carrot, 1 tomato\n- Cumin, salt, a lemon\n# How\nBoil everything for 25 minutes, blend, then add the cumin and the lemon at the very end.',
      '# المقادير\n- كوبايتين عدس أصفر\n- بصلة وجزرة وطماطم\n- كمون وملح ولمونة\n# الطريقة\nنسلق كله ٢٥ دقيقة، نضربه في الخلاط، وبعدين الكمون واللمون في الآخر خالص.',
    ),
    folder: home,
    tags: [food],
    tint: 2,
    style: 'satin',
    hoursAgo: 75,
  );
  await note(
    t('Light and shadow, chapter 4', 'النور والضل، الفصل الرابع'),
    t(
      'Soft light wraps around a shape, hard light cuts it.\n- Move the lamp, not the object\n- Shadows are never fully black\n- Squint to see the big shapes first',
      'النور الناعم بيلف حوالين الشكل، والنور القوي بيقطعه.\n- حرّك اللمبة مش الحاجة\n- الضل عمره ما بيبقى أسود خالص\n- ضيّق عينك عشان تشوف الأشكال الكبيرة الأول',
    ),
    folder: study,
    tags: [design, reading],
    tint: 4,
    hoursAgo: 28,
  );
  await note(
    t('Website redesign', 'تصميم الموقع الجديد'),
    t(
      '# Decided today\n- Fewer pages, bigger pictures\n- Prices on the first page\n# Still open\n- Who writes the Arabic text?\n- Photos: ours or bought?',
      '# اتفقنا على\n- صفحات أقل وصور أكبر\n- الأسعار في أول صفحة\n# لسه مفتوح\n- مين هيكتب النص الإنجليزي؟\n- الصور: بتاعتنا ولا نشتريها؟',
    ),
    folder: work,
    tags: [design],
    tint: 6,
    style: 'fractured',
    hoursAgo: 20,
  );
  await note(
    t('App idea: what can I cook?', 'فكرة تطبيق: أطبخ إيه؟'),
    t(
      'You tell it what is in the fridge and it suggests three things you can cook in half an hour. No shopping, no accounts.',
      'تقوله إيه اللي في التلاجة وهو يقترح تلات أكلات تتعمل في نص ساعة. من غير ما تنزل تشتري ومن غير حساب.',
    ),
    folder: ideas,
    tint: 1,
    favorite: true,
    source: NoteSource.voice,
    hoursAgo: 5,
  );
  await note(
    t('Weekend in Aswan', 'أجازة أسوان'),
    t(
      'Train on Thursday night, back on Sunday.\n[x] Book the train\n[x] Hotel near the river\n[ ] Boat to the Nubian village\n[ ] Pack the camera and a warm jacket',
      'القطر الخميس بالليل والرجوع الأحد.\n[x] حجز القطر\n[x] فندق قريب من النيل\n[ ] مركب لغرب سهيل\n[ ] الكاميرا وجاكيت تقيل',
    ),
    tags: [travel],
    tint: 5,
    style: 'haze',
    pinned: true,
    hoursAgo: 2,
  );
  const code = '''from collections import Counter

def top_words(text, n=5):
    """The most frequent words, longest first."""
    words = [w.lower() for w in text.split() if len(w) > 3]
    return Counter(words).most_common(n)

print(top_words(open("notes.txt").read()))
''';
  final c = await notes.create(
    title: 'top_words.py',
    body: code,
    plainText: code,
    kind: NoteKind.code,
    codeLanguage: 'python',
    folderId: work.id,
  );
  final at = DateTime.now().subtract(const Duration(hours: 9)).millisecondsSinceEpoch ~/ 1000;
  await db.customStatement('UPDATE notes SET updated_at = ?, created_at = ? WHERE id = ?', [at, at, c.id]);

  Future<TaskItem> task(
    String title, {
    int? day,
    int? at,
    int? remind,
    TaskPriority priority = TaskPriority.none,
    Folder? folder,
    List<Tag> tags = const [],
    TaskKind kind = TaskKind.task,
    RecurrenceRule? repeat,
    bool deadline = false,
    bool done = false,
    List<(String, bool)> steps = const [],
  }) async {
    final x = await tasks.create(
      title: title,
      dueDate: day == null ? null : today.addDays(day),
      dueMinute: at,
      reminderMinutesBefore: remind,
      priority: priority,
      folderId: folder?.id,
      tagIds: [for (final x in tags) x.id],
      kind: kind,
      recurrence: repeat,
      isDeadline: deadline,
    );
    for (final (s, ok) in steps) {
      final sub = await tasks.create(title: s, parentId: x.id);
      if (ok) await tasks.setDone(sub.id, true);
    }
    if (done) await tasks.setDone(x.id, true);
    return x;
  }

  await task(t('Send the invoice to the printer', 'أبعت الفاتورة للمطبعة'), day: 0, folder: work, done: true);
  await task(t('Morning walk', 'مشي الصبح'), day: 0, folder: home, done: true);
  await task(
    t('Finish the landing page', 'أخلّص صفحة الموقع الأولى'),
    day: 0,
    at: 17 * 60,
    priority: TaskPriority.high,
    folder: work,
    tags: [design],
    deadline: true,
    steps: [
      (t('Header and menu', 'الهيدر والقايمة'), true),
      (t('Prices', 'الأسعار'), true),
      (t('Contact form', 'فورم التواصل'), false),
    ],
  );
  await task(
    t('Call the dentist', 'أكلّم دكتور السنان'),
    day: 0,
    at: 12 * 60 + 30,
    remind: 10,
    priority: TaskPriority.medium,
  );
  await task(t('Dinner with Sara', 'عشا مع سارة'), day: 0, at: 20 * 60, remind: 30, kind: TaskKind.event, tags: [food]);
  await task(
    t('Buy groceries', 'أشتري طلبات البيت'),
    day: 1,
    folder: home,
    steps: [(t('Milk and eggs', 'لبن وبيض'), false), (t('Lentils', 'عدس'), false), (t('Coffee', 'بن'), false)],
  );
  await task(t('Team meeting', 'اجتماع الفريق'), day: 1, at: 11 * 60, remind: 10, kind: TaskKind.event, folder: work);
  await task(
    t('Pay the electricity bill', 'أدفع فاتورة الكهربا'),
    day: 3,
    priority: TaskPriority.medium,
    folder: home,
    deadline: true,
  );
  await task(
    t('Train to Aswan', 'قطر أسوان'),
    day: 4,
    at: 22 * 60 + 15,
    remind: 120,
    kind: TaskKind.event,
    tags: [travel],
  );
  await task(
    t('Mock exam', 'امتحان تجريبي'),
    day: 8,
    at: 9 * 60,
    kind: TaskKind.event,
    folder: study,
    priority: TaskPriority.high,
  );
  await task(t('Send the Arabic text for the website', 'أبعت النص الإنجليزي للموقع'), day: 9, folder: work);
  await task(t('Return the library books', 'أرجّع كتب المكتبة'), day: 12, folder: study, tags: [reading]);
  await task(t('Print photos from the trip', 'أطبع صور الرحلة'), folder: ideas, tags: [travel]);

  Future<void> routine(String title, RecurrenceRule rule, Folder folder, Set<int> missed, {bool today_ = false}) async {
    final x = await task(
      title,
      repeat: rule,
      folder: folder,
      day: rule.start.daysUntil(today) == 0 ? 0 : -rule.start.daysUntil(today),
    );
    for (var ago = today_ ? 0 : 1; ago <= 34; ago++) {
      final d = today.addDays(-ago);
      if (rule.occursOn(d) && !missed.contains(ago)) await tasks.setOccurrenceDone(x.id, d, true);
    }
  }

  final start = today.addDays(-34);
  await routine(
    t('Read for 20 minutes', 'أقرا ٢٠ دقيقة'),
    RecurrenceRule(frequency: RecurrenceFrequency.daily, start: start),
    study,
    {15, 16, 27},
    today_: true,
  );
  await routine(
    t('Drink water first thing', 'مية أول ما أصحى'),
    RecurrenceRule(frequency: RecurrenceFrequency.daily, start: start),
    home,
    {3, 11, 20, 21},
  );
  await routine(
    t('Water the plants', 'أسقي الزرع'),
    RecurrenceRule(
      frequency: RecurrenceFrequency.weekly,
      start: start,
      weekdays: {today.weekday, today.addDays(3).weekday},
    ),
    home,
    const {},
  );

  final cards = sl<FlashcardRepository>();
  final spanish = await cards.createDeck(name: t('Spanish for travelers', 'إنجليزي للسفر'), color: coral);
  for (final (f, b)
      in _lang == 'ar'
          ? const [
              ('شباك التذاكر فين؟', 'Where is the ticket office?'),
              ('ممكن الحساب؟', 'Could we have the bill, please?'),
              ('القطر متأخر', 'The train is delayed'),
              ('على اليمين', 'On the right'),
              ('بكام ده؟', 'How much is this?'),
              ('محتاج مساعدة', 'I need help'),
            ]
          : const [
              ('Where is the station?', '¿Dónde está la estación?'),
              ('The bill, please', 'La cuenta, por favor'),
              ('The train is late', 'El tren llega tarde'),
              ('On the right', 'A la derecha'),
              ('How much is it?', '¿Cuánto cuesta?'),
              ('I need help', 'Necesito ayuda'),
            ]) {
    await cards.createCard(deckId: spanish.id, front: f, back: b);
  }
  final bones = await cards.createDeck(name: t('Color theory', 'نظرية الألوان'), color: sky);
  for (final (f, b) in [
    (t('Complement of blue', 'مكمّل الأزرق'), t('Orange', 'البرتقالي')),
    (t('What is a tint?', 'يعني إيه درجة فاتحة؟'), t('A color with white added', 'لون مضاف له أبيض')),
    (t('Warm colors', 'الألوان الدافية'), t('Red, orange, yellow', 'أحمر وبرتقالي وأصفر')),
  ]) {
    await cards.createCard(deckId: bones.id, front: f, back: b);
  }

  final counters = sl<CounterRepository>();
  final water = await counters.create(
    name: t('Glasses of water', 'كوبايات المية'),
    color: sky,
    icon: 'water_drop',
    target: 8,
  );
  for (var i = 0; i < 5; i++) {
    await counters.add(water.id, 1);
  }
  final tasbih = await counters.create(name: t('Tasbih', 'تسبيح'), color: mint, icon: 'mosque', target: 33);
  await counters.add(tasbih.id, 21);
  final push = await counters.create(
    name: t('Push-ups', 'ضغط'),
    color: coral,
    icon: 'fitness_center',
    target: 100,
    step: 10,
  );
  await counters.add(push.id, 40);

  final now = DateTime.now();
  for (final (ago, sessions) in const [(0, 3), (1, 5), (2, 4), (3, 6), (4, 2), (5, 5), (6, 3)]) {
    for (var i = 0; i < sessions; i++) {
      final s = DateTime(now.year, now.month, now.day - ago, 8).add(Duration(minutes: 30 * i));
      if (s.isAfter(now)) continue;
      await db
          .into(db.pomodoroSessions)
          .insert(
            PomodoroSessionsCompanion.insert(
              kind: 0,
              startedAt: s.toUtc(),
              endedAt: s.add(const Duration(minutes: 25)).toUtc(),
              plannedSeconds: 1500,
              actualSeconds: 1500,
              completed: true,
              taskId: const Value(null),
            ),
          );
    }
  }
  // Nothing here waits to be sent anywhere.
  await db.customStatement('DELETE FROM sync_outbox');
}

/// Walks through the screens by itself. Each stop is announced with a line
/// `TOUR name`, and the script taking the pictures has a moment to do it.
Future<void> _walk(AppDatabase db) async {
  const look = Duration(milliseconds: 2600);
  Future<void> stop(String name, [FutureOr<void> Function()? go]) async {
    if (_tour != 'all' && !_tour.split(',').contains(name)) return;
    try {
      unawaited(Future.sync(go ?? () {}).catchError((Object e) => say('TOUR-ERROR $name $e')));
    } catch (e) {
      say('TOUR-ERROR $name $e');
    }
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    say('TOUR $name');
    await Future<void>.delayed(look);
    Get.until(
      (r) => Get.currentRoute == Routes.home && !(Get.isBottomSheetOpen ?? false) && !(Get.isDialogOpen ?? false),
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }

  Future<String> id(String table, String column, String value) async =>
      (await db.customSelect('SELECT id FROM $table WHERE $column = ?', variables: [Variable(value)]).getSingle())
          .read<String>('id');
  void open(String route, [Object? args]) => Get.toNamed(route, arguments: args);
  void scroll(double to) {
    void visit(Element e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final s = e.state as ScrollableState;
        if (s.position.axis == Axis.vertical && s.position.maxScrollExtent > 0 && TickerMode.valuesOf(e).enabled) {
          s.position.jumpTo(to.clamp(0, s.position.maxScrollExtent));
        }
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(visit);
  }

  Future<void> openAt(String route, double to, [Object? args]) async {
    open(route, args);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    scroll(to);
  }

  await Future<void>.delayed(const Duration(seconds: 3));
  final shell = Get.find<ShellController>();
  await stop('today');
  await stop('today2', () => scroll(520));
  shell.go(1);
  await stop('notes');
  await stop('notes2', () => scroll(430));
  shell.go(2);
  await stop('tasks');
  shell.go(3);
  await stop('calendar');
  shell.go(0);
  await stop('hub', ToolsHub.open);
  await stop('note', () async => open(Routes.note, await id('notes', 'title', t('Weekend in Aswan', 'أجازة أسوان'))));
  await stop('note_list', () async => open(Routes.note, await id('notes', 'title', t('Lentil soup', 'شوربة عدس'))));
  await stop('code', () async => open(Routes.note, await id('notes', 'title', 'top_words.py')));
  await stop(
    'task',
    () async => open(Routes.task, await id('tasks', 'title', t('Finish the landing page', 'أخلّص صفحة الموقع الأولى'))),
  );
  await stop('event', () async => open(Routes.task, await id('tasks', 'title', t('Dinner with Sara', 'عشا مع سارة'))));
  await stop('quick_add', QuickAddTask.show);
  await stop('appearance', AppearanceSheet.show);
  await stop('routines', () => open(Routes.routines));
  await stop('matrix', () => open(Routes.matrix));
  await stop('reminders', () => open(Routes.reminders));
  await stop('organize', () => open(Routes.organize));
  await stop('flashcards', () => open(Routes.flashcards));
  await stop('deck', () async => open(Routes.deck, await id('decks', 'name', t('Color theory', 'نظرية الألوان'))));
  await stop('study', () => open(Routes.study, const StudyArgs.review()));
  await stop('counters', () => open(Routes.counters));
  await stop('pomodoro', () => open(Routes.pomodoro));
  await stop('pomodoro2', () => openAt(Routes.pomodoro, 700));
  await stop('clock', () => open(Routes.clock, 0));
  await stop('alarms', () => open(Routes.clock, 1));
  await stop('timer', () => open(Routes.clock, 2));
  await stop('stopwatch', () => open(Routes.clock, 3));
  await stop('capture', () => open(Routes.capture));
  await stop('captures', () => open(Routes.captures));
  // The recording with the most results; there is one after a `voice` run.
  await stop('result', () async {
    int items(VoiceCapture c) => '"quote"'.allMatches(c.resultJson ?? '').length;
    final all = await sl<CaptureRepository>().watchRecent().first;
    all.sort((a, b) => items(b).compareTo(items(a)));
    open(Routes.captureResult, all.first.id);
  });
  await stop('scan', () => open(Routes.scan));
  await stop('models', () => open(Routes.models));
  await stop('models2', () => openAt(Routes.models, 900));
  await stop('search', () => open(Routes.search));
  await stop('private', () => open(Routes.privateSpace));
  await stop('files', () => open(Routes.files));
  await stop('archive', () => open(Routes.archive));
  await stop('trash', () => open(Routes.trash));
  await stop('widgets', () => open(Routes.widgets));
  await stop('backup', () => open(Routes.backup));
  await stop('account', () => open(Routes.account));
  // Google Play doesn't answer a test build. These are its prices in the US.
  Get.find<BillingService>().offers.assignAll({
    for (final (plan, period, amount) in const [
      (Plan.smart, Period.month, 4),
      (Plan.smart, Period.year, 30),
      (Plan.genius, Period.month, 6),
      (Plan.genius, Period.year, 50),
    ])
      (plan, period): StoreOffer(price: '\$$amount.00', amount: amount.toDouble()),
  });
  await stop('plans', () => open(Routes.purchase));
  await stop('plans2', () => openAt(Routes.purchase, 700));
  await stop('settings', () => open(Routes.settings));
  await stop('settings2', () => openAt(Routes.settings, 800));
  await stop('settings3', () => openAt(Routes.settings, 1600));
  await stop('settings4', () => openAt(Routes.settings, 2400));
  await stop('security', () => open(Routes.security));
  // As if the app had been locked; opening it takes the device's own lock.
  await stop('locked', () {
    AppLock.to
      ..apply({'lock.app': 'true', 'lock.after': '0'})
      ..device.shieldPreview(true);
  });
  await stop('onboarding', () => open(Routes.onboarding));
  say('TOUR-DONE');
}

/// Installs options the way the On-device AI page does.
Future<bool> _install(List<ModelOption> options) async {
  final models = Get.find<ModelManager>();
  for (final o in options) {
    final clock = Stopwatch()..start();
    if (!models.isInstalled(o)) await models.download(o);
    var last = '';
    while (!models.isInstalled(o)) {
      final x = models.stateOf(o), line = '${x.phase.name} ${(x.progress * 10).floor() * 10}%';
      if (line != last) say('INSTALL ${o.id} $line');
      last = line;
      if (x.phase == ModelPhase.failed || clock.elapsed.inMinutes > 15) return false;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await models.select(o);
    say('INSTALL ${o.id} installed after ${clock.elapsed.inSeconds} s');
  }
  return true;
}

/// Reads every photo in the folder scan with the real scanner screen, then
/// sorts the last one into tasks and notes.
Future<void> _scan(int tier) async {
  await Future<void>.delayed(const Duration(seconds: 3));
  if (!await _install([scannerOptions[tier]])) return say('SCAN-DONE failed');
  final dir = Directory('${await _exchange()}/scan');
  final files = dir.listSync().whereType<File>().map((f) => f.path).toList()..sort();
  for (final f in files) {
    final name = f.split('/').last, clock = Stopwatch()..start();
    final c = ScanController(Get.find<PageReader>());
    unawaited(Get.to<void>(() => ScanView(controller: c)));
    await Future<void>.delayed(const Duration(seconds: 1));
    final bad = await c.add([f]);
    say('SCAN $name opened after ${clock.elapsedMilliseconds} ms, bad=$bad, edges found=${c.pages.first.found}');
    await Future<void>.delayed(const Duration(seconds: 6));
    clock.reset();
    await c.read();
    say('SCAN $name read after ${clock.elapsedMilliseconds} ms: ${c.stage.value.name} ${c.problem.value?.name}');
    say('SCAN-TEXT $name ${jsonEncode(c.texts)}');
    await Future<void>.delayed(const Duration(seconds: 6));
    if (f != files.last) Get.back<void>();
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  say('SCAN-DONE');
}

/// Installs a speech and an organizer option (`voice`, `voice1`, `voice2`, or
/// `voice10` for the middle speech and the small organizer option),
/// then sends every recording in the folder voice through the real pipeline.
Future<void> _voice(int speech, int organizer) async {
  await Future<void>.delayed(const Duration(seconds: 3));
  final pipeline = Get.find<CapturePipeline>();
  final captures = sl<CaptureRepository>();
  if (!await _install([speechOptions[speech], organizerOptions[organizer]])) return say('VOICE-DONE failed');
  final dir = Directory('${await _exchange()}/voice');
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.wav')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    final name = f.path.split('/').last, clock = Stopwatch()..start();
    await f.copy('${(await sl<FileStorage>().recordingsDir()).path}/$name');
    var c = await captures.create(audioPath: name, durationMs: (f.lengthSync() - 44) ~/ 32);
    Future<void> settle() async {
      await pipeline.kick();
      do {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        c = (await captures.get(c.id))!;
      } while (pipeline.busyId.value != null);
    }

    await settle();
    say(
      'VOICE $name heard after ${clock.elapsedMilliseconds} ms: ${c.status.name} quality=${c.quality} "${c.transcript}"',
    );
    if ((c.transcript ?? '').isEmpty) continue;
    final problem = await pipeline.analyze(c.id, c.transcript!);
    if (problem != null) {
      say('VOICE $name not analyzed: ${problem.name}');
      continue;
    }
    await settle();
    say('VOICE $name organized after ${clock.elapsedMilliseconds} ms: ${c.status.name} ${c.resultJson}');
  }
  say('VOICE-DONE');
}

/// Sets a real timer, task reminder and alarm, one after the other, so that a
/// person or a script can close the app and see what the phone does.
Future<void> _ring() async {
  await Future<void>.delayed(const Duration(seconds: 3));
  final now = DateTime.now();
  final alarm = DateTime(now.year, now.month, now.day, now.hour, now.minute + 3);
  final alarms = Get.find<AlarmService>();
  for (final a in [...alarms.alarms]) {
    await alarms.delete(a.id);
  }
  Get.find<TimerService>().start(const Duration(seconds: 45));
  final at = alarm.subtract(const Duration(minutes: 1));
  await sl<TaskRepository>().create(
    title: t('Water the basil', 'أسقي الريحان'),
    dueDate: LocalDate.fromDateTime(at),
    dueMinute: at.hour * 60 + at.minute,
    remindAt: at,
  );
  await alarms.create(AlarmEntry(id: 0, minute: alarm.hour * 60 + alarm.minute, label: t('Test alarm', 'منبه تجربة')));
  await Future<void>.delayed(const Duration(seconds: 4));
  say('RING timer ${now.add(const Duration(seconds: 45))} reminder $at alarm $alarm');
  say('RING-DONE');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _options();
  await bootstrap();
  final db = sl<AppDatabase>(), s = Get.find<SettingsService>();
  var fresh = false;
  if (await _makeRoom(db)) {
    await _fill(db);
    await db.setKv('demo.content', '$_lang$_version');
    final n = await db
        .customSelect('SELECT count(*) AS n FROM notes WHERE title <> ?', variables: [const Variable('')])
        .getSingle();
    say('DEMO filled, ${n.read<int>('n')} notes');
    fresh = true;
  }
  final mine = await db.getKv('demo.content') != null;
  if (mine) {
    s.localeCode.value = _lang;
    s.themeMode.value = _theme == 'dark' ? ThemeMode.dark : ThemeMode.light;
    s.onboardingDone.value = true;
  }
  runApp(const NautaApp());
  if (fresh) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await s.setLocale(_lang);
      await s.setThemeMode(_theme == 'dark' ? ThemeMode.dark : ThemeMode.light);
      await s.completeOnboarding();
      await s.setTourDone(true);
    });
  }
  if (mine && _tour.startsWith('voice')) {
    final tiers = [for (final c in _tour.substring(5).split('')) int.parse(c)];
    unawaited(
      _voice(tiers.firstOrNull ?? 0, tiers.lastOrNull ?? 0).catchError((Object e) => say('VOICE-DONE error $e')),
    );
  } else if (mine && _tour.startsWith('scan') && _tour.length == 5) {
    unawaited(_scan(int.parse(_tour.substring(4))).catchError((Object e) => say('SCAN-DONE error $e')));
  } else if (mine && _tour == 'ring') {
    unawaited(_ring().catchError((Object e) => say('RING-DONE error $e')));
  } else if (mine && _tour.isNotEmpty) {
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      say('TOUR-ERROR ${d.exceptionAsString().split('\n').first}');
      before?.call(d);
    };
    unawaited(_walk(db).catchError((Object e) => say('TOUR-ERROR walk $e')));
  }
}
