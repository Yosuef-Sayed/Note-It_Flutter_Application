import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/drag_reorder.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/clock_math.dart';
import '../notifications/notification_service.dart';
import '../notifications/alarm_access.dart';
import '../notifications/permission_card.dart';
import 'alarm_service.dart';
import 'analog_clock.dart';
import 'time_services.dart';
import 'world_cities.dart';

/// Clock · Alarms · Timer · Stopwatch. `Get.arguments` may be the tab index.
class ClockView extends StatelessWidget {
  const ClockView({super.key});

  @override
  Widget build(BuildContext context) {
    final initial = Get.arguments is int ? (Get.arguments as int).clamp(0, 3) : 0;
    return DefaultTabController(
      length: 4,
      initialIndex: initial,
      child: Scaffold(
        appBar: AppBar(
          title: Text('clock'.tr),
          bottom: TabBar(
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [
              for (final (icon, label) in [
                (Icons.schedule_rounded, 'clock'.tr),
                (Icons.alarm_rounded, 'alarms'.tr),
                (Icons.hourglass_empty_rounded, 'timer'.tr),
                (Icons.timer_outlined, 'stopwatch'.tr),
              ])
                Tab(
                  icon: Icon(icon),
                  // Never truncate: long labels shrink to fit the tab.
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
                ),
            ],
          ),
        ),
        body: const DotGrid(child: TabBarView(children: [_ClockTab(), _AlarmsTab(), _TimerTab(), _StopwatchTab()])),
      ),
    );
  }
}

/// Rebuilds once a second (wall-clock aligned) for digital readouts.
class _Seconds extends StatefulWidget {
  const _Seconds({required this.builder});
  final Widget Function(BuildContext, DateTime) builder;
  @override
  State<_Seconds> createState() => _SecondsState();
}

class _SecondsState extends State<_Seconds> {
  Timer? _t;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    _t = Timer(Duration(milliseconds: 1000 - DateTime.now().millisecond), () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _schedule();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

// ------------------------------------------------------------------ clock tab

class _ClockTab extends StatefulWidget {
  const _ClockTab();
  @override
  State<_ClockTab> createState() => _ClockTabState();
}

class _ClockTabState extends State<_ClockTab> {
  static const _kZones = 'clock.zones';
  final _db = sl<AppDatabase>();

  /// City numbers; time zones in clocks added by earlier versions.
  List<String> _zones = const [];
  WorldCities? _cities;

  @override
  void initState() {
    super.initState();
    NotificationService.ensureTimeZones();
    WorldCities.load().then((c) {
      if (mounted) setState(() => _cities = c);
    });
    _db.getKv(_kZones).then((v) {
      if (v == null || !mounted) return;
      try {
        setState(() => _zones = [for (final z in jsonDecode(v) as List) z as String]);
      } catch (_) {}
    });
  }

  Future<void> _saveZones(List<String> z) async {
    setState(() => _zones = z);
    await _db.setKv(_kZones, jsonEncode(z));
  }

  Future<void> _addZone() async {
    final picked = await Dialogs.sheet<City>(const CityPicker(), scroll: false);
    if (picked == null) return;
    // A clock from an earlier version may already show this city.
    if (_zones.any((z) => _cities?.saved(z)?.id == picked.id)) return Toast.show('city_added_before'.tr);
    await _saveZones([..._zones, picked.id]);
  }

  Future<void> _remove(String zone) async {
    final before = _zones;
    await _saveZones([...before]..remove(zone));
    Toast.show('removed'.tr, actionLabel: 'undo'.tr, onAction: () => _saveZones(before));
  }

  void _move(String zone, String? above, String? below) {
    final z = [..._zones]..remove(zone);
    final at = above != null ? z.indexOf(above) + 1 : (below != null ? z.indexOf(below) : z.length);
    _saveZones(z..insert(at, zone));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final alarms = Get.find<AlarmService>();
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.huge),
      children: [
        const Center(child: AnalogClock(size: 250)),
        const SizedBox(height: Gap.xl),
        _Seconds(
          builder: (context, now) => Column(
            children: [
              Text(
                Fmt.time(now),
                style: context.text.displayMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -1),
                textAlign: TextAlign.center,
              ),
              Text(Fmt.fullDate(now), style: context.text.bodyLarge?.copyWith(color: t.inkSoft)),
            ],
          ),
        ),
        const SizedBox(height: Gap.md),
        Obx(() {
          final now = DateTime.now();
          final next = alarms.alarms
              .where((a) => a.enabled)
              .map((a) => a.next(now))
              .fold<DateTime?>(null, (m, d) => m == null || d.isBefore(m) ? d : m);
          if (next == null) return const SizedBox.shrink();
          final u = ClockMath.until(next, now);
          return Center(
            child: Chip(
              avatar: Icon(Icons.alarm_on_rounded, size: 18, color: t.accent),
              label: Text('next_alarm_in'.trWith({'h': u.days * 24 + u.hours, 'm': u.minutes})),
            ),
          );
        }),
        const SizedBox(height: Gap.xl),
        Row(
          children: [
            Expanded(child: SectionHeader('world_clocks'.tr)),
            TextButton.icon(onPressed: _addZone, icon: const Icon(Icons.add_rounded), label: Text('add_city'.tr)),
          ],
        ),
        if (_zones.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.md),
            child: Text('world_clocks_empty'.tr, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
          ),
        if (_cities case final cities?)
          DragReorderList<String>(
            items: _zones,
            idOf: (z) => z,
            spacing: Gap.sm,
            onMove: _move,
            itemBuilder: (_, z) => Dismissible(
              key: ValueKey(z),
              onDismissed: (_) => _remove(z),
              child: _WorldClock(city: cities.saved(z), zone: z, onRemove: () => _remove(z)),
            ),
          ),
      ],
    );
  }
}

