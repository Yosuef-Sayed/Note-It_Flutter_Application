import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/services/organizer_contract.dart';
import 'package:nauta/domain/services/transcript_gate.dart';

/// Recorded on Saturday 19 December 2026 at 14:30.
final _at = DateTime(2026, 12, 19, 14, 30);

OrganizerResult _run(String said, List<Map<String, Object?>> items, {OrganizerContext? context}) => OrganizerValidator(
  said,
  context ?? OrganizerContext(recordedAt: _at),
).validate({'items': items}, TranscriptGate.check(said));

Map<String, Object?> _item(String quote, String type, String title, [List<String> list = const []]) => {
  'quote': quote,
  'type': type,
  'title': title,
  'list': list,
};

void main() {
  group('never invents', () {
    test('the reported failure: a dot must not become four entries', () {
      expect(TranscriptGate.check('.').usable, isFalse, reason: 'the model is not even asked');
      final r = _run('.', [
        _item('I need to finish my Flutter project tomorrow', 'task', 'Finish the Flutter project'),
        _item('call the dentist next Monday morning', 'reminder', 'Call the dentist'),
        _item('Buy groceries on Friday', 'shopping', 'Buy groceries', ['milk', 'eggs']),
        _item('a new application that tracks plants', 'idea', 'App idea: plant tracker'),
      ]);
      expect(r.items, isEmpty);
      expect(r.rejected, 4);
    });

    test('copies of the worked examples are thrown away', () {
      for (final (said, answer) in [...organizerExamplesEnglish, ...organizerExamplesArabic]) {
        final json = OrganizerValidator.decode(answer)!;
        final r = OrganizerValidator(
          'I should clean the kitchen',
          OrganizerContext(recordedAt: _at),
        ).validate(json, TranscriptGate.check('I should clean the kitchen'));
        expect(r.items, isEmpty, reason: said);
      }
    });

    test('a title with words nobody said is replaced by the person\'s own', () {
      final r = _run('I need to call the bank', [_item('I need to call the bank', 'task', 'Pay the electricity bill')]);
      expect(r.items.single.title, 'Call the bank');
    });

    test('a translated title is replaced', () {
      final r = _run('لازم أكلم البنك', [_item('لازم أكلم البنك', 'task', 'Call the bank')]);
      expect(r.items.single.title, 'أكلم البنك');
    });

    test('what the person called an idea is kept as one', () {
      const en = 'I also want to remember this idea for a new application', ar = 'وعندي فكرة تطبيق للوصفات';
      expect(_run(en, [_item(en, 'note', 'New application')]).items.single.kind, OrganizedKind.idea);
      expect(_run(ar, [_item(ar, 'note', 'تطبيق للوصفات')]).items.single.kind, OrganizedKind.idea);
      expect(_run(en, [_item(en, 'task', 'New application')]).items.single.kind, OrganizedKind.idea);
      expect(OrganizerValidator.titleFrom('and I also want to remember this idea for a new app'), 'A new app');
      const duty = 'I need to present my idea to Ali';
      expect(_run(duty, [_item(duty, 'task', 'Present my idea to Ali')]).items.single.kind, OrganizedKind.task);
    });

    test('changed numbers are not accepted', () {
      final r = _run('transfer 500 pounds to Ali', [
        _item('transfer 500 pounds to Ali', 'task', 'Transfer 5000 pounds to Ali'),
      ]);
      expect(r.items.single.title, contains('500'));
      expect(r.items.single.title, isNot(contains('5000')));
    });

    test('list entries that were not said are dropped', () {
      final r = _run('buy milk and eggs', [
        _item('buy milk and eggs', 'shopping', 'Buy milk and eggs', ['milk', 'eggs', 'bread']),
      ]);
      expect(r.items.single.steps, ['milk', 'eggs']);
    });

    test('a step that only repeats the title is no step', () {
      const said = 'The dentist appointment is on Friday at 5 pm';
      expect(
        _run(said, [
          _item(said, 'event', 'Dentist appointment', ['dentist appointment']),
        ]).items.single.steps,
        isEmpty,
      );
      const call = 'I need to call Ali about the contract';
      expect(
        _run(call, [
          _item(call, 'task', 'Call Ali about the contract', ['the contract']),
        ]).items.single.steps,
        isEmpty,
      );
      const trip = 'Prepare the trip, book the tickets and pack the bags';
      expect(
        _run(trip, [
          _item(trip, 'task', 'Prepare the trip', ['prepare the trip', 'book the tickets', 'pack the bags']),
        ]).items.single.steps,
        ['book the tickets', 'pack the bags'],
      );
      const buy = 'buy milk';
      expect(
        _run(buy, [
          _item(buy, 'shopping', 'Buy milk', ['milk']),
        ]).items.single.steps,
        ['milk'],
        reason: 'a shopping list of one is still a list',
      );
    });

    test('no reminder unless asked for', () {
      final r = _run('pay rent tomorrow', [_item('pay rent tomorrow', 'reminder', 'Pay rent')]);
      expect(r.items.single.kind, OrganizedKind.task);
      expect(r.items.single.remind, isFalse);
    });

    test('one thing said once is one entry', () {
      final r = _run('I want to go to the gym', [
        _item('I want to go to the gym', 'task', 'Go to the gym'),
        _item('go to the gym', 'event', 'Gym'),
        _item('I want to go', 'note', 'Want to go'),
      ]);
      expect(r.items, hasLength(1));
    });

    test('the past is not a to-do', () {
      final r = _run('yesterday I went to the market', [
        _item('yesterday I went to the market', 'task', 'Go to the market'),
      ]);
      expect(r.items, isEmpty);
      expect(r.leftover, isNotEmpty, reason: 'but the words are not lost');
    });
  });

  group('timing', () {
    OrganizedItem one(String said, [String type = 'task']) => _run(said, [_item(said, type, '')]).items.single;

    test('كمان ٣ أيام', () {
      final i = one('كمان ٣ أيام هسلم المشروع');
      expect(i.date?.key, '2026-12-22');
      expect(i.minute, isNull);
      expect(i.whenPhrase, 'كمان ٣ أيام');
      expect(i.title, 'هسلم المشروع');
    });

    test('a date alone gets no time, a time alone gets no date', () {
      final d = one('submit the report on Friday');
      expect((d.date?.key, d.minute), ('2026-12-25', null));
      expect(d.clarify, isEmpty);
      final t = one('أكلم الدكتور الساعة ٥ العصر');
      expect((t.date, t.minute), (null, null));
      expect(t.clarify.single.kind, Clarify.day);
      expect(t.clarify.single.options.first, (LocalDate.parse('2026-12-19'), 17 * 60));
      expect(t.whenPhrase, contains('الساعة ٥'));
    });

    test('an unclear hour is asked about, not guessed', () {
      final i = one('meet Sara tomorrow at 5');
      expect(i.date?.key, '2026-12-20');
      expect(i.minute, isNull);
      expect(i.clarify.single.kind, Clarify.halfDay);
      expect(i.clarify.single.options.map((o) => o.$2), [17 * 60, 5 * 60]);
    });

    test('"next month" keeps the words and asks for the day', () {
      final i = one('renew the car licence next month');
      expect(i.date, isNull);
      expect(i.whenPhrase, 'next month');
      expect(i.clarify.single.kind, Clarify.exactDate);
    });

    test('deadline, event date and reminder time are different things', () {
      expect(one('submit the report by Friday').isDeadline, isTrue);
      final e = one('Sara\'s wedding on Friday', 'event');
      expect((e.kind, e.isDeadline, e.minute), (OrganizedKind.event, false, null), reason: 'all-day event');
      final r = one('remind me tomorrow about the report due Friday', 'reminder');
      expect(r.date?.key, '2026-12-25');
      expect(r.isDeadline, isTrue);
      expect(r.remindDate?.key, '2026-12-20');
      final lead = one('اجتماع بكرة الساعة ٥ العصر وفكرني قبلها بساعة', 'event');
      expect((lead.date?.key, lead.minute), ('2026-12-20', 17 * 60));
      expect((lead.remind, lead.remindLead), (true, 60));
    });

    test('relative dates count from the recording, not from now', () {
      final r = OrganizerValidator('أروح البنك بكرة', OrganizerContext(recordedAt: DateTime(2026, 12, 31, 23, 50)))
          .validate({
            'items': [_item('أروح البنك بكرة', 'task', 'أروح البنك')],
          }, TranscriptGate.check('أروح البنك بكرة'));
      expect(r.items.single.date?.key, '2027-01-01');
    });

    test('a date the model left out of the quote still finds its entry', () {
      final r = _run('يوم الجمعة هشتري طلبات البيت وبعد بكرة هروح للدكتور', [
        _item('هشتري طلبات البيت', 'task', 'طلبات البيت'),
        _item('هروح للدكتور', 'event', 'الدكتور'),
      ]);
      expect(r.items.map((i) => i.date?.key), ['2026-12-25', '2026-12-21']);
    });

    test('a day said first counts for the whole sentence', () {
      final r = _run('Tomorrow I have to buy bread and call Ahmed. I also need to paint the wall', [
        _item('Tomorrow I have to buy bread', 'task', 'Buy bread'),
        _item('call Ahmed', 'task', 'Call Ahmed'),
        _item('I also need to paint the wall', 'task', 'Paint the wall'),
      ]);
      expect(r.items.map((i) => i.date?.key), ['2026-12-20', '2026-12-20', null]);
    });

    test('a day at the end of a sentence stays there, also when the model copied the full stop', () {
      final r = _run('Back on Sunday. Book the train. Pack the camera', [
        _item('Back on Sunday.', 'event', 'Back'),
        _item('Book the train.', 'task', 'Book the train'),
        _item('Pack the camera', 'task', 'Pack the camera'),
      ]);
      expect(r.items.map((i) => i.date?.key), ['2026-12-20', null, null]);
      final ar = _run('راجعين يوم الجمعة. احجز القطر. جهز الشنطة', [
        _item('راجعين يوم الجمعة.', 'event', 'راجعين'),
        _item('احجز القطر.', 'task', 'احجز القطر'),
        _item('جهز الشنطة', 'task', 'جهز الشنطة'),
      ]);
      expect(ar.items.map((i) => i.date?.key), ['2026-12-25', null, null]);
    });

    test('repeating', () {
      final i = one('take the medicine every day at 9 am');
      expect(i.repeat?.frequency, RecurrenceFrequency.daily);
      expect(i.minute, 9 * 60);
      expect(one('كل يوم جمعة أزور جدتي').repeat?.weekdays, {5});
    });
  });

  group('several things at once', () {
    const said =
        'I need to finish my Flutter project tomorrow, buy groceries on Friday, and I also want to remember this idea for a new application.';
    test('the brief\'s own example', () {
      final r = _run(said, [
        _item('I need to finish my Flutter project tomorrow', 'task', 'Finish my Flutter project'),
        _item('buy groceries on Friday', 'task', 'Buy groceries'),
        _item('I also want to remember this idea for a new application', 'idea', 'Idea for a new application'),
      ]);
      expect(r.items.map((i) => i.kind), [OrganizedKind.task, OrganizedKind.task, OrganizedKind.idea]);
      expect(r.items.map((i) => i.date?.key), ['2026-12-20', '2026-12-25', null]);
      expect(r.leftover, isEmpty);
    });

    test('joining words between two entries are not offered as something said', () {
      final r = _run(said, [
        _item('I need to finish my Flutter project tomorrow', 'task', 'Finish my Flutter project'),
        _item('buy groceries on Friday', 'task', 'Buy groceries'),
        _item('remember this idea for a new application', 'idea', 'Idea for a new application'),
      ]);
      expect(r.items, hasLength(3));
      expect(r.leftover, isEmpty, reason: '"and I also want" says nothing');
      const ar = 'أشتري لبن بكرة وكمان أنا عايز ممكن أكلم أحمد يوم الخميس';
      final b = _run(ar, [_item('أشتري لبن بكرة', 'task', 'أشتري لبن')]);
      expect(b.leftover.single, contains('أكلم أحمد'), reason: 'real words stay');
    });

    test('two things with their own days are split even if the model merged them', () {
      const s = 'لازم أعمل review للكود بتاع أحمد النهارده وبعدين أحضر الـ presentation بتاعت يوم الاتنين';
      final r = _run(s, [_item(s, 'task', 'review للكود')]);
      expect(r.items.map((i) => i.date?.key), ['2026-12-19', '2026-12-21']);
      expect(r.items.last.title, contains('presentation'));
      final one = _run('gym on Monday and Wednesday', [_item('gym on Monday and Wednesday', 'task', 'Gym')]);
      expect(one.items, hasLength(1), reason: 'one thing on two days');
    });

    test('every entry points at the words it came from', () {
      final r = _run(said, [_item('buy groceries on friday', 'task', 'Buy groceries')]);
      final i = r.items.single;
      expect(said.substring(i.start, i.end), 'buy groceries on Friday');
      expect(r.leftover, hasLength(2), reason: 'what the model missed is offered, not lost');
    });
  });

  test('importance and urgency come from the words', () {
    OrganizedItem one(String s) => _run(s, [_item(s, 'task', '')]).items.single;
    expect(one('It is very important to pay the bill').priority, TaskPriority.high);
    expect(one('ضروري أدفع الفاتورة').priority, TaskPriority.high);
    expect(one('fix the sink, it is urgent').urgent, isTrue);
    expect(one('clean the desk, no rush').priority, TaskPriority.low);
    expect(one('أرتب المكتب مش مستعجل').urgent, isFalse);
    expect(one('water the plants').priority, TaskPriority.none);
  });

  test('existing folders and tags are reused, new ones only on request', () {
    final now = DateTime(2026);
    final ctx = OrganizerContext(
      recordedAt: _at,
      folders: [Folder(id: 'f1', name: 'الجامعة', color: 0, createdAt: now, updatedAt: now)],
      tags: [Tag(id: 't1', name: 'Flutter', color: 0, createdAt: now, updatedAt: now)],
    );
    final a = _run('لازم أسلم بحث الجامعة', [
      _item('لازم أسلم بحث الجامعة', 'task', 'بحث الجامعة'),
    ], context: ctx).items.single;
    expect((a.folderId, a.newFolder), ('f1', null));
    final b = _run('update the flutter app', [
      _item('update the flutter app', 'task', 'Update the flutter app'),
    ], context: ctx).items.single;
    expect(b.tagIds, ['t1']);
    expect(b.newFolder, isNull);
    const ask = 'create a new folder called Garden';
    expect(_run(ask, [_item(ask, 'task', '')], context: ctx).items.single.newFolder, 'Garden');
  });

  group('damaged answers', () {
    test('whole entries are recovered from a cut-off answer', () {
      final j = OrganizerValidator.decode(
        '{"items":[{"quote":"buy milk","type":"shopping","title":"Milk","list":["milk"]},{"quote":"call A',
      );
      expect((j!['items'] as List), hasLength(1));
    });
    test('decorated answers', () {
      expect(OrganizerValidator.decode('<think>hm</think>```json\n{"items":[]}\n```'), {'items': isEmpty});
      expect(OrganizerValidator.decode('Sorry, I cannot do that'), isNull);
    });
    test('nonsense is dropped without a crash', () {
      final r = OrganizerValidator('buy milk', OrganizerContext(recordedAt: _at)).validate({
        'items': [
          42,
          null,
          {'quote': 7},
          {'type': 'task'},
          {'quote': '...', 'type': 'x', 'title': [], 'list': 'no'},
        ],
      }, TranscriptGate.check('buy milk'));
      expect(r.items, isEmpty);
      expect(r.rejected, 5);
    });
  });

  test('long recordings are split at sentence ends without losing text', () {
    final said = List.generate(200, (i) => 'Task number $i must be done.').join(' ');
    final parts = OrganizerValidator.chunk(said);
    expect(parts.length, greaterThan(2));
    expect(parts.join(' '), said);
    expect(parts.every((p) => p.endsWith('.')), isTrue);
    final unpunctuated = List.generate(900, (i) => 'word$i').join(' ');
    expect(OrganizerValidator.chunk(unpunctuated).join(' '), unpunctuated);
  });
}
