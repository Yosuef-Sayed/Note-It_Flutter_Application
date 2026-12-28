import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_name.dart';
import '../../core/localization/app_translations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/brand_mark.dart';
import '../settings/settings_view.dart' show kSupportEmail;

/// Shown in place of the app when it can't start (the database can't be
/// opened, the phone is full), so nobody is left looking at the splash screen.
/// Uses nothing of the app that may have failed: no settings, no services.
class StartFailed extends StatefulWidget {
  const StartFailed({super.key, required this.error, required this.retry});
  final Object error;
  final Future<void> Function() retry;

  @override
  State<StartFailed> createState() => _StartFailedState();
}

class _StartFailedState extends State<StartFailed> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    await widget.retry();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final device = WidgetsBinding.instance.platformDispatcher;
    final lang = device.locale.languageCode == 'ar' ? 'ar' : 'en';
    final words = AppTranslations().keys[lang]!;
    // The kind of error only: its text could quote something private.
    final kind = '${widget.error.runtimeType}';
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.build(brightness: device.platformBrightness, accent: AccentOption.iris),
      home: Builder(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Gap.xl),
                child: Column(
                  children: [
                    const BrandMark(size: 72),
                    const SizedBox(height: Gap.xl),
                    Text(
                      words['start_failed']!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: Gap.md),
                    Text(
                      words['start_failed_body']!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: Gap.xl),
                    FilledButton(onPressed: _busy ? null : _retry, child: Text(words['retry']!)),
                    const SizedBox(height: Gap.sm),
                    TextButton(
                      onPressed: () => launchUrl(
                        Uri(
                          scheme: 'mailto',
                          path: kSupportEmail,
                          query: 'subject=${Uri.encodeComponent('$kAppName does not open ($kind)')}',
                        ),
                      ),
                      child: Text(words['contact_support']!),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
