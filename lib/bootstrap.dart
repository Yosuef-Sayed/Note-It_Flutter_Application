import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:quick_actions/quick_actions.dart';

import 'core/di/injector.dart';
import 'core/widgets/common.dart';
import 'features/ai_assistant/ai_engines.dart';
import 'features/ai_assistant/translation.dart';
import 'features/clock/alarm_service.dart';
import 'features/clock/time_services.dart';
import 'features/model_management/model_manager.dart';
import 'features/notifications/notification_service.dart';
import 'features/purchases/media_sync_view.dart';
import 'features/shared/stores.dart';
import 'features/synchronization/sync_service.dart';
import 'features/voice_recording/capture_pipeline.dart';
import 'features/voice_recording/recorder_service.dart';
import 'routes/app_routes.dart';

/// Startup in two phases: what the first frame needs (database, settings,
/// stores, notification routing) is awaited; everything else initializes
/// right after, without delaying the UI.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never print user content in release logs.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};

  await configureDependencies();
  await initializeDateFormatting();

  Get.put(TaskStore(), permanent: true);
  Get.put(OrganizationStore(), permanent: true);

  final models = Get.put(ModelManager(), permanent: true);
  Get.put(
    CapturePipeline(
      transcriber: WhisperTranscriber(models),
      organizer: LlamaOrganizer(models),
      translator: HalaTranslator(models),
    ),
    permanent: true,
  );
  Get.put(RecorderService(), permanent: true);
  Get.put(SyncService(), permanent: true);
  Get.put(EntitlementService(), permanent: true);
  await Get.put(NotificationService(), permanent: true).init();
  // Clock tools restore their state before the first frame so a running
  // timer / Pomodoro shows the right time immediately.
  await Get.put(StopwatchService(), permanent: true).init();
  await Get.put(TimerService(), permanent: true).init();
  await Get.put(PomodoroService(), permanent: true).init();
  Get.put(AlarmService(), permanent: true);
}

/// Phase two, called after the first frame.
Future<void> bootstrapDeferred() async {
  final models = Get.find<ModelManager>();
  final pipeline = Get.find<CapturePipeline>();
  models.onInstalled = (_) => pipeline.resumeWaiting();
  await _guard(models.init);
  await _guard(Get.find<RecorderService>().init);
  await _guard(Get.find<SyncService>().init);
  await _guard(Get.find<EntitlementService>().init);
  Toast.bottomClearance = () => Get.currentRoute == Routes.home ? 88 : 0;
  final alarms = Get.find<AlarmService>();
  alarms.onRing = (_) {
    if (Get.currentRoute != Routes.alarmRing) Get.toNamed(Routes.alarmRing);
  };
  await _guard(alarms.init);
  if (alarms.ringing.value != null && Get.currentRoute != Routes.alarmRing) {
    unawaited(Get.toNamed(Routes.alarmRing));
  }
  unawaited(pipeline.kick());
  unawaited(Get.find<NotificationService>().rescheduleAll());
  _setupShortcuts();
  await _setupLaunchActions();

  final ns = Get.find<NotificationService>();
  final payload = ns.launchPayload;
  if (payload != null) {
    ns.launchPayload = null;
    await ns.handlePayload(payload);
  }
}

Future<void> _guard(Future<Object?> Function() f) async {
  try {
    await f();
  } catch (e) {
    // One failing subsystem (e.g. no network for the downloader) must not
    // block the rest of the app.
    if (kDebugMode) debugPrint('init failed: $e');
  }
}

/// Actions from OS entry points (Android Quick Settings tile; iOS App
/// Intents / Shortcuts deliver the same action via the `noteit://` scheme).
Future<void> _setupLaunchActions() async {
  const channel = MethodChannel('noteit/launch');
  void handle(Object? action) {
    if (action == 'capture' && Get.currentRoute != Routes.capture) {
      Get.toNamed(Routes.capture, arguments: {'autostart': true});
    }
  }

  channel.setMethodCallHandler((call) async {
    if (call.method == 'launchAction') handle(call.arguments);
  });
  try {
    handle(await channel.invokeMethod<String>('consumeLaunchAction'));
  } on MissingPluginException {
    // iOS / tests: not implemented natively.
  }
}

void _setupShortcuts() {
  const actions = QuickActions();
  actions.initialize((type) {
    switch (type) {
      case 'capture':
        Get.toNamed(Routes.capture, arguments: {'autostart': true});
      case 'note':
        Get.toNamed(Routes.note);
      case 'search':
        Get.toNamed(Routes.search);
    }
  });
  actions.setShortcutItems([
    ShortcutItem(type: 'capture', localizedTitle: 'nav_capture'.tr, icon: 'ic_shortcut_mic'),
    ShortcutItem(type: 'note', localizedTitle: 'new_note'.tr, icon: 'ic_shortcut_note'),
    ShortcutItem(type: 'search', localizedTitle: 'search'.tr, icon: 'ic_shortcut_search'),
  ]);
}