/// How far [zone] is ahead of the phone's own time right now.
Duration _aheadOf(String zone, DateTime now) {
  try {
    return tz.TZDateTime.from(now, tz.getLocation(zone)).timeZoneOffset - now.timeZoneOffset;
  } on tz.LocationNotFoundException {
    return Duration.zero;
  }
}

/// "+2 h · Tomorrow"
String _difference(Duration ahead, DateTime now) {
  final there = now.add(ahead);
  final days = DateTime.utc(
    there.year,
    there.month,
    there.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final h = ahead.inMinutes.abs() / 60;
  // Kept left to right, or Arabic text would put the sign behind the number.
  final hours = '\u2066${ahead.isNegative ? '\u2212' : '+'}${h % 1 == 0 ? h.toInt() : h}\u2069 ${'unit_hour'.tr}';
  return [
    ahead == Duration.zero ? 'same_time'.tr : hours,
    if (days == 1) 'tomorrow'.tr,
    if (days == -1) 'yesterday'.tr,
  ].join(' · ');
}

class _WorldClock extends StatelessWidget {
  const _WorldClock({required this.city, required this.zone, required this.onRemove});
  final City? city;

  /// Shown by itself when no city is known for it.
  final String zone;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => _Seconds(
    builder: (context, now) {
      final ahead = _aheadOf(city?.zone ?? zone, now);
      final name = city?.name ?? zone.split('/').last.replaceAll('_', ' ');
      return MarginCard(
        railColor: context.tokens.accent,
        child: Row(
          children: [
            AnalogClock(size: 44, offset: ahead, showNumbers: false),
            const SizedBox(width: Gap.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: context.text.titleMedium),
                  Text(
                    [if (city != null) city!.country, _difference(ahead, now)].join(' · '),
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.sm),
            Text(Fmt.time(now.add(ahead)), style: context.text.titleLarge),
            IconButton(
              tooltip: 'remove_city'.trParams({'city': name}),
              icon: Icon(Icons.close_rounded, size: 20, color: context.tokens.inkSoft),
              onPressed: onRemove,
            ),
          ],
        ),
      );
    },
  );
}

/// Finds a city by its own name or its country's, in Arabic or English.
class CityPicker extends StatefulWidget {
  const CityPicker({super.key});
  @override
  State<CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<CityPicker> {
  String _q = '';
  WorldCities? _cities;

  @override
  void initState() {
    super.initState();
    WorldCities.load().then((c) {
      if (mounted) setState(() => _cities = c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final found = _cities?.search(_q);
    final now = DateTime.now();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.sm),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(hintText: 'search_city'.tr, prefixIcon: const Icon(Icons.search_rounded)),
            ),
          ),
          Expanded(
            child: found == null
                ? const Center(child: CircularProgressIndicator())
                : found.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Gap.xxl),
                    child: Text(
                      'city_not_found'.tr,
                      textAlign: TextAlign.center,
                      style: context.text.bodyMedium?.copyWith(color: t.inkSoft),
                    ),
                  )
                : ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (_, i) {
                      final c = found[i];
                      final ahead = _aheadOf(c.zone, now);
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                        title: Text(c.name),
                        subtitle: Text('${c.country} · ${_difference(ahead, now)}'),
                        trailing: Text(Fmt.time(now.add(ahead)), style: context.text.titleSmall),
                        onTap: () => Get.back(result: c),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- alarms tab

class _AlarmsTab extends StatelessWidget {
  const _AlarmsTab();

  @override
  Widget build(BuildContext context) {
    final s = Get.find<AlarmService>();
    final t = context.tokens;
    return Stack(
      children: [
        Obx(
          () => ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, 120),
            children: [
              const PermissionCard(needsExact: true),
              if (Platform.isIOS)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.md),
                  child: _InfoBanner(icon: Icons.info_outline_rounded, text: 'alarm_ios_note'.tr),
                ),
              if (s.alarms.isEmpty)
                EmptyState(
                  compact: true,
                  illustration: Illustration.alarm,
                  title: 'alarms_empty_title'.tr,
                  body: 'alarms_empty_body'.tr,
                ),
              for (final a in s.alarms)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.md),
                  child: _AlarmCard(alarm: a),
                ),
            ],
          ),
        ),
        PositionedDirectional(
          end: Gap.xl,
          bottom: Gap.xl + MediaQuery.paddingOf(context).bottom,
          child: FloatingActionButton.extended(
            heroTag: 'alarm_add',
            backgroundColor: t.ink,
            foregroundColor: t.paper,
            onPressed: () => AlarmEditor.show(),
            icon: const Icon(Icons.add_alarm_rounded),
            label: Text('new_alarm'.tr),
          ),
        ),
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(Radii.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: t.accent),
          const SizedBox(width: Gap.sm),
          Expanded(
            child: Text(text, style: context.text.bodySmall?.copyWith(color: t.ink)),
          ),
        ],
      ),
    );
  }
}

