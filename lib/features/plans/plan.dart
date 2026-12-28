/// The three plans. The numbers here only describe them to people; the
/// server holds its own copy (`public.plans`) and is the one that enforces
/// them.
enum Plan {
  basic(monthlyUsd: 0, textBytes: 25 * _mb, mediaBytes: 50 * _mb),
  smart(monthlyUsd: 4, textBytes: 125 * _mb, mediaBytes: 250 * _mb),
  genius(monthlyUsd: 6, textBytes: null, mediaBytes: 1 * _gb);

  const Plan({required this.monthlyUsd, required this.textBytes, required this.mediaBytes});

  final int monthlyUsd;

  /// Cloud space for everything written; null means no limit.
  final int? textBytes;

  /// Cloud space for photos, recordings and other files.
  final int mediaBytes;

  /// The largest single file the cloud takes, on every plan.
  static const maxFileBytes = 50 * _mb;

  bool includes(Perk p) => index >= p.from.index;

  static Plan parse(Object? name) => values.firstWhere((p) => p.name == name, orElse: () => basic);
}

const _mb = 1024 * 1024;
const _gb = 1024 * _mb;

/// What a paid plan adds. Everything else in the app is free.
enum Perk {
  cardStyles(Plan.smart),
  customColor(Plan.smart),
  widgetThemes(Plan.smart),
  animatedStyles(Plan.genius),
  widgetPro(Plan.genius);

  const Perk(this.from);
  final Plan from;
}
