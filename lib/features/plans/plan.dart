/// The three plans. The numbers here only describe them to people; the
/// server holds its own copy (`public.plans`) and is the one that enforces
/// them. What they cost is only ever said by the store.
enum Plan {
  basic(textBytes: 25 * _mb, mediaBytes: 50 * _mb),
  smart(textBytes: 125 * _mb, mediaBytes: 250 * _mb),
  genius(textBytes: null, mediaBytes: 1 * _gb);

  const Plan({required this.textBytes, required this.mediaBytes});

  /// Cloud space for everything written; null means no limit.
  final int? textBytes;

  /// Cloud space for photos, recordings and other files.
  final int mediaBytes;

  /// The largest single file the cloud takes, on every plan.
  static const maxFileBytes = 50 * _mb;

  bool includes(Perk p) => index >= p.from.index;

  static Plan parse(Object? name) => values.firstWhere((p) => p.name == name, orElse: () => basic);
}

/// How a paid plan is paid. It is the same plan either way.
enum Period {
  month('monthly'),
  year('yearly');

  const Period(this.basePlan);

  /// Its name in Google Play.
  final String basePlan;

  static Period? parse(Object? name) => values.where((p) => p.name == name).firstOrNull;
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
