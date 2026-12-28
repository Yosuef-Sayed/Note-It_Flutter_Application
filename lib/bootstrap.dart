import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:quick_actions/quick_actions.dart';

import 'core/di/injector.dart';
import 'core/services/file_storage.dart';
import 'data/repositories/empty_items.dart';
import 'features/scanner/page_reader.dart';
import 'features/ai_assistant/ai_engines.dart';
import 'features/clock/alarm_service.dart';
import 'features/clock/clock_actions.dart';
import 'features/clock/time_services.dart';
import 'features/home_widgets/home_widget_service.dart';
import 'features/model_management/model_catalog.dart';
import 'features/model_management/model_manager.dart';
import 'features/notifications/notification_service.dart';
import 'features/plans/billing_service.dart';
import 'features/plans/plan_service.dart';
import 'features/privacy/vault_service.dart';
import 'features/security/app_lock.dart';
import 'features/shared/stores.dart';
import 'features/synchronization/sync_service.dart';
import 'features/voice_recording/capture_pipeline.dart';
import 'features/voice_recording/recorder_service.dart';
import 'routes/app_routes.dart';

/// Startup in three phases:
///  1. [bootstrap] - only what the first frame needs: open the database and
///     read the settings snapshot in one query. No plugin calls.
///  2. [bootstrapDeferred] - right after the first frame: notification taps,
///     shortcuts and a ringing alarm, which the user is waiting on.
///  3. [_bootstrapIdle] - once the UI has settled: downloads, sync, billing,
///     reminder rebuild. AI models are never loaded at startup.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never print user content in release logs.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};
  // One numeral system everywhere: dates used Arabic-Indic digits while
  // counts and times used Western ones on the same screen.
  DateFormat.useNativeDigitsByDefaultFor('ar', false);

  LicenseRegistry.addLicense(
    () => Stream.value(
      const LicenseEntryWithLineBreaks(
        ['GeoNames'],
        'City names, countries and time zones of the world clock come from GeoNames '
        '(https://www.geonames.org), licensed under the Creative Commons Attribution 4.0 '
        'License (https://creativecommons.org/licenses/by/4.0/). Shortened, sorted and '
        'with some Arabic names added.',
      ),
    ),
  );

  final kv = await configureDependencies();
  // Readable copies of locked files, if the app was killed while open.
  unawaited(VaultService.to.clearOpened());

  Get.put(TaskStore(), permanent: true);
  Get.put(OrganizationStore(), permanent: true);

  final models = Get.put(ModelManager(), permanent: true);
  final organizer = Get.put(LlamaOrganizer(models), permanent: true);
  Get.put(CapturePipeline(transcriber: WhisperTranscriber(models), organizer: organizer), permanent: true);
  Get.put<PageReader>(LlamaPageReader(models), permanent: true);
  final recorder = Get.put(RecorderService(), permanent: true);
  Get.put(PlanService(), permanent: true).apply(kv);
  Get.put(SyncService(), permanent: true);
  Get.put(BillingService(), permanent: true);
  Get.put(NotificationService(), permanent: true);
  // Clock tools restore their state before the first frame so a running
  // timer / Pomodoro shows the right time immediately.
  final stopwatch = Get.put(StopwatchService(), permanent: true);
  final timer = Get.put(TimerService(), permanent: true);
  final pomodoro = Get.put(PomodoroService(), permanent: true);
  await _guard(() => stopwatch.restore(kv));
  await _guard(() => timer.restore(kv));
  await _guard(() => pomodoro.restore(kv));
  Get.put(AlarmService(), permanent: true);
  AppLock.to.busy.addAll([
    () => recorder.isActive,
    () => const {Routes.pomodoro, Routes.clock, Routes.alarmRing}.contains(Get.currentRoute),
  ]);
}

/// Phase two, called after the first frame.
Future<void> bootstrapDeferred() async {
  final ns = Get.find<NotificationService>();
  await _guard(AppLock.to.begin);
  await _guard(ns.init);
  _setupShortcuts();
  await _guard(_setupLaunchActions);

  ClockActions.listen();
  final alarms = Get.find<AlarmService>();
  alarms.onRing = (_) {
    if (Get.currentRoute != Routes.alarmRing) Get.toNamed(Routes.alarmRing);
  };
  await _guard(alarms.init);
  if (alarms.ringing.value != null && Get.currentRoute != Routes.alarmRing) {
    unawaited(Get.toNamed(Routes.alarmRing));
  }
  // Pinned timer / stopwatch notifications disappear on reboot; restore them.
  await _guard(Get.find<TimerService>().refreshOngoing);
  await _guard(Get.find<StopwatchService>().refreshOngoing);
  await _guard(Get.find<PomodoroService>().refreshOngoing);
  final payload = ns.launchPayload;
  if (payload != null) {
    ns.launchPayload = null;
    // Not awaited: a pushed route's future completes only when it's popped.
    unawaited(ns.handlePayload(payload));
  }
  Timer(const Duration(milliseconds: 1200), _bootstrapIdle);
}

/// Phase three: background subsystems, one after another so they never
/// compete with the user's first interactions.
Future<void> _bootstrapIdle() async {
  final models = Get.find<ModelManager>();
  final pipeline = Get.find<CapturePipeline>();
  models.onInstalled = (option) async {
    // Recordings that waited for it go first.
    await pipeline.resumeWaiting();
    if (option.kind == ModelKind.organizer) await Get.find<LlamaOrganizer>().warmUp();
  };
  await _guard(models.init);
  await _guard(Get.find<RecorderService>().init);
  await _guard(() => EmptyItems(sl(), sl(), sl(), sl()).sweep());
  await _guard(sl<FileStorage>().clearOldExports);
  await _guard(Get.find<NotificationService>().installSounds);
  await _guard(Get.find<NotificationService>().rescheduleAll);
  Get.find<NotificationService>().follow();
  await _guard(HomeWidgetService.to.init);
  await _guard(Get.find<SyncService>().init);
  await _guard(Get.find<BillingService>().init);
  unawaited(pipeline.kick());
}

Future<void> _guard(FutureOr<Object?> Function() f) async {
  try {
    await f();
  } catch (e) {
    // One failing subsystem (e.g. no network for the downloader) must not
    // block the rest of the app.
    if (kDebugMode) debugPrint('init failed: $e');
  }
}

/// Actions from outside the app: the Quick Settings tile, home-screen widgets,
/// and App Intents on iOS.
Future<void> _setupLaunchActions() async {
  const channel = MethodChannel('nauta/launch');
  void handle(Object? action) {
    // Nothing starts behind the lock, least of all a recording.
    if (action is String) AppLock.to.whenOpen(() => unawaited(HomeWidgetService.open(action)));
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
  actions.initialize(
    (type) => AppLock.to.whenOpen(() {
      switch (type) {
        case 'capture':
          Get.toNamed(Routes.capture, arguments: {'autostart': true});
        case 'note':
          Get.toNamed(Routes.note);
        case 'search':
          Get.toNamed(Routes.search);
      }
    }),
  );
  refreshShortcuts();
}

/// Launcher shortcut names, in the app's language.
void refreshShortcuts() {
  const QuickActions().setShortcutItems([
    ShortcutItem(type: 'capture', localizedTitle: 'nav_capture'.tr, icon: 'ic_shortcut_mic'),
    ShortcutItem(type: 'note', localizedTitle: 'new_note'.tr, icon: 'ic_shortcut_note'),
    ShortcutItem(type: 'search', localizedTitle: 'search'.tr, icon: 'ic_shortcut_search'),
  ]);
}
