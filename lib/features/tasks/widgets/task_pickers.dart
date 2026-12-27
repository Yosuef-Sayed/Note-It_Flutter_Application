import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../domain/entities/entities.dart';
import '../../notifications/notification_service.dart';

abstract final class TaskPickers {
  /// Date sheet with quick shortcuts, then the full calendar.
  static Future<LocalDate?> date(BuildContext context, {LocalDate? initial}) async {
    final today = LocalDate.today();
    final weekStart = Get.find<SettingsService>().weekStart.value;
    // "Next week" = the next start-of-week day.
    var nextWeek = today.addDays(1);
    while (nextWeek.weekday != weekStart) {
      nextWeek = nextWeek.addDays(1);
    }
    final shortcuts = <(String, IconData, LocalDate)>[
      ('today'.tr, Icons.wb_sunny_outlined, today),
      ('tomorrow'.tr, Icons.wb_twilight_rounded, today.addDays(1)),
      ('next_week'.tr, Icons.next_week_outlined, nextWeek),
    ];
    final picked = await Dialogs.sheet<Object>(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in shortcuts)
            ListTile(
              leading: Icon(s.$2),
              title: Text(s.$1),
              trailing: Text(Fmt.weekdayShort(s.$3.weekday), style: context.text.labelMedium),
              onTap: () => Get.back(result: s.$3),
            ),
          ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text('pick_date'.tr),
            onTap: () => Get.back(result: 'pick'),
          ),
          if (initial != null)
            ListTile(
              leading: const Icon(Icons.event_busy_outlined),
              title: Text('no_date'.tr),
              onTap: () => Get.back(result: 'clear'),
            ),
          const SizedBox(height: Gap.md),
        ],
      ),
    );
    if (picked is LocalDate) return picked;
    if (picked == 'clear') return const LocalDate(0, 1, 1); // sentinel handled by callers
    if (picked == 'pick' && context.mounted) {
      final d = await showDatePicker(
        context: context,
        initialDate: (initial ?? today).toDateTime(),
        firstDate: DateTime(today.year - 5),
        lastDate: DateTime(today.year + 10),
      );
      return d == null ? null : LocalDate.fromDateTime(d);
    }
    return null;
  }

  static bool isClear(LocalDate? d) => d != null && d.year == 0;

  static Future<int?> time(BuildContext context, {int? initial}) async {
    final t = await showTimePicker(
      context: context,
      initialTime: initial == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  static Future<TaskKind?> kind(TaskKind current) => Dialogs.sheet<TaskKind>(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (k, icon, name) in const [
          (TaskKind.task, Icons.check_circle_outline_rounded, 'item_task'),
          (TaskKind.event, Icons.event_note_rounded, 'item_event'),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(name.tr),
            subtitle: Text('${name}_desc'.tr),
            trailing: k == current ? const Icon(Icons.check_rounded) : null,
            onTap: () => Get.back(result: k),
          ),
        const SizedBox(height: Gap.md),
      ],
    ),
  );

  static const reminderOptions = <int?>[null, 0, 5, 15, 30, 60, 1440];

  static bool get _auto => Get.find<SettingsService>().autoReminders.value;

  /// How a task's own reminder reads: "nothing chosen" means automatic when
  /// automatic reminders are on.
  static String taskReminderLabel(TaskItem task) {
    if (task.remindAt case final at?) {
      return '${Fmt.relativeDate(LocalDate.fromDateTime(at))} · ${Fmt.minuteOfDay(at.hour * 60 + at.minute)}';
    }
    if (task.reminderMinutesBefore != null || !_auto) return reminderLabel(task.reminderMinutesBefore);
    final m = NotificationService.reminderFor(task, auto: true);
    return m == null ? 'reminder_auto'.tr : '${'reminder_auto'.tr} · ${reminderLabel(m)}';
  }

  static String reminderLabel(int? m) => switch (m) {
    null || TaskItem.noReminder => 'reminder_none'.tr,
    0 => 'reminder_at_time'.tr,
    60 => 'reminder_hour_before'.tr,
    1440 => 'reminder_day_before'.tr,
    _ => 'reminder_min_before'.tr.replaceAll('@count', '$m'),
  };

  /// Returns (value,) so "no reminder" (null) is distinguishable from dismiss.
  static Future<(int?,)?> reminder(int? current) => Dialogs.sheet<(int?,)>(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final o in _auto ? const <int?>[null, TaskItem.noReminder, 0, 5, 10, 15, 30, 60, 1440] : reminderOptions)
          ListTile(
            leading: Icon(switch (o) {
              null when _auto => Icons.auto_awesome_outlined,
              null || TaskItem.noReminder => Icons.notifications_off_outlined,
              _ => Icons.notifications_active_outlined,
            }),
            title: Text(o == null && _auto ? 'reminder_auto'.tr : reminderLabel(o)),
            trailing: o == current ? const Icon(Icons.check_rounded) : null,
            onTap: () => Get.back(result: (o,)),
          ),
        const SizedBox(height: Gap.md),
      ],
    ),
  );

  /// Returns (rule,) where rule null means "does not repeat"; null = dismissed.
  static Future<(RecurrenceRule?,)?> recurrence(RecurrenceRule? current, {required LocalDate start}) async {
    final s = current?.start ?? start;
    final presets = <(String, RecurrenceRule?)>[
      ('repeat_none'.tr, null),
      ('repeat_daily'.tr, RecurrenceRule(frequency: RecurrenceFrequency.daily, start: s)),
      ('repeat_weekly'.tr, RecurrenceRule(frequency: RecurrenceFrequency.weekly, start: s)),
      ('repeat_monthly'.tr, RecurrenceRule(frequency: RecurrenceFrequency.monthly, start: s)),
      ('repeat_yearly'.tr, RecurrenceRule(frequency: RecurrenceFrequency.yearly, start: s)),
    ];
    final r = await Dialogs.sheet<Object>(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in presets)
            ListTile(
              leading: Icon(p.$2 == null ? Icons.block_rounded : Icons.repeat_rounded),
              title: Text(p.$1),
              trailing: (current?.encode() == p.$2?.encode()) ? const Icon(Icons.check_rounded) : null,
              onTap: () => Get.back(result: (p.$2,)),
            ),
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: Text('repeat_custom'.tr),
            onTap: () => Get.back(result: 'custom'),
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    );
    if (r is (RecurrenceRule?,)) return r;
    if (r == 'custom') {
      final custom = await Dialogs.sheet<RecurrenceRule>(
        _CustomRecurrence(
          initial: current ?? RecurrenceRule(frequency: RecurrenceFrequency.weekly, start: s),
        ),
      );
      return custom == null ? null : (custom,);
    }
    return null;
  }
}

