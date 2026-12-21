import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';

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
  final haptics = true.obs;

  /// ISO weekday the calendar week starts on (6 = Saturday, 7 = Sunday, 1 = Monday).
  final weekStart = 6.obs;
  final defaultReminder = RxnInt(0);
  final dailySummary = true.obs;
  final dailySummaryMinute = (8 * 60).obs;

  /// Spoken language hint for transcription: 'auto', 'ar' or 'en'.
  final captureLanguage = 'auto'.obs;
  final whisperModelId = RxnString();
  final llmModelId = RxnString();
  final translatorModelId = RxnString();

  /// Analyze right after transcription instead of waiting for review.
  final autoAnalyze = false.obs;

  static const _k = (
    theme: 'pref.theme',
    accent: 'pref.accent',
    locale: 'pref.locale',
    onboarding: 'pref.onboarding',
    grid: 'pref.grid',
    haptics: 'pref.haptics',
    weekStart: 'pref.weekStart',
    reminder: 'pref.defaultReminder',
    daily: 'pref.dailySummary',
    dailyMinute: 'pref.dailySummaryMinute',
    captureLang: 'pref.captureLanguage',
    whisper: 'pref.whisperModel',
    llm: 'pref.llmModel',
    translator: 'pref.translatorModel',
    autoAnalyze: 'pref.autoAnalyze',
  );

  Future<SettingsService> load() async {
    final rows = await _db.select(_db.keyValues).get();
    final m = {for (final r in rows) r.key: r.value};
    themeMode.value = ThemeMode.values.firstWhere((t) => t.name == m[_k.theme], orElse: () => ThemeMode.system);
    accent.value = AccentOption.fromName(m[_k.accent]);
    localeCode.value = m[_k.locale];
    onboardingDone.value = m[_k.onboarding] == 'true';
    notesGrid.value = m[_k.grid] != 'false';
    haptics.value = m[_k.haptics] != 'false';
    weekStart.value = int.tryParse(m[_k.weekStart] ?? '') ?? _defaultWeekStart();
    defaultReminder.value = m.containsKey(_k.reminder) ? int.tryParse(m[_k.reminder]!) : 0;
    dailySummary.value = m[_k.daily] != 'false';
    dailySummaryMinute.value = int.tryParse(m[_k.dailyMinute] ?? '') ?? 8 * 60;
    captureLanguage.value = m[_k.captureLang] ?? 'auto';
    whisperModelId.value = m[_k.whisper];
    llmModelId.value = m[_k.llm];
    translatorModelId.value = m[_k.translator];
    autoAnalyze.value = m[_k.autoAnalyze] == 'true';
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

  Locale get effectiveLocale {
    final code = localeCode.value ?? PlatformDispatcher.instance.locale.languageCode;
    return Locale(code == 'ar' ? 'ar' : 'en');
  }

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

  Future<void> setWhisperModel(String? id) async {
    whisperModelId.value = id;
    await _set(_k.whisper, id);
  }

  Future<void> setLlmModel(String? id) async {
    llmModelId.value = id;
    await _set(_k.llm, id);
  }

  Future<void> setAutoAnalyze(bool v) async {
    autoAnalyze.value = v;
    await _set(_k.autoAnalyze, '$v');
  }

  Future<void> setTranslatorModel(String? id) async {
    translatorModelId.value = id;
    await _set(_k.translator, id);
  }
}
