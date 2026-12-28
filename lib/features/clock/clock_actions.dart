import 'dart:isolate';
import 'dart:ui';

import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../notifications/notification_service.dart';
import 'alarm_service.dart';
import 'time_services.dart';

/// Buttons on notifications: pause, resume, lap, cancel alarm, and mark a
/// task done or put its reminder off.
///
/// Android delivers them to a background isolate. If the app is running, the
/// tap is handed to it so what's on screen changes too; otherwise the same
/// services are restored from storage and driven headlessly.
abstract final class ClockActions {
  static const _port = 'noteit.clock.actions';
  static ReceivePort? _receive;

  /// Called by the running app.
  static void listen() {
    _receive?.close();
    final r = _receive = ReceivePort();
    IsolateNameServer.removePortNameMapping(_port);
    IsolateNameServer.registerPortWithName(r.sendPort, _port);
    r.listen((m) {
      if (m case [final String action, final String payload, final SendPort reply]) {
        reply.send(true);
        Get.find<NotificationService>().handlePayload(payload, actionId: action);
      }
    });
  }

  static Future<void> fromBackground(String action, String payload) async {
    final app = IsolateNameServer.lookupPortByName(_port);
    if (app != null) {
      final reply = ReceivePort();
      app.send([action, payload, reply.sendPort]);
      // The name can outlive a killed app; only trust an answer.
      final alive = await reply.first
          .timeout(const Duration(milliseconds: 1500), onTimeout: () => false)
          .then((v) => v == true);
      reply.close();
      if (alive) return;
    }
    // No app process: restore just what these buttons need, act, and clean
    // up, so the next tap starts from what is stored, not from a stale copy.
    clockHeadless = true;
    try {
      final kv = await configureDependencies();
      final settings = Get.find<SettingsService>();
      Get
        ..addTranslations(AppTranslations().keys)
        ..locale = settings.effectiveLocale;
      DateFormat.useNativeDigitsByDefaultFor('ar', false);
      await initializeDateFormatting(settings.effectiveLocale.languageCode);
      final ns = await Get.put(NotificationService(), permanent: true).init(background: true);
      await Get.put(AlarmService(), permanent: true).init();
      await Get.put(StopwatchService(), permanent: true).restore(kv);
      await Get.put(TimerService(), permanent: true).restore(kv);
      await Get.put(PomodoroService(), permanent: true).restore(kv);
      await ns.handlePayload(payload, actionId: action);
      // Done or put off: the rest of the schedule follows.
      await ns.rescheduleAll();
    } finally {
      await Get.deleteAll(force: true);
      await sl.reset();
      clockHeadless = false;
    }
  }

  static Future<void> run(String action, {int? alarm}) async {
    final timer = Get.find<TimerService>();
    final watch = Get.find<StopwatchService>();
    final pomo = Get.find<PomodoroService>();
    switch (action) {
      case 'timer_pause':
        await timer.pause();
      case 'timer_resume':
        await timer.resume();
      case 'timer_add':
        await timer.addMinute();
      case 'timer_reset':
        await timer.reset();
      case 'sw_pause':
        await watch.pause();
      case 'sw_resume':
        await watch.start();
      case 'sw_lap':
        await watch.lap();
      case 'sw_reset':
        await watch.reset();
      case 'pomo_pause':
        await pomo.pause();
      case 'pomo_resume':
        await pomo.start();
      case 'pomo_skip':
        await pomo.skip();
      case 'alarm_skip' when alarm != null:
        await Get.find<AlarmService>().skipNext(alarm);
    }
  }
}