class _CustomRecurrence extends StatefulWidget {
  const _CustomRecurrence({required this.initial});
  final RecurrenceRule initial;
  @override
  State<_CustomRecurrence> createState() => _CustomRecurrenceState();
}

class _CustomRecurrenceState extends State<_CustomRecurrence> {
  late RecurrenceFrequency freq = widget.initial.frequency;
  late int interval = widget.initial.interval;
  late Set<int> days = {
    ...widget.initial.weekdays.isEmpty ? {widget.initial.start.weekday} : widget.initial.weekdays,
  };
  late LocalDate start = widget.initial.start;
  late LocalDate? until = widget.initial.until;
  late int? count = widget.initial.count;

  RecurrenceRule get rule => RecurrenceRule(
    frequency: freq,
    start: start,
    interval: interval,
    weekdays: freq == RecurrenceFrequency.weekly ? days : const {},
    until: until,
    count: count,
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weekStart = Get.find<SettingsService>().weekStart.value;
    final order = [for (var i = 0; i < 7; i++) (weekStart - 1 + i) % 7 + 1];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('repeat_custom'.tr.replaceAll('…', ''), style: context.text.titleLarge),
          const SizedBox(height: Gap.lg),
          Row(
            children: [
              Text('repeat_every'.tr, style: context.text.bodyLarge),
              const SizedBox(width: Gap.md),
              IconButton.outlined(
                onPressed: interval > 1 ? () => setState(() => interval--) : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              SizedBox(
                width: 40,
                child: Text('$interval', textAlign: TextAlign.center, style: context.text.titleLarge),
              ),
              IconButton.outlined(
                onPressed: interval < 99 ? () => setState(() => interval++) : null,
                icon: const Icon(Icons.add_rounded),
              ),
              const SizedBox(width: Gap.md),
              DropdownButton<RecurrenceFrequency>(
                value: freq,
                underline: const SizedBox.shrink(),
                onChanged: (v) => setState(() => freq = v!),
                items: [
                  for (final f in RecurrenceFrequency.values)
                    DropdownMenuItem(
                      value: f,
                      child: Text(switch (f) {
                        RecurrenceFrequency.daily => 'repeat_days'.tr,
                        RecurrenceFrequency.weekly => 'repeat_weeks'.tr,
                        RecurrenceFrequency.monthly => 'repeat_months'.tr,
                        RecurrenceFrequency.yearly => 'repeat_years'.tr,
                      }),
                    ),
                ],
              ),
            ],
          ),
          if (freq == RecurrenceFrequency.weekly) ...[
            const SizedBox(height: Gap.lg),
            Text('repeat_on'.tr, style: context.text.labelMedium),
            const SizedBox(height: Gap.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final d in order)
                  Semantics(
                    selected: days.contains(d),
                    button: true,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        days.contains(d) ? (days.length > 1 ? days.remove(d) : null) : days.add(d);
                      }),
                      child: AnimatedContainer(
                        duration: Motion.fast,
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: days.contains(d) ? t.accent : t.sunken,
                        ),
                        child: Text(
                          Fmt.weekdayNarrow(d),
                          style: context.text.labelLarge?.copyWith(color: days.contains(d) ? Colors.white : t.ink),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: Gap.lg),
          Text('repeat_ends'.tr, style: context.text.labelMedium),
          RadioGroup<int>(
            groupValue: until != null ? 1 : (count != null ? 2 : 0),
            onChanged: (v) async {
              if (v == 0) {
                setState(() {
                  until = null;
                  count = null;
                });
              }
              if (v == 1) {
                final d = await showDatePicker(
                  context: context,
                  initialDate: start.addDays(30).toDateTime(),
                  firstDate: start.toDateTime(),
                  lastDate: DateTime(start.year + 20),
                );
                if (d != null) {
                  setState(() {
                    until = LocalDate.fromDateTime(d);
                    count = null;
                  });
                }
              }
              if (v == 2) {
                setState(() {
                  count = 10;
                  until = null;
                });
              }
            },
            child: Column(
              children: [
                RadioListTile<int>(value: 0, contentPadding: EdgeInsets.zero, title: Text('repeat_never'.tr)),
                RadioListTile<int>(
                  value: 1,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    until == null ? 'repeat_on_date'.tr : '${'repeat_on_date'.tr} · ${Fmt.relativeDate(until!)}',
                  ),
                ),
                RadioListTile<int>(
                  value: 2,
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Text('repeat_after'.tr),
                      if (count != null) ...[
                        IconButton(
                          onPressed: count! > 1 ? () => setState(() => count = count! - 1) : null,
                          icon: const Icon(Icons.remove_rounded, size: 18),
                        ),
                        Text('$count'),
                        IconButton(
                          onPressed: () => setState(() => count = count! + 1),
                          icon: const Icon(Icons.add_rounded, size: 18),
                        ),
                      ],
                      Text(' ${'occurrences'.tr}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.md),
          Text(Fmt.recurrence(rule), style: context.text.bodySmall),
          const SizedBox(height: Gap.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Get.back(result: rule),
              child: Text('done'.tr),
            ),
          ),
        ],
      ),
    );
  }
}
