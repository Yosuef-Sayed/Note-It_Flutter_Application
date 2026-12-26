import 'package:get/get.dart';

import 'strings_ar.dart';
import 'strings_en.dart';

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {'en': enStrings, 'ar': arStrings};
}

extension TrArgs on String {
  /// `'tasks_left'.trArgs({'count': '3'})` → replaces `@count`.
  String trWith(Map<String, Object?> params) {
    var s = tr;
    params.forEach((k, v) => s = s.replaceAll('@$k', '${v ?? ''}'));
    return s;
  }
}

extension TrPlural on String {
  /// Picks `key_one` / `key_two` / `key_few` / `key_many` by the CLDR plural
  /// rules of the current language (Arabic has dual and few/many forms),
  /// falling back to the base key, then fills `@count`.
  String trCount(int n, [Map<String, Object?> extra = const {}]) {
    final ar = Get.locale?.languageCode == 'ar';
    final String form;
    if (ar) {
      final r = n % 100;
      form = n == 1 ? 'one' : (n == 2 ? 'two' : (r >= 3 && r <= 10 ? 'few' : (r >= 11 ? 'many' : 'other')));
    } else {
      form = n == 1 ? 'one' : 'other';
    }
    final table = ar ? arStrings : enStrings;
    final k = '${this}_$form';
    return (table.containsKey(k) ? k : this).trWith({'count': n, ...extra});
  }
}
