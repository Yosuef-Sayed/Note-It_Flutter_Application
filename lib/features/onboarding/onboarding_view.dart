import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../synchronization/sync_service.dart';
import 'brand_mark.dart';
import 'product_tour.dart';

/// Three short screens: language → appearance (with live preview) →
/// account (always optional). Every choice applies immediately; the whole
/// flow can be skipped.
class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});
  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  final _pager = PageController();
  int _page = 0;
  SettingsService get _s => Get.find<SettingsService>();

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _finish({bool tour = true, String? thenRoute, Object? arguments}) async {
    await _s.completeOnboarding();
    // Not awaited: a route's future completes only when it is popped.
    unawaited(Get.offAllNamed(Routes.home));
    if (thenRoute != null) {
      unawaited(Get.toNamed(thenRoute, arguments: arguments));
    } else if (tour && !_s.tourDone.value) {
      ProductTour.start();
    }
  }

  void _next() => _pager.nextPage(duration: Motion.slow, curve: Motion.stroke);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: DotGrid(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
                child: Row(
                  children: [
                    const BrandMark(size: 34),
                    const SizedBox(width: Gap.sm),
                    Text(
                      'app_name'.tr,
                      textDirection: TextDirection.ltr,
                      style: context.text.titleLarge?.copyWith(fontFamily: kDisplayFont),
                    ),
                    const Spacer(),
                    TextButton(onPressed: () => _finish(tour: false), child: Text('skip'.tr)),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pager,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    _LanguagePage(onPicked: _next, onFinish: _finish),
                    const _AppearancePage(),
                    _AccountPage(onFinish: _finish),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xxl, 0, Gap.xxl, Gap.xl),
                child: Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: Motion.medium,
                        curve: Motion.stroke,
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        width: i == _page ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? t.accent : t.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    if (_page < 2) FilledButton(onPressed: _next, child: Text('next'.tr)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Finish = Future<void> Function({bool tour, String? thenRoute, Object? arguments});

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.body, required this.child});
  final String title;
  final String body;
  final Widget child;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: Gap.xxl, vertical: Gap.xl),
    children: [
      HighlightTitle(title, style: context.text.displaySmall),
      const SizedBox(height: Gap.md),
      Text(body, style: context.text.bodyLarge?.copyWith(color: context.tokens.inkSoft, height: 1.55)),
      const SizedBox(height: Gap.xxl),
      child,
    ],
  );
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.stroke,
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.raised,
          borderRadius: BorderRadius.circular(Radii.xl),
          border: Border.all(color: selected ? t.accent : t.line, width: selected ? 2 : 1),
          boxShadow: t.softShadow,
        ),
        child: child,
      ),
    );
  }
}

class _LanguagePage extends StatelessWidget {
  const _LanguagePage({required this.onPicked, required this.onFinish});
  final VoidCallback onPicked;
  final _Finish onFinish;
  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>();
    return _Page(
      title: 'onb_lang_title'.tr,
      body: 'onb_lang_body'.tr,
      child: Obx(() {
        final chosen = s.localeCode.value;
        Widget card(String? c, String label, String sample) => Padding(
          padding: const EdgeInsets.only(bottom: Gap.md),
          child: _BigChoice(
            selected: chosen == c,
            onTap: () async {
              await s.setLocale(c);
              onPicked();
            },
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: context.tokens.sunken,
                  child: c == null
                      ? Icon(Icons.smartphone_rounded, color: context.tokens.ink)
                      : Text(c == 'ar' ? 'ع' : 'Aa', style: context.text.titleMedium),
                ),
                const SizedBox(width: Gap.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: context.text.titleLarge),
                      Text(sample, style: context.text.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        return Column(
          children: [
            card('en', 'English', 'Left-to-right layout'),
            card('ar', 'العربية', 'واجهة من اليمين إلى اليسار'),
            card(null, 'onb_lang_device'.tr, 'language_system'.tr),
            if (Get.find<SyncService>().configured)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('onb_have_account'.tr, style: context.text.bodyMedium),
                  TextButton(
                    onPressed: () => onFinish(tour: false, thenRoute: Routes.account),
                    child: Text('sign_in'.tr),
                  ),
                ],
              ),
          ],
        );
      }),
    );
  }
}

