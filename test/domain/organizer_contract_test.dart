import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/services/organizer_contract.dart';
import 'package:note_it/features/model_management/device_profile.dart';
import 'package:note_it/features/model_management/model_catalog.dart';

void main() {
  final today = LocalDate.parse('2026-12-19'); // Saturday

  group('OrganizerValidator', () {
    test('the reference example becomes complete, dated items', () {
      final items = OrganizerValidator.validate(jsonDecode(organizerExampleAssistant), organizerExampleUser, today);
      expect(items.length, 4);
      final flutter = items[0];
      expect(flutter.kind, OrganizedKind.task);
      expect(flutter.date, LocalDate.parse('2026-12-20'));
      expect(flutter.priority, TaskPriority.high);
      expect(flutter.urgent, isTrue);
      expect(flutter.details, contains('Sunday'));
      expect(flutter.remind, isFalse, reason: 'a due date alone is not a reminder request');
      final groceries = items[1];
      expect(groceries.date, LocalDate.parse('2026-12-25'));
      expect(groceries.subtasks, ['Milk', 'Eggs', 'Bread']);
      expect(groceries.category, 'shopping');
      final dentist = items[2];
      expect(dentist.date, LocalDate.parse('2026-12-21'));
      expect(dentist.minute, 9 * 60);
      expect(dentist.remind, isTrue);
      expect(items[3].kind, OrganizedKind.note);
      expect(items[3].date, isNull);
    });

    test('model cannot invent a reminder the person never asked for', () {
      final items = OrganizerValidator.validate(
        {
          'items': [
            {
              'kind': 'task',
              'title': 'Pay rent',
              'details': '',
              'when': 'tomorrow',
              'remind': true,
              'priority': 'none',
              'tags': [],
            },
          ],
        },
        'pay rent tomorrow',
        today,
      );
      expect(items.single.remind, isFalse);
    });

    test('hallucinated date phrases are ignored', () {
      const transcript = 'Call the bank about the card';
      final items = OrganizerValidator.validate(
        {
          'items': [
            {
              'kind': 'task',
              'title': 'Call the bank',
              'details': '',
              'when': 'next Monday',
              'priority': 'none',
              'tags': [],
            },
          ],
        },
        transcript,
        today,
      );
      expect(items.single.date, isNull);
      expect(items.single.whenPhrase, isEmpty);
    });

    test('Arabic items keep their language and resolve colloquial dates', () {
      const transcript = 'لازم أخلص مشروع فلاتر بكرة وأشتري خضار يوم الجمعة';
      final items = OrganizerValidator.validate(
        {
          'items': [
            {
              'kind': 'task',
              'title': 'أخلص مشروع فلاتر',
              'details': '',
              'when': 'بكرة',
              'priority': 'none',
              'tags': ['شغل'],
            },
            {
              'kind': 'task',
              'title': 'أشتري خضار',
              'details': '',
              'when': 'يوم الجمعة',
              'priority': 'none',
              'tags': [],
            },
          ],
        },
        transcript,
        today,
      );
      expect(items[0].title, 'أخلص مشروع فلاتر');
      expect(items[0].date, LocalDate.parse('2026-12-20'));
      expect(items[1].date, LocalDate.parse('2026-12-25'));
      expect(items[0].tags, ['شغل']);
    });

    test('malformed output falls back to a single note', () {
      for (final bad in [
        null,
        'text',
        42,
        {'items': 'nope'},
        {'items': []},
        {
          'items': [
            {'title': ''},
          ],
        },
      ]) {
        final items = OrganizerValidator.validate(bad, 'remember the wifi password is on the router', today);
        expect(items.single.kind, OrganizedKind.note, reason: '$bad');
        expect(items.single.details, contains('wifi'));
      }
    });

    test('sanitizes control and bidi-override characters, dedupes, caps lengths', () {
      final items = OrganizerValidator.validate(
        {
          'items': [
            {
              'kind': 'task',
              'title': 'Pay\u202E rent\u0000',
              'details': 'x' * 5000,
              'when': '',
              'priority': 'urgent',
              'tags': ['#money', 1, 'a'],
            },
            {'kind': 'task', 'title': 'pay rent', 'details': '', 'when': '', 'priority': 'none', 'tags': []},
          ],
        },
        'pay rent',
        today,
      );
      expect(items.length, 1);
      expect(items.single.title, 'Pay rent');
      expect(items.single.details.length, 2000);
      expect(items.single.priority, TaskPriority.none, reason: 'unknown enum → none');
      expect(items.single.tags, ['money']);
    });

    test('notes never carry a priority', () {
      final items = OrganizerValidator.validate(
        {
          'items': [
            {'kind': 'note', 'title': 'Idea', 'details': '', 'when': '', 'priority': 'high', 'tags': []},
          ],
        },
        'idea',
        today,
      );
      expect(items.single.priority, TaskPriority.none);
    });

    test('chunking splits long transcripts on sentences', () {
      final long = List.generate(200, (i) => 'Sentence number $i is here.').join(' ');
      final chunks = OrganizerValidator.chunk(long, maxChars: 500);
      expect(chunks.length, greaterThan(1));
      expect(chunks.every((c) => c.length <= 500), isTrue);
      expect(chunks.join(' ').length, closeTo(long.length, 200));
    });
  });

  group('MemoryPolicy', () {
    DeviceProfile android(int gb, {bool lowRam = false, bool is64 = true}) => DeviceProfile(
      platform: 'android',
      totalBytes: gb * 1024 * 1024 * 1024,
      availableBytes: gb * 1024 * 1024 * 1024 ~/ 2,
      isLowRamDevice: lowRam,
      is64Bit: is64,
    );

    test('4 GB phone gets only light models', () {
      final d = android(4);
      final large = modelById('whisper-large-v3-turbo-q5_0')!;
      final qwen4b = modelById('qwen3-4b-q4_k_m')!;
      expect(MemoryPolicy.classify(large, d), Compatibility.incompatible);
      expect(MemoryPolicy.classify(qwen4b, d), Compatibility.incompatible);
      expect(MemoryPolicy.recommended(ModelKind.speech, d)!.id, 'whisper-base-q8_0');
      expect(MemoryPolicy.recommended(ModelKind.organizer, d), isNull, reason: 'no organizer fits comfortably in 4 GB');
    });

    test('8 GB phone gets Whisper Small and Qwen2.5 1.5B', () {
      final d = android(8);
      expect(MemoryPolicy.recommended(ModelKind.speech, d)!.id, 'whisper-small-q5_1');
      expect(MemoryPolicy.recommended(ModelKind.organizer, d)!.id, 'qwen2.5-1.5b-q4_k_m');
      expect(MemoryPolicy.classify(modelById('qwen3-4b-q4_k_m')!, d), Compatibility.incompatible);
    });

    test('16 GB phone can use the largest models', () {
      final d = android(16);
      expect(MemoryPolicy.recommended(ModelKind.speech, d)!.id, 'whisper-large-v3-turbo-q5_0');
      expect(MemoryPolicy.recommended(ModelKind.organizer, d)!.id, 'qwen3-4b-q4_k_m');
    });

    test('low-RAM and 32-bit devices are restricted further', () {
      expect(MemoryPolicy.budgetMb(android(4, lowRam: true)), lessThan(MemoryPolicy.budgetMb(android(4))));
      expect(MemoryPolicy.budgetMb(android(8, is64: false)), lessThanOrEqualTo(900));
    });

    test('live check refuses when available memory is short', () {
      final m = modelById('qwen2.5-1.5b-q4_k_m')!;
      const tight = DeviceProfile(platform: 'android', totalBytes: 8 << 30, availableBytes: 1200 << 20);
      const roomy = DeviceProfile(platform: 'android', totalBytes: 8 << 30, availableBytes: 3000 << 20);
      expect(MemoryPolicy.canLoadNow(m, tight), isFalse);
      expect(MemoryPolicy.canLoadNow(m, roomy), isTrue);
    });

    test('unknown device never claims compatibility', () {
      expect(MemoryPolicy.classify(speechModels.first, DeviceProfile.unknown), Compatibility.incompatible);
    });

    test('catalog has no English-only whisper models and pins revisions', () {
      for (final m in allModels) {
        expect(m.fileName.contains('.en'), isFalse);
        expect(m.url.path, contains('/resolve/${m.revision}/'));
        expect(m.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
      }
    });
  });
}
