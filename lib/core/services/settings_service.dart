import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import 'notify_kind.dart';

/// User preferences, persisted in the local key/value table and exposed as
/// reactive values. Loaded once at startup so the first frame is themed.
class SettingsService extends GetxService {
  SettingsService(this._db);
  final AppDatabase _db;

  final themeMode = ThemeMode.system.obs;
  final accent = AccentOption.iris.obs;

  /// null = follow the system language.
  final localeCode = RxnString();
  final onboardingDone = false.obs;
  final notesGrid = true.obs;

  /// Card edge for notes that have none of their own ([CardStyle] name).
  final cardStyle = RxnString();

  /// Look of the home-screen widgets, and whether they name the tasks.
  final widgetDesign = RxnString();
  final widgetTitles = true.obs;

  /// How notes are ordered; dragging a note switches to 'custom'.
  final notesSort = 'updated'.obs;
  final haptics = true.obs;

  /// ISO weekday the calendar week starts on (6 = Saturday, 7 = Sunday, 1 = Monday).
  final weekStart = 6.obs;
  final defaultReminder = RxnInt(0);
  final dailySummary = true.obs;
  final dailySummaryMinute = (8 * 60).obs;

  /// Spoken language hint for transcription: 'auto', 'ar' or 'en'.
  final captureLanguage = 'auto'.obs;

  /// Chosen AI option for each feature ('speech', 'organizer', 'scanner').
  final modelOptions = <String, String>{}.obs;

  /// Analyze right after transcription instead of waiting for review.
  final autoAnalyze = false.obs;

  /// Whole-app display size (multiplies the system text scale).
  final appScale = 1.0.obs;

  /// Default editor font size for notes (each note may override it).
  final editorFontSize = 16.0.obs;
  final codeFontSize = 14.0.obs;
  final notebookLines = false.obs;

  /// 'normal' | 'important'. Whether anything vibrates at all is [haptics].
  final vibration = 'normal'.obs;
  final reduceMotion = false.obs;
  final tourDone = false.obs;

  // Pomodoro (minutes / count)
  /// Heads-up for timed or important tasks that have no reminder set.
  final autoReminders = true.obs;
  final flashcardReminder = true.obs;

  /// Kinds of notification switched off, and sounds that aren't the default,
  /// by [NotifyKind] name.
  final notifyOff = <String>{}.obs;
  final notifySounds = <String, String>{}.obs;

  /// Alarm tone the timer rings with.
  final timerSound = 'chime'.obs;
  final flashcardReminderMinute = (19 * 60).obs;
  final pomoFocus = 25.obs;
  final pomoShort = 5.obs;
  final pomoLong = 15.obs;
  final pomoLongEvery = 4.obs;

  static const _k = (
    theme: 'pref.theme',
    accent: 'pref.accent',
    locale: 'pref.locale',
    onboarding: 'pref.onboarding',
    grid: 'pref.grid',
    cardStyle: 'pref.cardStyle',
    widgetDesign: 'pref.widgetDesign',
    widgetTitles: 'pref.widgetTitles',
    sort: 'pref.notesSort',
    haptics: 'pref.haptics',
    weekStart: 'pref.weekStart',
    reminder: 'pref.defaultReminder',
    daily: 'pref.dailySummary',
    dailyMinute: 'pref.dailySummaryMinute',
    captureLang: 'pref.captureLanguage',
    whisper: 'pref.whisperModel',
    llm: 'pref.llmModel',
    scanner: 'pref.scannerModel',
    autoAnalyze: 'pref.autoAnalyze',
    appScale: 'pref.appScale',
    editorFont: 'pref.editorFont',
    codeFont: 'pref.codeFont',
    notebook: 'pref.notebookLines',
    vibration: 'pref.vibration',
    reduceMotion: 'pref.reduceMotion',
    tour: 'pref.tourDone',
    pomo: 'pref.pomodoro',
    autoReminders: 'pref.autoReminders',
    flash: 'pref.flashcardReminder',
    notifyOff: 'pref.notifyOff',
    notifySounds: 'pref.notifySounds',
    timerSound: 'pref.timerSound',
    flashMinute: 'pref.flashcardReminderMinute',
  );

  Future<SettingsService> load() async => apply(await _db.allKv());

