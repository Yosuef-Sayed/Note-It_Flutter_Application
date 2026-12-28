import 'dart:io';

import 'package:flutter/services.dart';

/// Android special access that plugins don't cover: full-screen alarms
/// (Android 14+) and battery restrictions. Everything degrades to "allowed"
/// where the concept doesn't exist.
abstract final class SystemAccess {
  static const _channel = MethodChannel('noteit/system');

  static Future<bool> _ask(String method, [Object? arguments]) async {
    if (!Platform.isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>(method, arguments) ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  static Future<bool> canShowFullScreen() => _ask('canShowFullScreen');
  static Future<bool> isBatteryUnrestricted() => _ask('isBatteryUnrestricted');
  static Future<void> openFullScreenSettings() => _ask('openFullScreenSettings');
  static Future<void> openBatterySettings() => _ask('openBatterySettings');

  /// The phone's page for the app's notifications, or for one kind of them.
  static Future<void> openNotificationSettings({String? channel}) => _ask('openNotificationSettings', channel);
}
