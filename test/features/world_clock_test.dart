import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/core/widgets/common.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/features/clock/clock_view.dart';
import 'package:note_it/features/clock/world_cities.dart';
import 'package:note_it/features/notifications/notification_service.dart';
import 'package:timezone/timezone.dart' as tz;

import '../support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late WorldCities cities;
  setUpAll(() async {
    NotificationService.ensureTimeZones();
    cities = await WorldCities.load();
  });
  tearDown(() => Get.locale = null);

  List<String> found(String q, {String lang = 'en', int take = 5}) {
    Get.locale = Locale(lang);
    return cities.search(q).take(take).map((c) => '${c.name}, ${c.country}').toList();
  }

  test('every city has a time zone the app knows and there are no doubles', () {
    expect(cities.all.length, greaterThan(7000));
    for (final z in cities.all.map((c) => c.zone).toSet()) {
      expect(() => tz.getLocation(z), returnsNormally, reason: z);
    }
    for (final lang in ['en', 'ar']) {
      Get.locale = Locale(lang);
      final seen = <String>{};
      final twice = [
        for (final c in cities.all)
          if (!seen.add('${c.name}|${c.country}|${c.zone}')) '${c.name}, ${c.country}',
      ];
      expect(twice, isEmpty, reason: lang);
    }
  });

  test('cities are found by name in either language, whatever the app speaks', () {
    for (final lang in ['en', 'ar']) {
      final cairo = lang == 'ar' ? 'القاهرة, مصر' : 'Cairo, Egypt';
      for (final q in ['Cairo', 'cairo ', 'القاهرة', 'القاهره', 'قاهرة']) {
        expect(found(q, lang: lang).first, cairo, reason: '$q in $lang');
      }
      expect(found('الاسكندرية', lang: lang).first, lang == 'ar' ? 'الإسكندرية, مصر' : 'Alexandria, Egypt');
      expect(found('نيويورك', lang: lang).first, startsWith(lang == 'ar' ? 'نيويورك' : 'New York'));
    }
    expect(found('sao paulo').first, 'São Paulo, Brazil');
    expect(found('Izmir').first, contains('zmir, Türkiye'));
    expect(found('Mumbai'), contains('Mumbai, India'));
    expect(found('Bombay').first, 'Mumbai, India');
    expect(found('Taif').first, contains("Ta'if"));
  });

  test('a country lists its cities, the capital first', () {
    for (final q in ['Egypt', 'مصر']) {
      final l = found(q, take: 200);
      expect(l.first, 'Cairo, Egypt', reason: q);
      expect(l, containsAll(['Alexandria, Egypt', 'Giza, Egypt', 'Aswan, Egypt']), reason: q);
    }
    expect(found('السعودية', lang: 'ar').first, 'الرياض, المملكة العربية السعودية');
    expect(found('USA').first, startsWith('Washington'));
    expect(found('أمريكا', take: 200).any((c) => c.startsWith('Los Angeles')), isTrue);
    expect(found('UK').first, 'London, United Kingdom');
    expect(found('Alexandria Egypt').first, 'Alexandria, Egypt');
    expect(found('zzzz'), isEmpty);
    // Several zones in one country.
    expect(cities.search('usa', limit: 9999).map((c) => c.zone).toSet().length, greaterThan(6));
  });

  test('the clocks go forward and back with the place', () {
    final ny = tz.getLocation(cities.search('New York').first.zone);
    expect(tz.TZDateTime(ny, 2027, 1, 15).timeZoneOffset, const Duration(hours: -5));
    expect(tz.TZDateTime(ny, 2027, 7, 15).timeZoneOffset, const Duration(hours: -4));
    final cairo = tz.getLocation(cities.search('Cairo').first.zone);
    expect(tz.TZDateTime(cairo, 2027, 7, 15).timeZoneOffset, const Duration(hours: 3));
  });

  test('clocks added by earlier versions keep showing their place', () {
    Get.locale = const Locale('en');
    expect(cities.saved('Africa/Cairo')?.name, 'Cairo');
    expect(cities.saved('America/New_York')?.name, startsWith('New York'));
    expect(cities.saved('Asia/Kolkata')?.zone, 'Asia/Kolkata');
    expect(cities.saved('Nowhere/Land'), isNull);
  });

  for (final lang in ['en', 'ar']) {
    appTest('a city can be added, moved and removed ($lang)', (tester) async {
      await Harness.pump(tester, const ClockView(), locale: Locale(lang));
      final list = find.byType(Scrollable).last;
      Future<void> add(String q, String name) async {
        await tester.scrollUntilVisible(find.text('add_city'.tr), 200, scrollable: list);
        await tester.tap(find.text('add_city'.tr));
        await Harness.settle(tester, 20);
        await tester.enterText(find.byType(TextField), q);
        await Harness.settle(tester);
        await tester.tap(find.widgetWithText(ListTile, name).first);
        await Harness.settle(tester, 20);
      }

      final (tokyo, dubai) = lang == 'ar' ? ('طوكيو', 'دبي') : ('Tokyo', 'Dubai');
      await add(lang == 'ar' ? 'Tokyo' : 'طوكيو', tokyo);
      await add('dubai', dubai);
      expect(find.text(tokyo), findsOneWidget);
      expect(find.text(dubai), findsOneWidget);
      await add('dubai', dubai);
      expect(find.text(dubai), findsOneWidget, reason: 'no doubles');
      Toast.hide();
      await Harness.settle(tester);

      await tester.drag(find.text(tokyo), const Offset(500, 0));
      await Harness.settle(tester, 20);
      expect(find.text(tokyo), findsNothing);
      await tester.tap(find.text('undo'.tr));
      await Harness.settle(tester, 20);
      expect(find.text(tokyo), findsOneWidget);
      expect(await sl<AppDatabase>().getKv('clock.zones'), contains('1850147'));
    });
  }

  test('a phone can be set to any place the system knows', () {
    for (final z in ['Asia/Kuwait', 'Asia/Bahrain', 'Africa/Kinshasa', 'Asia/Calcutta', 'Europe/Kiev']) {
      expect(() => tz.getLocation(z), returnsNormally, reason: z);
    }
  });
}