  /// Applies stored values from one key-value snapshot (read once at start).
  SettingsService apply(Map<String, String> m) {
    themeMode.value = ThemeMode.values.firstWhere((t) => t.name == m[_k.theme], orElse: () => ThemeMode.system);
    accent.value = AccentOption.fromName(m[_k.accent]);
    localeCode.value = m[_k.locale];
    onboardingDone.value = m[_k.onboarding] == 'true';
    notesGrid.value = m[_k.grid] != 'false';
    cardStyle.value = m[_k.cardStyle];
    widgetDesign.value = m[_k.widgetDesign];
    widgetTitles.value = m[_k.widgetTitles] != 'false';
    notesSort.value = m[_k.sort] ?? 'updated';
    haptics.value = m[_k.haptics] != 'false';
    weekStart.value = int.tryParse(m[_k.weekStart] ?? '') ?? _defaultWeekStart();
    defaultReminder.value = m.containsKey(_k.reminder) ? int.tryParse(m[_k.reminder]!) : 0;
    dailySummary.value = m[_k.daily] != 'false';
    dailySummaryMinute.value = int.tryParse(m[_k.dailyMinute] ?? '') ?? 8 * 60;
    captureLanguage.value = m[_k.captureLang] ?? 'auto';
    modelOptions.value = {
      for (final MapEntry(:key, value: stored) in _modelKeys.entries)
        if (m[stored] case final id?) key: id,
    };
    autoAnalyze.value = m[_k.autoAnalyze] == 'true';
    appScale.value = (double.tryParse(m[_k.appScale] ?? '') ?? 1.0).clamp(0.85, 1.3);
    editorFontSize.value = (double.tryParse(m[_k.editorFont] ?? '') ?? 16).clamp(12, 30);
    codeFontSize.value = (double.tryParse(m[_k.codeFont] ?? '') ?? 14).clamp(10, 26);
    notebookLines.value = m[_k.notebook] == 'true';
    vibration.value = m[_k.vibration] == 'important' ? 'important' : 'normal';
    // Earlier versions offered "off" here as well as the switch.
    if (m[_k.vibration] == 'off') {
      unawaited(setVibration('normal'));
      unawaited(setHaptics(false));
    }
    reduceMotion.value = m[_k.reduceMotion] == 'true';
    tourDone.value = m[_k.tour] == 'true';
    autoReminders.value = m[_k.autoReminders] != 'false';
    flashcardReminder.value = m[_k.flash] != 'false';
    notifyOff.assignAll((m[_k.notifyOff] ?? '').split(',').where((k) => k.isNotEmpty));
    notifySounds.value = {
      for (final pair in (m[_k.notifySounds] ?? '').split(',').map((p) => p.split(':')))
        if (pair.length == 2 && NotifySound.all.contains(pair[1])) pair[0]: pair[1],
    };
    timerSound.value = m[_k.timerSound] ?? 'chime';
    flashcardReminderMinute.value = (int.tryParse(m[_k.flashMinute] ?? '') ?? 19 * 60).clamp(0, 1439);
    final pomo = (m[_k.pomo] ?? '').split(',').map(int.tryParse).toList();
    if (pomo.length == 4 && pomo.every((x) => x != null && x > 0 && x <= 180)) {
      pomoFocus.value = pomo[0]!;
      pomoShort.value = pomo[1]!;
      pomoLong.value = pomo[2]!;
      pomoLongEvery.value = pomo[3]!.clamp(2, 12);
    }
    return this;
  }

  int _defaultWeekStart() {
    final region = PlatformDispatcher.instance.locale.countryCode;
    const saturdayStart = {'EG', 'SA', 'AE', 'KW', 'QA', 'BH', 'OM', 'JO', 'IQ', 'SY', 'LY', 'DZ', 'SD'};
    const sundayStart = {'US', 'CA', 'JP', 'IL', 'BR', 'MX', 'PH'};
    if (saturdayStart.contains(region)) return 6;
    if (sundayStart.contains(region)) return 7;
    return 1;
  }

  Locale get effectiveLocale => Locale(localeCode.value ?? deviceLanguage(PlatformDispatcher.instance.locales));

  /// The first of the device's languages the app speaks: someone whose phone
  /// is in French, then Arabic, reads Arabic.
  static String deviceLanguage(List<Locale> preferred) =>
      preferred.map((l) => l.languageCode).firstWhere((c) => c == 'ar' || c == 'en', orElse: () => 'en');

