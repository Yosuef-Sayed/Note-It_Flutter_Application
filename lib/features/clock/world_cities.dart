import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/utils/text_normalizer.dart';

/// A place of the world clock, with its names in both of the app's languages.
class City {
  const City._(this.id, this._en, this._ar, this.zone, this.isCapital, this._country, this._names, this._words);

  /// GeoNames number; stays the same when the list is updated.
  final String id;
  final String _en, _ar;

  /// Time zone identifier ("Africa/Cairo"). Clock changes come with it.
  final String zone;
  final bool isCapital;
  final Country _country;

  /// Folded names, and every word that finds this place, for searching.
  final List<String> _names;
  final String _words;

  String get name => _ar.isNotEmpty && Get.locale?.languageCode == 'ar' ? _ar : _en;
  String get country => Get.locale?.languageCode == 'ar' ? _country.ar : _country.en;
}

class Country {
  const Country(this.en, this.ar, this._names);
  final String en, ar;
  final List<String> _names;
}

/// About 7,500 cities: every capital and regional capital, every city of
/// 100,000 people or more, and the towns of the Arab countries.
/// (assets/data/cities.tsv, made by tool/make_cities.py)
class WorldCities {
  WorldCities._(this.all) : _byId = {for (final c in all) c.id: c};

  /// Largest first.
  final List<City> all;
  final Map<String, City> _byId;

  static Future<WorldCities>? _loading;
  static Future<WorldCities> load() => _loading ??= () async {
    final text = await rootBundle.loadString('assets/data/cities.tsv', cache: false);
    return WorldCities._(await Isolate.run(() => parse(text)));
  }();

  static List<City> parse(String text) {
    final split = text.indexOf('\n\n');
    final head = text.substring(0, split).split('\n');
    final zones = head.first.split('\t');
    final countries = {
      for (final l in head.skip(1).map((l) => l.split('\t')))
        l[0]: Country(l[1], l[2], [l[1], l[2], ...l[3].split('|')].where((n) => n.isNotEmpty).map(fold).toList()),
    };
    return [
      for (final l in text.substring(split + 2, text.length - 1).split('\n').map((l) => l.split('\t')))
        () {
          final country = countries[l[3]]!;
          final names = [l[1], l[2], ...l[6].split('|')].where((n) => n.isNotEmpty).map(fold).toList();
          final words = [...names, ...country._names].join(' ').split(' ').toSet();
          return City._(
            l[0],
            l[1],
            l[2],
            zones[int.parse(l[4])],
            l[5] == '1',
            country,
            names,
            // Also without the article: "قاهرة" finds "القاهرة".
            ' ${words.expand((w) => [w, if (w.length > 4 && w.startsWith('ال')) w.substring(2)]).join(' ')}',
          );
        }(),
    ];
  }

  /// What a clock was saved as: a city, or a time zone in earlier versions.
  City? saved(String key) {
    if (_byId[key] case final city?) return city;
    final name = fold(key.split('/').last.replaceAll('_', ' '));
    City? largest;
    for (final c in all) {
      if (c.zone != key) continue;
      if (c._names.contains(name)) return c;
      largest ??= c;
    }
    return largest;
  }

  /// Finds cities by their own or their country's name, in either language.
  List<City> search(String query, {int limit = 200}) {
    final q = fold(query);
    if (q.isEmpty) return _capitals();
    final words = q.split(' ');
    final ranked = List.generate(5, (_) => <City>[]);
    for (final c in all) {
      if (!words.every((w) => c._words.contains(' $w'))) continue;
      final rank = c._names.contains(q)
          ? 0
          : c._country._names.contains(q)
          ? (c.isCapital ? 0 : 1)
          : c._names.any((n) => n.startsWith(q) || n.startsWith('ال$q'))
          ? 2
          : c._country._names.any((n) => n.startsWith(q))
          ? (c.isCapital ? 2 : 3)
          : 4;
      ranked[rank].add(c);
    }
    return ranked.expand((r) => r).take(limit).toList();
  }

  /// One city for each country, by the country's name.
  List<City> _capitals() => all.where((c) => c.isCapital).toList()..sort((a, b) => a.country.compareTo(b.country));

  /// Lower case, one form for each letter, no accents or apostrophes.
  static String fold(String s) {
    final b = StringBuffer();
    for (final r in TextNormalizer.normalize(s).runes) {
      if (r >= 0x0300 && r <= 0x036F) continue; // loose accents, as in "İ"
      final c = String.fromCharCode(r);
      final at = _accented.indexOf(c);
      b.write(
        at >= 0
            ? _plain[at]
            : switch (c) {
                "'" || '’' || 'ʼ' || '`' || '.' => '',
                '-' || ',' || '،' || '(' || ')' || '/' => ' ',
                'ß' => 'ss',
                'æ' => 'ae',
                'œ' => 'oe',
                'þ' => 'th',
                _ => c,
              },
      );
    }
    return b.toString().replaceAll(RegExp(' +'), ' ').trim();
  }

  static const _accented = 'àáâãäåāăąçćčďđèéêëēėęěğģìíîïīįıķłļľñńňņòóôõöøōőŕřśşšșťţțùúûüūůűųýÿźżžð';
  static const _plain = 'aaaaaaaaacccddeeeeeeeeggiiiiiiiklllnnnnoooooooorrsssstttuuuuuuuuyyzzzd';
}