String repeatSummary(Set<int> days) {
  if (days.isEmpty) return 'alarm_once'.tr;
  if (days.length == 7) return 'every_day'.tr;
  if (days.length == 5 && days.containsAll({1, 2, 3, 4, 5})) return 'weekdays'.tr;
  final start = Get.find<SettingsService>().weekStart.value;
  final ordered = [for (var i = 0; i < 7; i++) ((start - 1 + i) % 7) + 1].where(days.contains);
  return ordered.map(Fmt.weekdayShort).join(' ');
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({required this.alarm});
  final AlarmEntry alarm;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final on = alarm.enabled;
    return MarginCard(
      railColor: on ? t.accent : t.line,
      onTap: () => AlarmEditor.show(alarm: alarm),
      child: Row(
        children: [
          Expanded(
            child: AnimatedOpacity(
              duration: Motion.fast,
              opacity: on ? 1 : 0.5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Fmt.minuteOfDay(alarm.minute),
                    style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    [if (alarm.label.isNotEmpty) alarm.label, repeatSummary(alarm.weekdays)].join(' · '),
                    style: context.text.bodySmall,
                  ),
                  if (on)
                    Builder(
                      builder: (_) {
                        final u = ClockMath.until(alarm.next(DateTime.now()), DateTime.now());
                        return Text(
                          'rings_in'.trWith({'h': u.days * 24 + u.hours, 'm': u.minutes}),
                          style: context.text.labelSmall?.copyWith(color: t.accent),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          Switch(
            value: on,
            onChanged: (v) async {
              Haptics.light();
              if (v && !await AlarmAccess.ensure()) return;
              await Get.find<AlarmService>().setEnabled(alarm, v);
            },
          ),
        ],
      ),
    );
  }
}

/// Create / edit an alarm.
abstract final class AlarmEditor {
  static Future<void> show({AlarmEntry? alarm}) async {
    final now = DateTime.now();
    final draft = (alarm ?? AlarmEntry(id: 0, minute: (now.hour * 60 + now.minute + 60) % 1440)).obs;
    final label = TextEditingController(text: alarm?.label ?? '');
    final player = AudioPlayer();
    final s = Get.find<AlarmService>();
    final weekStart = Get.find<SettingsService>().weekStart.value;
    final order = [for (var i = 0; i < 7; i++) ((weekStart - 1 + i) % 7) + 1];

    Future<void> preview(String sound) async {
      try {
        await player.setAsset('assets/sounds/$sound.wav');
        await player.seek(Duration.zero);
        await player.play();
      } catch (_) {}
    }

    await Dialogs.sheet(
      Builder(
        builder: (context) {
          final t = context.tokens;
          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            child: Obx(() {
              final d = draft.value;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(alarm == null ? 'new_alarm'.tr : 'edit_alarm'.tr, style: context.text.titleLarge),
                  const SizedBox(height: Gap.md),
                  Pressable(
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: d.minute ~/ 60, minute: d.minute % 60),
                      );
                      if (picked != null) draft.value = d.copyWith(minute: picked.hour * 60 + picked.minute);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: Gap.lg),
                      decoration: BoxDecoration(color: t.sunken, borderRadius: Radii.card),
                      child: Column(
                        children: [
                          Text(
                            Fmt.minuteOfDay(d.minute),
                            style: context.text.displayMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text('tap_to_change'.tr, style: context.text.labelSmall),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  Text('repeat'.tr, style: context.text.labelMedium),
                  const SizedBox(height: Gap.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final day in order)
                        _DayDot(
                          label: Fmt.weekdayNarrow(day),
                          selected: d.weekdays.contains(day),
                          onTap: () {
                            final w = {...d.weekdays};
                            w.contains(day) ? w.remove(day) : w.add(day);
                            draft.value = d.copyWith(weekdays: w);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.sm),
                  Text(repeatSummary(d.weekdays), style: context.text.bodySmall),
                  const SizedBox(height: Gap.lg),
                  TextField(
                    controller: label,
                    maxLength: 60,
                    decoration: InputDecoration(
                      labelText: 'alarm_label'.tr,
                      prefixIcon: const Icon(Icons.label_outline_rounded),
                    ),
                  ),
                  Text('alarm_sound'.tr, style: context.text.labelMedium),
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final snd in alarmSounds)
                        ChoiceChip(
                          avatar: Icon(
                            Icons.music_note_rounded,
                            size: 16,
                            color: d.sound == snd ? t.accent : t.inkSoft,
                          ),
                          label: Text('sound_$snd'.tr),
                          selected: d.sound == snd,
                          showCheckmark: false,
                          onSelected: (_) {
                            draft.value = d.copyWith(sound: snd);
                            preview(snd);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('vibrate'.tr),
                    value: d.vibrate,
                    onChanged: (v) => draft.value = d.copyWith(vibrate: v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('gradual_volume'.tr),
                    subtitle: Text('gradual_volume_desc'.tr),
                    value: d.gradualVolume,
                    onChanged: (v) => draft.value = d.copyWith(gradualVolume: v),
                  ),
                  const SizedBox(height: Gap.xs),
                  Text('snooze_length'.tr, style: context.text.labelMedium),
                  const SizedBox(height: Gap.sm),
                  InkSegmented<int>(
                    value: d.snoozeMinutes,
                    options: [
                      for (final m in [5, 10, 15, 20]) Option(m, '$m ${'unit_min'.tr}'),
                    ],
                    onChanged: (m) => draft.value = d.copyWith(snoozeMinutes: m),
                  ),
                  const SizedBox(height: Gap.xl),
                  Row(
                    children: [
                      if (alarm != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: t.danger),
                          onPressed: () async {
                            await s.delete(alarm.id);
                            Get.back();
                            Toast.show('alarm_deleted'.tr);
                          },
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: Text('delete'.tr),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () async {
                          // Without its permissions an alarm can't be trusted
                          // to ring: keep it, but switched off.
                          final ok = await AlarmAccess.ensure();
                          final v = draft.value.copyWith(label: label.text.trim(), enabled: ok);
                          alarm == null ? await s.create(v) : await s.save(v);
                          Get.back();
                          if (!ok) return Toast.show('alarm_saved_off'.tr);
                          final u = ClockMath.until(v.next(DateTime.now()), DateTime.now());
                          Toast.success('rings_in'.trWith({'h': u.days * 24 + u.hours, 'm': u.minutes}));
                        },
                        child: Text('save'.tr),
                      ),
                    ],
                  ),
                ],
              );
            }),
          );
        },
      ),
      onDisposed: () {
        player.dispose();
        label.dispose();
      },
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        onTap: () {
          Haptics.tick();
          onTap();
        },
        child: AnimatedContainer(
          duration: Motion.fast,
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? t.accent : t.sunken,
            border: Border.all(color: selected ? t.accent : t.line),
          ),
          child: Text(label, style: context.text.labelLarge?.copyWith(color: selected ? onColor(t.accent) : t.ink)),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ timer tab

/// Repaints every frame while [active] (for live countdown / stopwatch).
class _Live extends StatefulWidget {
  const _Live({required this.active, required this.builder});
  final bool active;
  final WidgetBuilder builder;
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    if (widget.active) _ticker.start();
  }

  @override
  void didUpdateWidget(_Live old) {
    super.didUpdateWidget(old);
    if (widget.active && !_ticker.isActive) _ticker.start();
    if (!widget.active && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _Ring extends StatelessWidget {
  const _Ring({required this.progress, required this.child, this.color});
  final double progress;
  final Widget child;
  final Color? color;
  static const double size = 260;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(progress: progress, track: t.sunken, color: color ?? t.accent),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.track, required this.color});
  final double progress;
  final Color track, color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 10;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14,
    );
    if (progress <= 0) return;
    // One even colour: a gradient shows a bright seam where it wraps.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.progress != progress || o.color != color || o.track != track;
}

class _TimerTab extends StatefulWidget {
  const _TimerTab();
  @override
  State<_TimerTab> createState() => _TimerTabState();
}

class _TimerTabState extends State<_TimerTab> {
  final s = Get.find<TimerService>();
  late int _h = s.total.value.inHours, _m = s.total.value.inMinutes % 60, _s = s.total.value.inSeconds % 60;
  late final _label = TextEditingController(text: s.label.value);
  bool _zero = false;

  Duration get _picked => Duration(hours: _h, minutes: _m, seconds: _s);

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _pick(VoidCallback change) => setState(() {
    change();
    if (_picked > Duration.zero) _zero = false;
  });

  Future<void> _start(Duration d) async {
    if (d <= Duration.zero) return setState(() => _zero = true);
    FocusScope.of(context).unfocus();
    s.label.value = _label.text.trim();
    // The timer always runs; permissions decide whether it can ring once the
    // app is closed, so explain first and start either way.
    await AlarmAccess.ensure(forTimer: true);
    await s.start(d);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Obx(() {
      final st = s.state.value;
      if (st == TimerState.idle) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.huge),
          children: [
            const PermissionCard(needsExact: true),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  Expanded(
                    child: _Wheel(value: _h, max: 23, label: 'hours'.tr, onChanged: (v) => _pick(() => _h = v)),
                  ),
                  Expanded(
                    child: _Wheel(value: _m, max: 59, label: 'minutes'.tr, onChanged: (v) => _pick(() => _m = v)),
                  ),
                  Expanded(
                    child: _Wheel(value: _s, max: 59, label: 'seconds'.tr, onChanged: (v) => _pick(() => _s = v)),
                  ),
                ],
              ),
            ),
            if (_zero)
              Padding(
                padding: const EdgeInsets.only(top: Gap.sm),
                child: Text(
                  'timer_pick_length'.tr,
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(color: t.danger),
                ),
              ),
            const SizedBox(height: Gap.lg),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final m in [1, 3, 5, 10, 15, 25, 30, 45, 60])
                  ActionChip(
                    label: Text('$m ${'unit_min'.tr}'),
                    onPressed: () {
                      _pick(() {
                        _h = m ~/ 60;
                        _m = m % 60;
                        _s = 0;
                      });
                      _start(Duration(minutes: m));
                    },
                  ),
              ],
            ),
            const SizedBox(height: Gap.lg),
            TextField(
              controller: _label,
              maxLength: 40,
              textInputAction: TextInputAction.done,
              // Keeps the Start button above the keyboard, not just the field.
              scrollPadding: const EdgeInsets.only(bottom: 140),
              decoration: InputDecoration(
                labelText: 'timer_label'.tr,
                prefixIcon: const Icon(Icons.label_outline_rounded),
              ),
            ),
            const SizedBox(height: Gap.md),
            Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
                onPressed: () => _start(_picked),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('start'.tr),
              ),
            ),
            const SizedBox(height: Gap.md),
            Text('timer_background_note'.tr, style: context.text.bodySmall, textAlign: TextAlign.center),
          ],
        );
      }
      final done = st == TimerState.done;
      return ListView(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xxl, Gap.xl, Gap.huge),
        children: [
          Center(
            child: _Live(
              active: st == TimerState.running,
              builder: (context) => _Ring(
                progress: done ? 1 : s.progress,
                color: done ? t.success : null,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (s.label.value.isNotEmpty) Text(s.label.value, style: context.text.labelLarge),
                    Text(
                      done ? 'times_up'.tr : ClockMath.countdown(s.remaining),
                      style: context.text.displaySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
                      ),
                    ),
                    Text(ClockMath.countdown(s.total.value), style: context.text.bodySmall),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Gap.xxl),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(onPressed: s.reset, child: Text(done ? 'stop'.tr : 'reset'.tr)),
              const SizedBox(width: Gap.md),
              if (!done) OutlinedButton(onPressed: s.addMinute, child: const Text('+1:00')),
              if (!done) const SizedBox(width: Gap.md),
              if (done)
                FilledButton.icon(
                  onPressed: () async {
                    await s.reset();
                    await s.start();
                  },
                  icon: const Icon(Icons.replay_rounded),
                  label: Text('restart'.tr),
                )
              else
                FilledButton.icon(
                  onPressed: st == TimerState.running ? s.pause : s.resume,
                  icon: Icon(st == TimerState.running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  label: Text(st == TimerState.running ? 'pause'.tr : 'resume'.tr),
                ),
            ],
          ),
        ],
      );
    });
  }
}

