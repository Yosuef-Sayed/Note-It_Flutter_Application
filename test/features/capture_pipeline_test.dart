import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/core/services/settings_service.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/domain/services/organizer_contract.dart';
import 'package:nauta/domain/services/transcript_gate.dart';
import 'package:nauta/features/ai_assistant/ai_engines.dart';
import 'package:nauta/features/voice_recording/capture_pipeline.dart';
import 'package:nauta/features/voice_recording/capture_result_view.dart';

class FakeEars implements Transcriber {
  String text = '';
  int calls = 0;
  @override
  Future<String> transcribe(String wavPath, {String language = 'auto', void Function(int)? onProgress}) async {
    calls++;
    return text;
  }
}

/// Answers the way a small model does: with whatever [answer] says, however
/// wrong. The real validator decides what survives.
class FakeBrain implements Organizer {
  Object? answer;
  int calls = 0;
  AiUnavailable? unavailable;
  OrganizerContext? seen;

  @override
  Future<OrganizerResult> organize(TranscriptCheck check, OrganizerContext context) async {
    calls++;
    seen = context;
    if (unavailable case final e?) throw e;
    return OrganizerValidator(check.text, context).validate(answer as Map<String, dynamic>, check);
  }

  @override
  Future<String> assist(AssistAction action, String text, {void Function(String)? onText}) async => text;
}