class _AppearancePage extends StatelessWidget {
  const _AppearancePage();
  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>();
    return _Page(
      title: 'onb_look_title'.tr,
      body: 'onb_look_body'.tr,
      child: Obx(() {
        final accent = s.accent.value;
        Widget mode(ThemeMode m, String label, IconData icon, Brightness preview) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
            child: _BigChoice(
              selected: s.themeMode.value == m,
              onTap: () => s.setThemeMode(m),
              child: Column(
                children: [
                  _MiniPhone(brightness: preview, accent: accent, split: m == ThemeMode.system),
                  const SizedBox(height: Gap.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 16),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(label, style: context.text.labelLarge, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                mode(ThemeMode.system, 'theme_system'.tr, Icons.brightness_auto_outlined, Brightness.light),
                mode(ThemeMode.light, 'theme_light'.tr, Icons.light_mode_outlined, Brightness.light),
                mode(ThemeMode.dark, 'theme_dark'.tr, Icons.dark_mode_outlined, Brightness.dark),
              ],
            ),
            const SizedBox(height: Gap.xl),
            Text('accent_color'.tr, style: context.text.labelMedium),
            const SizedBox(height: Gap.sm),
            Wrap(
              spacing: Gap.md,
              runSpacing: Gap.sm,
              children: [
                for (final a in AccentOption.values)
                  GestureDetector(
                    onTap: () => s.setAccent(a),
                    child: AnimatedContainer(
                      duration: Motion.fast,
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.tokens.isDark ? a.dark : a.light,
                        border: Border.all(color: accent == a ? context.tokens.ink : Colors.transparent, width: 3),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

/// A tiny painted preview of the app in a given theme.
class _MiniPhone extends StatelessWidget {
  const _MiniPhone({required this.brightness, required this.accent, this.split = false});
  final Brightness brightness;
  final AccentOption accent;
  final bool split;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 0.62,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(Radii.md),
      child: split
          ? Row(
              children: [
                Expanded(child: _screen(Brightness.light)),
                Expanded(child: _screen(Brightness.dark)),
              ],
            )
          : _screen(brightness),
    ),
  );

  Widget _screen(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? AppColors.night : AppColors.paper;
    final card = dark ? AppColors.nightRaised : AppColors.paperRaised;
    final ink = dark ? AppColors.moon : AppColors.ink;
    final a = dark ? accent.dark : accent.light;
    return Container(
      color: bg,
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 6,
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(height: 3),
          Container(width: 26, height: 4, color: a.withValues(alpha: 0.4)),
          const SizedBox(height: 6),
          for (var i = 0; i < 3; i++)
            Container(
              height: 14,
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(4)),
            ),
          const Spacer(),
          Center(
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(color: a, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage({required this.onFinish});
  final _Finish onFinish;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sync = Get.find<SyncService>();
    return _Page(
      title: 'onb_account_title'.tr,
      body: 'onb_account_body'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(Gap.lg),
            decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.lg)),
            child: Row(
              children: [
                Icon(Icons.lock_outline_rounded, color: t.accent),
                const SizedBox(width: Gap.md),
                Expanded(child: Text('onb_account_privacy'.tr, style: context.text.bodySmall)),
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),
          if (sync.configured) ...[
            FilledButton(
              onPressed: () => onFinish(tour: false, thenRoute: Routes.account, arguments: 'signup'),
              child: Text('sign_up'.tr),
            ),
            const SizedBox(height: Gap.sm),
            OutlinedButton(
              onPressed: () => onFinish(tour: false, thenRoute: Routes.account),
              child: Text('sign_in'.tr),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.md),
              child: Row(
                children: [
                  Expanded(child: Divider(color: t.line)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.md),
                    child: Text('onb_account_or'.tr, style: context.text.bodySmall),
                  ),
                  Expanded(child: Divider(color: t.line)),
                ],
              ),
            ),
          ],
          FilledButton.tonalIcon(
            onPressed: () => onFinish(),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text('onb_continue_local'.tr),
          ),
          const SizedBox(height: Gap.sm),
          Text('onb_account_later'.tr, style: context.text.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
