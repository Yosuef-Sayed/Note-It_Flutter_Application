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
