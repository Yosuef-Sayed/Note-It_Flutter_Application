/// The three plans. The numbers here only describe them to people; the
/// server holds its own copy (`public.plans`) and is the one that enforces
/// them.
enum Plan {
  basic(monthlyUsd: 0, textBytes: 25 * _mb, mediaBytes: 0, maxFileBytes: 0),
  smart(monthlyUsd: 3, textBytes: 250 * _mb, mediaBytes: 2 * _gb, maxFileBytes: 25 * _mb),
  genius(monthlyUsd: 5, textBytes: 1 * _gb, mediaBytes: 10 * _gb, maxFileBytes: 50 * _mb);

  const Plan({required this.monthlyUsd, required this.textBytes, required this.mediaBytes, required this.maxFileBytes});

  final int monthlyUsd;
  final int textBytes;
  final int mediaBytes;
  final int maxFileBytes;

  bool includes(Perk p) => index >= p.from.index;

  static Plan parse(Object? name) => values.firstWhere((p) => p.name == name, orElse: () => basic);
}

const _mb = 1024 * 1024;
const _gb = 1024 * _mb;

/// What a paid plan adds. Everything else in the app is free.
enum Perk {
  mediaSync(Plan.smart),
  cardStyles(Plan.smart),
  customColor(Plan.smart),
  widgetThemes(Plan.smart),
  animatedStyles(Plan.genius),
  widgetPro(Plan.genius);

  const Perk(this.from);
  final Plan from;
}
