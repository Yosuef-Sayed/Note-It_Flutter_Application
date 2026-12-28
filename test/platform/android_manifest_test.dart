import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Plugins add permissions and open receivers to the app without asking. These are the ones the app takes back.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  String? tag(String kind, String name) =>
      RegExp('<$kind\\b[^>]*android:name="${RegExp.escape(name)}"[^>]*>').firstMatch(manifest)?.group(0);

  test('other apps cannot ring or silence alarms', () {
    for (final name in [
      'com.gdelataillade.alarm.alarm.AlarmReceiver',
      'com.gdelataillade.alarm.alarm.BootReceiver',
      'com.pravera.flutter_foreground_task.service.RebootReceiver',
    ]) {
      final receiver = tag('receiver', name);
      expect(receiver, isNotNull, reason: name);
      expect(receiver, contains('android:exported="false"'), reason: name);
      expect(receiver, contains('tools:replace="android:exported"'), reason: name);
    }
  });

  test('permissions the app never uses are taken out', () {
    for (final p in [
      'READ_MEDIA_IMAGES',
      'READ_MEDIA_VIDEO',
      'READ_MEDIA_AUDIO',
      'READ_EXTERNAL_STORAGE',
      'ACCESS_NOTIFICATION_POLICY',
      'USE_EXACT_ALARM',
    ]) {
      expect(tag('uses-permission', 'android.permission.$p'), contains('tools:node="remove"'), reason: p);
    }
  });

  test('the phone\'s lock can be asked for', () {
    // Without it Android refuses before showing anything, which looked like
    // "the phone's lock wasn't confirmed".
    final p = tag('uses-permission', 'android.permission.USE_BIOMETRIC');
    expect(p, isNotNull);
    expect(p, isNot(contains('tools:node="remove"')));
  });
}
