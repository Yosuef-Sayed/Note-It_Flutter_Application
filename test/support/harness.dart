import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/localization/app_translations.dart';
import 'package:nauta/core/theme/app_colors.dart';
import 'package:nauta/core/theme/app_theme.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/features/ai_assistant/ai_engines.dart';
import 'package:nauta/features/clock/alarm_service.dart';
import 'package:nauta/features/clock/time_services.dart';
import 'package:nauta/features/model_management/model_manager.dart';
import 'package:nauta/features/notifications/notification_service.dart';
import 'package:nauta/features/plans/billing_service.dart';
import 'package:nauta/features/plans/plan_service.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/security/app_lock.dart';
import 'package:nauta/features/scanner/page_reader.dart';
import 'package:nauta/features/shared/stores.dart';
import 'package:nauta/features/synchronization/cloud_api.dart';
import 'package:nauta/features/synchronization/sync_service.dart';
import 'package:nauta/features/voice_recording/capture_pipeline.dart';
import 'package:nauta/features/voice_recording/recorder_service.dart';
import 'package:nauta/routes/app_pages.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'fake_vault.dart';

/// Real repositories on an in-memory database, real screens and strings; no
/// platform plugins. Widget tests exercise the same wiring as the app.
class Harness {
  static Future<Map<String, String>> setUp({CloudApi cloud = const SupabaseApi()}) async {
    Get.testMode = true;
    // Plugins that start listening on their own answer with silence.
    for (final c in [
      'dev.fluttercommunity.plus/connectivity_status',
      'dev.fluttercommunity.plus/connectivity',
      'plugins.flutter.io/quick_actions',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(c),
        (_) async => null,
      );
    }
    PackageInfo.setMockInitialValues(
      appName: 'نوتة',
      packageName: 'com.codejoint.noteit',
      version: '2.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await initializeDateFormatting();
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    // Nothing plugin-backed: screens may look for files.
    final files = FileStorage(root: await Directory.systemTemp.createTemp('noteit_test'));
    final kv = await configureDependencies(
      database: db,
      files: files,
      vault: VaultService(db, files, keys: FakeKeys(), stretch: quick),
      deviceLock: FakeLock(),
    );
    Get.put(TaskStore(), permanent: true);
    Get.put(OrganizationStore(), permanent: true);
    final models = Get.put(ModelManager(), permanent: true);
    Get.put(
      CapturePipeline(transcriber: WhisperTranscriber(models), organizer: LlamaOrganizer(models)),
      permanent: true,
    );
    Get.put<PageReader>(LlamaPageReader(models), permanent: true);
    Get.put(RecorderService(), permanent: true);
    Get.put(PlanService(), permanent: true).apply(kv);
    Get.put(SyncService(api: cloud), permanent: true);
    Get.put(BillingService(), permanent: true);
    Get.put(NotificationService(), permanent: true).permissionGranted.value = true;
    await Get.put(StopwatchService(), permanent: true).restore(kv);
    await Get.put(TimerService(), permanent: true).restore(kv);
    await Get.put(PomodoroService(), permanent: true).restore(kv);
    Get.put(AlarmService(), permanent: true);
    return kv;
  }

  static Future<void> tearDown() async {
    await Get.deleteAll(force: true);
    Get.reset();
    // Not awaited: closing waits on work queued in the test's fake clock,
    // which no longer runs. The database is in memory anyway.
    final db = sl<AppDatabase>();
    await sl.reset(dispose: false);
    unawaited(db.close());
  }

  /// Pumps one screen the way the app hosts it.
  static Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
    Size size = const Size(390, 844),
    double textScale = 1,
    Widget Function(Widget)? wrap,
  }) async {
    // Each screen starts its own navigation stack.
    Get.routing.args = null;
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.build(brightness: brightness, accent: AccentOption.iris, compact: true),
        translations: AppTranslations(),
        locale: locale,
        fallbackLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FlutterQuillLocalizations.delegate,
        ],
        getPages: AppPages.pages,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: wrap == null ? child! : wrap(child!),
        ),
        home: child,
      ),
    );
    await settle(tester);
  }

  /// Lets database streams and short animations finish. (pumpAndSettle never
  /// returns on screens with a live clock or looping animation.)
  static Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Unmounts everything and lets pending debounce timers run out.
  static Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    // Their timers run for as long as the app does.
    await Get.delete<SyncService>(force: true);
    await Get.delete<PlanService>(force: true);
    await Get.delete<VaultService>(force: true);
    await Get.delete<AppLock>(force: true);
  }
}

/// A widget test with the app's data layer around it.
void appTest(String name, Future<void> Function(WidgetTester tester) body, {CloudApi Function()? cloud}) {
  testWidgets(name, (tester) async {
    await tester.runAsync(() => Harness.setUp(cloud: cloud?.call() ?? const SupabaseApi()));
    addTearDown(Harness.tearDown);
    await body(tester);
    expect(tester.takeException(), isNull);
    await Harness.close(tester);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