Map<String, Object?> entry(String quote, String type, String title, [List<String> list = const []]) => {
  'quote': quote,
  'type': type,
  'title': title,
  'list': list,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late FakeEars ears;
  late FakeBrain brain;
  late CapturePipeline pipeline;
  CaptureRepository captures() => sl<CaptureRepository>();
  Future<List<TaskItem>> tasks() => sl<TaskRepository>().allActive();
  Future<List<Note>> notes() => sl<NoteRepository>().watchNotes(const NoteQuery()).first;

  setUp(() async {
    Get.testMode = true;
    dir = await Directory.systemTemp.createTemp('capture_test');
    await configureDependencies(
      database: AppDatabase(NativeDatabase.memory()),
      files: FileStorage(root: dir),
    );
    ears = FakeEars();
    brain = FakeBrain();
    pipeline = Get.put(CapturePipeline(transcriber: ears, organizer: brain));
  });

  tearDown(() async {
    await sl<AppDatabase>().close();
    await sl.reset();
    Get.reset();
    await dir.delete(recursive: true);
  });

  Future<VoiceCapture> record(String heard, {bool auto = true, int seconds = 8}) async {
    ears.text = heard;
    Get.find<SettingsService>().autoAnalyze.value = auto;
    final rec = await sl<FileStorage>().recordingsDir();
    File('${rec.path}/a.wav').writeAsStringSync('sound');
    final c = await captures().create(audioPath: 'a.wav', durationMs: seconds * 1000);
    await pipeline.kick();
    return (await captures().get(c.id))!;
  }

  final invented = {
    'items': [
      entry('Finish the Flutter project', 'task', 'Finish the Flutter project'),
      entry('Call the dentist', 'task', 'Call the dentist'),
      entry('Buy groceries', 'shopping', 'Buy groceries', ['milk']),
      entry('App idea: plant tracker', 'idea', 'App idea: plant tracker'),
    ],
  };

  group('A recording nobody can make out', () {
    for (final heard in ['.', '', '...', '؟', ' - ', 'ترجمة نانسي قنقر', 'you you you you you you you you you you']) {
      test('"$heard" creates nothing and never reaches the organizer', () async {
        brain.answer = invented;
        final c = await record(heard);
        expect(brain.calls, 0);
        expect(await tasks(), isEmpty);
        expect(await notes(), isEmpty);
        expect(c.status, CaptureStatus.awaitingReview);
        expect(TranscriptProblem.values.map((p) => p.name), contains(c.quality));
      });
    }

    test('sending "." for analysis by hand is refused as well', () async {
      final c = await record('Buy bread and milk tomorrow', auto: false);
      expect(await pipeline.analyze(c.id, ' . '), TranscriptProblem.empty);
      expect(brain.calls, 0);
      expect((await captures().get(c.id))!.transcript, 'Buy bread and milk tomorrow', reason: 'text is not lost');
    });

    test('trying again listens to the recording once more', () async {
      final c = await record('.');
      ears.text = 'Call Ahmed tomorrow';
      brain.answer = {
        'items': [entry('Call Ahmed tomorrow', 'task', 'Call Ahmed')],
      };
      await pipeline.retry(c.id, fromAudio: true);
      await _settle(pipeline);
      expect(ears.calls, 2);
      expect((await tasks()).single.title, 'Call Ahmed');
      expect((await captures().get(c.id))!.quality, isNull);
    });
  });

  test('entries the person never said are dropped even if the model insists', () async {
    brain.answer = {
      'items': [entry('I need to call my brother', 'task', 'Call my brother'), ...(invented['items']! as List)],
    };
    await record('I need to call my brother tomorrow at 5 pm');
    final t = (await tasks()).single;
    expect(t.title, 'Call my brother');
    expect(t.dueDate, LocalDate.today().addDays(1));
    expect(t.dueMinute, 17 * 60);
    expect(await notes(), isEmpty);
  });

  test('the prompt example produces two tasks and a note', () async {
    brain.answer = {
      'items': [
        entry('I need to finish my Flutter project tomorrow', 'task', 'Finish my Flutter project'),
        entry('buy groceries on Friday', 'shopping', 'Buy groceries'),
        entry('remember this idea for a new application', 'idea', 'Idea for a new application'),
      ],
    };
    final c = await record(
      'I need to finish my Flutter project tomorrow, buy groceries on Friday, and I also want to remember this idea for a new application.',
    );
    final all = await tasks();
    expect(all.length, 2);
    expect(all.firstWhere((t) => t.title.contains('Flutter')).dueDate, LocalDate.today().addDays(1));
    expect(all.firstWhere((t) => t.title.contains('groceries')).dueDate!.weekday, DateTime.friday);
    expect((await notes()).single.title, contains('application'));
    expect(captureItems(c).map((e) => e.quote), everyElement(isNotEmpty));
  });

  test('«كمان ٣ أيام» counts from the recording and keeps the words', () async {
    brain.answer = {
      'items': [entry('عندي ميعاد دكتور كمان ٣ أيام', 'event', 'ميعاد دكتور')],
    };
    await record('عندي ميعاد دكتور كمان ٣ أيام');
    final t = (await tasks()).single;
    expect(t.isEvent, isTrue);
    expect(t.dueDate, LocalDate.today().addDays(3));
    expect(t.dueMinute, isNull, reason: 'no time was said');
    expect(t.whenPhrase, contains('٣'));
    expect(t.hasReminder, isFalse, reason: 'a date is not a request for a reminder');
  });

  test('a shopping list becomes one task with its things to buy', () async {
    brain.answer = {
      'items': [
        entry('buy milk, eggs and bread', 'shopping', 'Groceries', ['milk', 'eggs', 'bread', 'butter']),
      ],
    };
    await record('Please buy milk, eggs and bread');
    final all = await tasks();
    final list = all.singleWhere((t) => !t.isSubtask);
    expect(all.where((t) => t.parentId == list.id).map((t) => t.title), ['milk', 'eggs', 'bread']);
  });

  test('something already on the list is not added twice', () async {
    final existing = await sl<TaskRepository>().create(title: 'Call Ahmed', dueDate: LocalDate.today().addDays(1));
    brain.answer = {
      'items': [entry('call Ahmed tomorrow', 'task', 'Call Ahmed')],
    };
    final c = await record('I have to call Ahmed tomorrow');
    expect((await tasks()).single.id, existing.id);
    expect(captureItems(c).single.existing, isTrue);
  });

  test('an unclear hour is asked about, not guessed', () async {
    brain.answer = {
      'items': [entry('اجتماع بكرة الساعة ٥', 'event', 'اجتماع')],
    };
    final c = await record('عندي اجتماع بكرة الساعة ٥');
    final e = captureItems(c).single;
    final q = e.ask.single;
    expect(q.kind, Clarify.halfDay);
    expect((await tasks()).single.dueMinute, isNull);
    expect(q.options.map((o) => o.$2), [17 * 60, 5 * 60], reason: 'the likelier hour first');
    await pipeline.answer(c.id, e.id, q, q.options.first);
    expect((await tasks()).single.dueMinute, 17 * 60);
    expect(captureItems((await captures().get(c.id))!).single.ask, isEmpty);
  });

  test('a thought is only added to a related note on request', () async {
    final trip = await sl<NoteRepository>().create(title: 'Alexandria trip', plainText: 'Book the hotel');
    brain.answer = {
      'items': [entry('For the Alexandria trip the train is cheaper than driving', 'note', 'Train is cheaper')],
    };
    final c = await record('For the Alexandria trip the train is cheaper than driving');
    expect((await notes()).length, 2);
    expect((await sl<NoteRepository>().getNote(trip.id))!.plainText, 'Book the hotel');
    final e = captureItems(c).single;
    expect(e.related?.id, trip.id);
    await pipeline.addToNote(c.id, e.id, trip.id);
    final after = (await sl<NoteRepository>().getNote(trip.id))!;
    expect(after.plainText, startsWith('Book the hotel'));
    expect(after.plainText, contains('cheaper than driving'));
    expect(jsonDecode(after.body), isA<List<Object?>>());
    expect((await notes()).single.id, trip.id);
  });

  test('without a model the text waits, and nothing is created', () async {
    brain.unavailable = const AiUnavailable(AiUnavailableReason.noOrganizerModel);
    final c = await record('Call Ahmed tomorrow about the contract');
    expect(c.status, CaptureStatus.needsModel);
    expect(c.transcript, contains('contract'));
    expect(await tasks(), isEmpty);
  });

  group('tasks out of a written note', () {
    Map<String, Object?> box(bool done) => {
      'insert': '\n',
      'attributes': {'list': done ? 'checked' : 'unchecked'},
    };
    final trip = [
      {'insert': 'Train on Thursday night, back on Sunday.\nBook the train'},
      box(true),
      {'insert': 'Hotel near the river'},
      box(true),
      {'insert': 'Boat to the Nubian village'},
      box(false),
      {'insert': 'Pack the camera and a warm jacket'},
      box(false),
    ];

    test('open boxes are taken as written, ticked ones are done, nothing is saved yet', () async {
      brain.answer = {
        'items': [
          entry('Train on Thursday night', 'event', 'Train'),
          entry('back on Sunday.', 'event', 'Back'),
          entry('Book the train Hotel near the river', 'task', 'Book a train hotel'),
          entry('Boat to the Nubian village', 'task', 'Boat to the Nubian village'),
        ],
      };
      final found = await pipeline.proposeFromNote(trip);
      expect(found.map((i) => i.title), [
        'Boat to the Nubian village',
        'Pack the camera and a warm jacket',
        'Train',
        'Back',
      ]);
      expect(found.take(2).every((i) => i.date == null && i.steps.isEmpty), isTrue, reason: 'Sunday is not theirs');
      expect(found.skip(2).every((i) => i.date != null), isTrue);
      expect(await tasks(), isEmpty);
    });

    test('a checklist needs no model, other text does', () async {
      brain.unavailable = const AiUnavailable(AiUnavailableReason.noOrganizerModel);
      expect((await pipeline.proposeFromNote(trip)).length, 2);
      expect((await pipeline.proposeFromNote(trip.skip(5).toList())).length, 1);
      expect(brain.calls, 1, reason: 'boxes alone are not worth a question');
      expect(
        () => pipeline.proposeFromNote([
          {'insert': 'Call Ahmed tomorrow about the contract\n'},
        ]),
        throwsA(isA<AiUnavailable>()),
      );
    });
  });

  test('processing twice does not double the entries', () async {
    brain.answer = {
      'items': [entry('water the plants', 'task', 'Water the plants')],
    };
    final c = await record('Remember to water the plants');
    await pipeline.retry(c.id);
    await _settle(pipeline);
    expect((await tasks()).length, 1);
  });

  test('model answers are cleaned of thoughts and wrapping', () {
    expect(LlamaOrganizer.tidy('<think>\nhmm\n</think>\n\nDone.'), 'Done.');
    expect(LlamaOrganizer.tidy('<think>still going'), '');
    expect(LlamaOrganizer.tidy('```text\nHello\n```'), 'Hello');
    expect(LlamaOrganizer.tidy('"Quoted answer"'), 'Quoted answer');
    expect(LlamaOrganizer.tidy('He said "yes" and "no"'), 'He said "yes" and "no"');
  });
}

Future<void> _settle(CapturePipeline p) async {
  for (var i = 0; i < 100; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (p.busyId.value == null && i > 3) return;
  }
}
