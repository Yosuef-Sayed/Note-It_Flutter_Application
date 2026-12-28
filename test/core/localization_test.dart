import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/app_name.dart';
import 'package:nauta/core/localization/app_translations.dart';
import 'package:nauta/core/localization/strings_ar.dart';
import 'package:nauta/core/localization/strings_en.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/domain/services/organizer_contract.dart';
import 'package:nauta/domain/services/task_planner.dart';
import 'package:nauta/domain/services/transcript_gate.dart';
import 'package:nauta/features/home_widgets/home_widget_service.dart';
import 'package:nauta/features/home_widgets/widget_design.dart';
import 'package:nauta/features/model_management/model_catalog.dart';
import 'package:nauta/features/plans/plan.dart';
import 'package:nauta/features/scanner/page_image.dart';
import 'package:nauta/features/tasks/tasks_view.dart';

void main() {
  test('English and Arabic have exactly the same keys', () {
    expect(arStrings.keys.toSet().difference(enStrings.keys.toSet()), isEmpty, reason: 'keys only in Arabic');
    expect(enStrings.keys.toSet().difference(arStrings.keys.toSet()), isEmpty, reason: 'keys missing in Arabic');
  });

  test('placeholders match between languages', () {
    final re = RegExp(r'@[a-z]+');
    for (final k in enStrings.keys) {
      final en = re.allMatches(enStrings[k]!).map((m) => m[0]).toSet();
      final ar = re.allMatches(arStrings[k]!).map((m) => m[0]).toSet();
      expect(ar, en, reason: 'placeholder mismatch for "$k"');
    }
  });

  test('no empty translations', () {
    for (final e in [...enStrings.entries, ...arStrings.entries]) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
    }
  });

  // A key that is used but was never written shows up as "n_notes" on screen.
  test('every text the app asks for exists', () {
    final used = RegExp(r"'([a-z][a-z0-9_]*)'\s*\.(tr|trWith|trParams|trCount)\b");
    final missing = <String>{};
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in used.allMatches(f.readAsStringSync())) {
        final key = m[1]!;
        final found = enStrings.containsKey(key) || (m[2] == 'trCount' && enStrings.containsKey('${key}_other'));
        if (!found) missing.add('$key (${f.path})');
      }
    }
    expect(missing, isEmpty);
  });

  test('every text built from a name exists too', () {
    final missing = <String>[];
    void all(String prefix, Iterable<Enum> values, [String suffix = '']) {
      for (final v in values) {
        final key = '$prefix${v.name}$suffix';
        if (!enStrings.containsKey(key) || !arStrings.containsKey(key)) missing.add(key);
      }
    }

    all('capture_status_', CaptureStatus.values);
    all('capture_problem_', TranscriptProblem.values);
    all('priority_', TaskPriority.values);
    all('quadrant_', Quadrant.values);
    all('quadrant_', Quadrant.values, '_hint');
    all('filter_', TaskFilter.values);
    all('sort_', NoteSort.values);
    all('item_', OrganizedKind.values);
    all('ask_', Clarify.values);
    all('plan_', Plan.values);
    all('plan_', Plan.values, '_line');
    all('perk_', Perk.values);
    all('scan_look_', PageLook.values);
    all('widget_kind_', HomeWidgetKind.values);
    all('widget_kind_', HomeWidgetKind.values, '_desc');
    all('widget_design_', WidgetDesign.values);
    all('models_', ModelKind.values);
    all('models_', ModelKind.values, '_desc');
    all('model_tier_', ModelTier.values);
    for (final kind in ModelKind.values) {
      all('model_${kind.name}_', ModelTier.values);
    }
    for (final o in allOptions) {
      all('model_part_', o.parts.map((x) => x.role), '_${o.kind.name}');
    }
    expect(missing, isEmpty);
  });

  test('words in the other script keep their order inside a sentence', () {
    Get.addTranslations(AppTranslations().keys);
    addTearDown(() => Get.locale = null);
    Get.locale = const Locale('en');
    expect(
      'scan_written'.trWith({'quote': 'مراجعة Pull Request رقم 218'}),
      'Written: “\u2068مراجعة Pull Request رقم 218\u2069”',
    );
    expect('scan_written'.trWith({'quote': 'Call Sara'}), 'Written: “Call Sara”');
    Get.locale = const Locale('ar');
    expect('scan_written'.trWith({'quote': 'Pull Request'}), 'مكتوب: «\u2068Pull Request\u2069»');
  });

  test('the app is called نوتة in every language, and nowhere by its earlier name', () {
    for (final (lang, strings) in [('en', enStrings), ('ar', arStrings)]) {
      expect(strings['app_name'], kAppName, reason: lang);
      for (final e in strings.entries) {
        expect(
          RegExp('note ?it!|nauta(?! ?backup)', caseSensitive: false).hasMatch(e.value.replaceAll('.nauta', '')),
          isFalse,
          reason: '$lang ${e.key}',
        );
      }
    }
  });
}