  Future<void> _set(String key, String? value) => value == null ? _db.deleteKv(key) : _db.setKv(key, value);

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode.value = m;
    Get.changeThemeMode(m);
    await _set(_k.theme, m.name);
  }

  Future<void> setAccent(AccentOption a) async {
    accent.value = a;
    await _set(_k.accent, a.name);
  }

  Future<void> setLocale(String? code) async {
    localeCode.value = code;
    await Get.updateLocale(effectiveLocale);
    await _set(_k.locale, code);
  }

  Future<void> completeOnboarding() async {
    onboardingDone.value = true;
    await _set(_k.onboarding, 'true');
  }

  Future<void> setNotesGrid(bool v) async {
    notesGrid.value = v;
    await _set(_k.grid, '$v');
  }

  Future<void> setCardStyle(String? v) async {
    cardStyle.value = v;
    await _set(_k.cardStyle, v);
  }

  Future<void> setWidgetDesign(String v) async {
    widgetDesign.value = v;
    await _set(_k.widgetDesign, v);
  }

  Future<void> setWidgetTitles(bool v) async {
    widgetTitles.value = v;
    await _set(_k.widgetTitles, '$v');
  }

  Future<void> setNotesSort(String v) async {
    notesSort.value = v;
    await _set(_k.sort, v);
  }

  Future<void> setHaptics(bool v) async {
    haptics.value = v;
    await _set(_k.haptics, '$v');
  }

  Future<void> setWeekStart(int v) async {
    weekStart.value = v;
    await _set(_k.weekStart, '$v');
  }

  Future<void> setDefaultReminder(int? minutes) async {
    defaultReminder.value = minutes;
    await _set(_k.reminder, minutes?.toString() ?? 'none');
  }

  Future<void> setDailySummary(bool on, {int? minute}) async {
    dailySummary.value = on;
    if (minute != null) dailySummaryMinute.value = minute;
    await _set(_k.daily, '$on');
    await _set(_k.dailyMinute, '${dailySummaryMinute.value}');
  }

  Future<void> setCaptureLanguage(String v) async {
    captureLanguage.value = v;
    await _set(_k.captureLang, v);
  }

  static final _modelKeys = {'speech': _k.whisper, 'organizer': _k.llm, 'scanner': _k.scanner};

  Future<void> setModelOption(String feature, String? id) async {
    id == null ? modelOptions.remove(feature) : modelOptions[feature] = id;
    await _set(_modelKeys[feature]!, id);
  }

  Future<void> setAppScale(double v) async {
    appScale.value = v.clamp(0.85, 1.3);
    await _set(_k.appScale, appScale.value.toStringAsFixed(2));
  }

  Future<void> setEditorFontSize(double v) async {
    editorFontSize.value = v.clamp(12, 30);
    await _set(_k.editorFont, '${editorFontSize.value}');
  }

  Future<void> setCodeFontSize(double v) async {
    codeFontSize.value = v.clamp(10, 26);
    await _set(_k.codeFont, '${codeFontSize.value}');
  }

  Future<void> setNotebookLines(bool v) async {
    notebookLines.value = v;
    await _set(_k.notebook, '$v');
  }

  Future<void> setVibration(String v) async {
    vibration.value = v;
    await _set(_k.vibration, v);
  }

  Future<void> setReduceMotion(bool v) async {
    reduceMotion.value = v;
    await _set(_k.reduceMotion, '$v');
  }

  Future<void> setTourDone(bool v) async {
    tourDone.value = v;
    await _set(_k.tour, '$v');
  }

  bool notifies(NotifyKind k) => switch (k) {
    NotifyKind.summary => dailySummary.value,
    NotifyKind.cards => flashcardReminder.value,
    // A timer that ends without a word would be no timer.
    NotifyKind.focus => true,
    _ => !notifyOff.contains(k.name),
  };

  Future<void> setNotifies(NotifyKind k, bool on) async {
    switch (k) {
      case NotifyKind.summary:
        await setDailySummary(on);
      case NotifyKind.cards:
        await setFlashcardReminder(enabled: on);
      default:
        on ? notifyOff.remove(k.name) : notifyOff.add(k.name);
        await _set(_k.notifyOff, notifyOff.join(','));
    }
  }

  String soundOf(NotifyKind k) => notifySounds[k.name] ?? k.defaultSound;

  Future<void> setSound(NotifyKind k, String sound) async {
    notifySounds[k.name] = sound;
    await _set(_k.notifySounds, notifySounds.entries.map((e) => '${e.key}:${e.value}').join(','));
  }

  Future<void> setTimerSound(String v) async {
    timerSound.value = v;
    await _set(_k.timerSound, v);
  }

  Future<void> setAutoReminders(bool v) async {
    autoReminders.value = v;
    await _set(_k.autoReminders, '$v');
  }

  Future<void> setFlashcardReminder({bool? enabled, int? minute}) async {
    if (enabled != null) {
      flashcardReminder.value = enabled;
      await _set(_k.flash, '$enabled');
    }
    if (minute != null) {
      flashcardReminderMinute.value = minute;
      await _set(_k.flashMinute, '$minute');
    }
  }

  Future<void> setPomodoro({int? focus, int? short, int? long, int? every}) async {
    if (focus != null) pomoFocus.value = focus.clamp(5, 120);
    if (short != null) pomoShort.value = short.clamp(1, 60);
    if (long != null) pomoLong.value = long.clamp(1, 90);
    if (every != null) pomoLongEvery.value = every.clamp(2, 12);
    await _set(_k.pomo, '${pomoFocus.value},${pomoShort.value},${pomoLong.value},${pomoLongEvery.value}');
  }

  Future<void> setAutoAnalyze(bool v) async {
    autoAnalyze.value = v;
    await _set(_k.autoAnalyze, '$v');
  }
}