class _Wheel extends StatefulWidget {
  const _Wheel({required this.value, required this.max, required this.label, required this.onChanged});
  final int value;
  final int max;
  final String label;
  final ValueChanged<int> onChanged;
  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final _c = FixedExtentScrollController(initialItem: widget.value);
  int get _count => widget.max + 1;

  /// Value under the marker. The wheel loops, so the raw item index keeps
  /// growing (or goes negative) as it passes 00 ↔ 59.
  int get _shown => _c.selectedItem % _count;

  @override
  void didUpdateWidget(_Wheel old) {
    super.didUpdateWidget(old);
    if (!_c.hasClients || widget.value == _shown) return;
    // Changed from outside (a preset): roll there the short way round.
    var delta = (widget.value - _shown) % _count;
    if (delta > _count / 2) delta -= _count;
    _c.animateToItem(_c.selectedItem + delta, duration: Motion.medium, curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = context.text.headlineMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
    );
    return Semantics(
      label: widget.label,
      value: '${widget.value}',
      child: Column(
        children: [
          Text(widget.label, style: context.text.labelMedium?.copyWith(color: t.inkSoft)),
          const SizedBox(height: Gap.xs),
          SizedBox(
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 52,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(Radii.md)),
                ),
                ListWheelScrollView.useDelegate(
                  controller: _c,
                  itemExtent: 52,
                  diameterRatio: 1.4,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (i) {
                    Haptics.tick();
                    widget.onChanged(i % _count);
                  },
                  childDelegate: ListWheelChildLoopingListDelegate(
                    children: [
                      for (var i = 0; i < _count; i++) Center(child: Text(i.toString().padLeft(2, '0'), style: style)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- stopwatch tab

class _StopwatchTab extends StatelessWidget {
  const _StopwatchTab();

  @override
  Widget build(BuildContext context) {
    final s = Get.find<StopwatchService>();
    final t = context.tokens;
    return Obx(() {
      final running = s.running.value;
      final laps = s.laps.toList();
      final splits = [for (var i = 0; i < laps.length; i++) laps[i] - (i == 0 ? Duration.zero : laps[i - 1])];
      Duration? best, worst;
      if (splits.length > 1) {
        best = splits.reduce((a, b) => a < b ? a : b);
        worst = splits.reduce((a, b) => a > b ? a : b);
      }
      return Column(
        children: [
          const SizedBox(height: Gap.xxl),
          _Live(
            active: running,
            builder: (context) => _StopwatchFace(elapsed: s.elapsed, running: running),
          ),
          const SizedBox(height: Gap.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                onPressed: running ? s.lap : (s.isZero ? null : s.reset),
                child: Text(running ? 'lap'.tr : 'reset'.tr),
              ),
              const SizedBox(width: Gap.lg),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(140, 52),
                  backgroundColor: running ? t.danger : null,
                ),
                onPressed: running ? s.pause : s.start,
                icon: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(running ? 'pause'.tr : (s.isZero ? 'start'.tr : 'resume'.tr)),
              ),
            ],
          ),
          const SizedBox(height: Gap.lg),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.huge),
              itemCount: laps.length,
              itemBuilder: (_, j) {
                final i = laps.length - 1 - j;
                final split = splits[i];
                final color = split == best ? t.success : (split == worst ? t.danger : t.ink);
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: Gap.md),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: t.line)),
                  ),
                  child: Row(
                    children: [
                      Text('lap_n'.trWith({'n': i + 1}), style: context.text.bodyMedium?.copyWith(color: color)),
                      const Spacer(),
                      Text(
                        ClockMath.stopwatch(split),
                        style: context.text.bodyMedium?.copyWith(
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
                        ),
                      ),
                      const SizedBox(width: Gap.lg),
                      Text(
                        ClockMath.stopwatch(laps[i]),
                        style: context.text.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }
}

/// Large, steady digits; hundredths are smaller so the eye rests on seconds.
class _StopwatchFace extends StatelessWidget {
  const _StopwatchFace({required this.elapsed, required this.running});
  final Duration elapsed;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final parts = ClockMath.stopwatch(elapsed).split('.');
    const figures = [FontFeature.tabularFigures(), FontFeature.liningFigures()];
    return Semantics(
      label: ClockMath.countdown(elapsed),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.xl),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: parts.first,
              children: [
                TextSpan(
                  text: '.${parts.last}',
                  style: TextStyle(fontSize: 34, color: running ? t.accent : t.inkSoft),
                ),
              ],
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
            style: context.text.displayLarge?.copyWith(
              fontSize: 72,
              height: 1.1,
              fontWeight: FontWeight.w700,
              fontFeatures: figures,
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- ring screen

/// Full-screen view while an alarm or the timer is ringing.
class AlarmRingView extends StatefulWidget {
  const AlarmRingView({super.key});
  @override
  State<AlarmRingView> createState() => _AlarmRingViewState();
}

class _AlarmRingViewState extends State<AlarmRingView> {
  final s = Get.find<AlarmService>();
  Worker? _w;

  @override
  void initState() {
    super.initState();
    // Leave when the alarm is stopped elsewhere (notification button).
    // Single place that closes this screen: when nothing rings any more
    // (stopped here, snoozed, or stopped from the notification).
    _w = ever(s.ringing, (v) {
      if (v == null) _close();
    });
  }

  bool _closed = false;
  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    if (ModalRoute.of(context)?.isCurrent ?? false) Get.back();
  }

  @override
  void dispose() {
    _w?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: s.ringing.value == null,
    child: AlarmRingPanel(onDone: _close),
  );
}

/// What rings, with its buttons: a page of its own, and also shown over the
/// app lock, because an alarm must stop without unlocking anything.
class AlarmRingPanel extends StatefulWidget {
  const AlarmRingPanel({super.key, this.onDone});
  final VoidCallback? onDone;
  @override
  State<AlarmRingPanel> createState() => _AlarmRingPanelState();
}

class _AlarmRingPanelState extends State<AlarmRingPanel> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  final s = Get.find<AlarmService>();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = s.ringing.value;
    final isTimer = a?.id == kTimerAlarmId;
    final fg = t.ink;
    return Scaffold(
      backgroundColor: t.paper,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, child) => CustomPaint(painter: _PulsePainter(_pulse.value, t.accent), child: child),
              child: SizedBox.square(
                dimension: 220,
                child: Center(
                  child: Icon(
                    isTimer ? Icons.hourglass_bottom_rounded : Icons.alarm_rounded,
                    size: 72,
                    color: onColor(t.accent),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.xxl),
            _Seconds(
              builder: (context, now) => Text(
                Fmt.time(now),
                style: context.text.displayLarge?.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: Gap.sm),
            Text(
              a?.notificationSettings.title ?? 'alarm'.tr,
              style: context.text.titleLarge?.copyWith(color: fg.withValues(alpha: 0.8)),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: Row(
                children: [
                  if (!isTimer && a != null)
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: fg,
                          side: BorderSide(color: fg.withValues(alpha: 0.4)),
                          minimumSize: const Size.fromHeight(60),
                        ),
                        onPressed: () async {
                          await s.snooze(a);
                          widget.onDone?.call();
                        },
                        child: Text('snooze'.tr),
                      ),
                    ),
                  if (!isTimer) const SizedBox(width: Gap.md),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(60),
                        backgroundColor: t.accent,
                        foregroundColor: onColor(t.accent),
                      ),
                      onPressed: () async {
                        if (a != null) await s.stop(a.id);
                        if (isTimer) await Get.find<TimerService>().reset();
                        widget.onDone?.call();
                      },
                      child: Text('stop'.tr),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.v, this.color);
  final double v;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final p = (v + i / 3) % 1;
      canvas.drawCircle(c, 60 + p * 90, Paint()..color = color.withValues(alpha: (1 - p) * 0.35));
    }
    canvas.drawCircle(c, 64, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PulsePainter o) => o.v != v;
}
