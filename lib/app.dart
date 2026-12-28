import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:get/get.dart';

import 'core/app_name.dart';
import 'bootstrap.dart';
import 'core/localization/app_translations.dart';
import 'core/services/settings_service.dart';
import 'core/theme/app_theme.dart';
import 'features/notifications/notification_service.dart';
import 'features/plans/plan_service.dart';
import 'features/security/app_lock_gate.dart';
import 'features/shared/stores.dart';
import 'features/voice_recording/capture_pipeline.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';

class NautaApp extends StatefulWidget {
  const NautaApp({super.key});
  @override
  State<NautaApp> createState() => _NautaAppState();
}

class _NautaAppState extends State<NautaApp> with WidgetsBindingObserver {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => bootstrapDeferred());
    _lifecycle = AppLifecycleListener(onResume: _onResume, onHide: () => Get.find<NotificationService>().flush());
  }

  /// The device's language changed while the app was open.
  @override
  void didChangeLocales(List<Locale>? locales) {
    final s = Get.find<SettingsService>();
    if (s.localeCode.value == null && Get.locale != s.effectiveLocale) _applyLocale(s.effectiveLocale);
  }

  Future<void> _applyLocale(Locale locale) async {
    await Get.updateLocale(locale);
    refreshShortcuts();
    // Reminders already handed to the system carry text in the old language.
    if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().scheduleRefresh();
  }

  void _onResume() {
    Get.find<TaskStore>().refreshToday();
    final ns = Get.find<NotificationService>();
    ns.refreshPermissionState();
    ns.checkTimezoneChange();
    Get.find<CapturePipeline>().kick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>();
    return Obx(() {
      // Read here (inside Obx) so a change re-runs the builder below; reads
      // inside `builder` itself aren't tracked.
      final appScale = s.appScale.value;
      final reduceMotion = s.reduceMotion.value;
      final accent = Get.find<PlanService>().accent(s.accent.value);
      return GetMaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(brightness: Brightness.light, accent: accent),
        darkTheme: AppTheme.build(brightness: Brightness.dark, accent: accent),
        themeMode: s.themeMode.value,
        translations: AppTranslations(),
        locale: s.effectiveLocale,
        fallbackLocale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FlutterQuillLocalizations.delegate,
        ],
        initialRoute: s.onboardingDone.value ? Routes.home : Routes.onboarding,
        getPages: AppPages.pages,
        navigatorObservers: [_LeaveField()],
        defaultTransition: Transition.native,
        builder: (context, child) {
          // Respect the user's font size but cap extreme scales that would
          // break dense layouts.
          final mq = MediaQuery.of(context);
          // Narrow phones (most Android devices are ~360–412 dp wide) get a
          // slightly tighter type scale so proportions match larger screens.
          final compact = mq.size.shortestSide < 420;
          if (compact) {
            final base = Theme.of(context);
            child = Theme(
              data: AppTheme.build(brightness: base.brightness, accent: accent, compact: true),
              child: child!,
            );
          }
          // App display size multiplies the system text scale; extreme
          // combinations are capped so layouts never break.
          final scale = (mq.textScaler.scale(1) * appScale).clamp(0.85, 1.7);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: mq.disableAnimations || reduceMotion,
            ),
            child: AppLockGate(child: child!),
          );
        },
      );
    });
  }
}

/// Opening another page ends typing on the one below. Otherwise coming back
/// gives the field its focus again and the keyboard jumps up unasked.
class _LeaveField extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && previousRoute != null) FocusManager.instance.primaryFocus?.unfocus();
  }
}
