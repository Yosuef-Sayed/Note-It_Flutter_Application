import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/services/settings_service.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../routes/app_routes.dart';
import '../clock/time_services.dart';
import '../plans/plan.dart';
import '../plans/plan_service.dart';
import '../shared/stores.dart';
import '../shell/home_shell.dart';
import '../tasks/tasks_view.dart';
import 'widget_data.dart';
import 'widget_design.dart';

/// The widgets a home screen can hold. The names are those of the native
/// widgets.
enum HomeWidgetKind {
  today,
  upcoming,
  capture,
  progress,
  day(Perk.widgetPro);

  const HomeWidgetKind([this.perk]);
  final Perk? perk;
}

/// Keeps the home-screen widgets up to date: writes what they show whenever
/// it changes, and follows taps on them.
class HomeWidgetService extends GetxService {
  /// Made on first use: its settings screen may open before the app has got
  /// round to it.
  static HomeWidgetService get to => Get.put(HomeWidgetService(), permanent: true);
  static const _channel = MethodChannel('noteit/widgets');

  final _settings = Get.find<SettingsService>();
  final _plans = Get.find<PlanService>();
  final _store = Get.find<TaskStore>();
  final _folders = Get.find<OrganizationStore>();

  final _workers = <Worker>[];
  StreamSubscription<List<PomodoroDay>>? _focusSub;
  Map<LocalDate, int> _focus = const {};
  Timer? _soon;
  String? _last;

  /// The design in use: the chosen one, if the plan has it.
  WidgetDesign get design {
    final d = WidgetDesign.parse(_settings.widgetDesign.value);
    return d.perk == null || _plans.can(d.perk!) ? d : WidgetDesign.paper;
  }

  Future<void> init() async {
    void later(Object? _) => _publishSoon();
    _workers.addAll([
      ever(_store.tasks, later),
      ever(_store.completionKeys, later),
      ever(_store.today, later),
      ever(_folders.folders, later),
      ever(_plans.plan, later),
      ever(_settings.accent, later),
      ever(_settings.localeCode, later),
      ever(_settings.widgetDesign, later),
      ever(_settings.widgetTitles, later),
    ]);
    _focusSub = Get.find<PomodoroService>().watchDays().listen((days) {
      _focus = {for (final d in days) LocalDate.fromDateTime(d.day): d.focusMinutes};
      _publishSoon();
    });
    _publishSoon();
  }

  /// A few changes in a row (a sync, dragging a list) make one update.
  void _publishSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 1500), publish);
  }

  Map<String, Object?> data() {
    final accent = _plans.accent(_settings.accent.value);
    return WidgetData.build(
      tasks: _store.tasks,
      completionKeys: _store.completionKeys,
      today: _store.today.value,
      light: design.palette(accent, dark: false),
      dark: design.palette(accent, dark: true),
      rtl: _settings.effectiveLocale.languageCode == 'ar',
      showTitles: _settings.widgetTitles.value,
      pro: _plans.can(Perk.widgetPro),
      privateFolders: {
        for (final f in _folders.folders)
          if (f.lock != LockLevel.open) f.id,
      },
      focusMinutes: _focus,
    );
  }

  Future<void> publish() async {
    _soon?.cancel();
    if (!_store.loaded.value) return _publishSoon();
    final json = jsonEncode(data());
    if (json == _last) return;
    try {
      await _channel.invokeMethod<void>('publish', json);
      _last = json;
    } on MissingPluginException {
      // A platform without widgets.
    }
  }

  /// Whether the launcher can be asked to add a widget (Android).
  Future<bool> canPin() async {
    try {
      return await _channel.invokeMethod<bool>('canPin') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> pin(HomeWidgetKind kind) async {
    await publish();
    await _channel.invokeMethod<void>('pin', kind.name);
  }

  /// Follows a tap on a widget. [link] comes from outside the app, so only
  /// what is listed here does anything, and all of it just opens a screen.
  static Future<void> open(String link) async {
    // Nothing to open before the first-run choices are made.
    if (!Get.find<SettingsService>().onboardingDone.value) return;
    void tab(int i) {
      Get.until((r) => r.isFirst || r.settings.name == Routes.home);
      Get.find<ShellController>().go(i);
    }

    switch (link.split('/')) {
      case ['today']:
        tab(0);
      case ['calendar']:
        tab(3);
      case ['note']:
        unawaited(Get.toNamed(Routes.note));
      case ['scan']:
        unawaited(Get.toNamed(Routes.scan));
      case ['capture'] when Get.currentRoute != Routes.capture:
        unawaited(Get.toNamed(Routes.capture, arguments: {'autostart': true}));
      case ['task']:
        unawaited(QuickAddTask.show());
      case ['task', final id]:
        // The list may not be loaded yet when the app has just started.
        if (await sl<TaskRepository>().getTask(id) == null) return tab(0);
        unawaited(Get.toNamed(Routes.task, arguments: id));
      case ['plans']:
        unawaited(Get.toNamed(Routes.purchase));
    }
  }

  @override
  void onClose() {
    _soon?.cancel();
    _focusSub?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    super.onClose();
  }
}
