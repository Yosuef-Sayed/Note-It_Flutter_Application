import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../core/services/notify_kind.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/toast.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../notifications/notification_service.dart';
import '../tasks/widgets/task_pickers.dart';

/// "Remind me of this note": a few likely moments, or any other.
abstract final class NoteReminder {
  static bool isSet(Note n) => n.remindAt?.isAfter(DateTime.now()) ?? false;

  static String describe(DateTime at) => '${Fmt.relativeDate(LocalDate.fromDateTime(at))} · ${Fmt.time(at)}';

  /// Moments worth offering at [now], soonest first.
  static List<(String, IconData, DateTime)> suggestions(DateTime now, {required int weekStart}) {
    final today = LocalDate.fromDateTime(now);
    var week = today.addDays(2);
    while (week.weekday != weekStart) {
      week = week.addDays(1);
    }
    return [
      ('in_an_hour', Icons.hourglass_bottom_rounded, now.add(const Duration(hours: 1))),
      if (now.hour < 18) ('this_evening', Icons.nights_stay_outlined, today.atMinute(19 * 60)),
      ('tomorrow_morning', Icons.wb_twilight_rounded, today.addDays(1).atMinute(9 * 60)),
      ('next_week', Icons.next_week_outlined, week.atMinute(9 * 60)),
    ];
  }

  static Future<void> choose(Note note) async {
    final picked = await Dialogs.sheet<Object>(
      Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('remind_me'.tr, style: context.text.titleLarge),
              subtitle: isSet(note) ? Text(describe(note.remindAt!)) : null,
            ),
            for (final (label, icon, at) in suggestions(
              DateTime.now(),
              weekStart: Get.find<SettingsService>().weekStart.value,
            ))
              ListTile(
                leading: Icon(icon),
                title: Text(label.tr),
                trailing: Text(describe(at), style: context.text.labelMedium),
                onTap: () => Get.back(result: at),
              ),
            ListTile(
              leading: const Icon(Icons.edit_calendar_outlined),
              title: Text('pick_date_time'.tr),
              onTap: () => Get.back(result: 'pick'),
            ),
            if (isSet(note))
              SheetAction(
                icon: Icons.notifications_off_outlined,
                label: 'remove_reminder'.tr,
                danger: true,
                onTap: () => Get.back(result: 'clear'),
              ),
            const SizedBox(height: Gap.md),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final repo = sl<NoteRepository>();
    if (picked == 'clear') return repo.setReminder(note.id, null);
    final at = picked is DateTime ? picked : await _pick(note.remindAt);
    if (at == null) return;
    if (!at.isAfter(DateTime.now())) return Toast.error('reminder_past'.tr);
    final ns = Get.find<NotificationService>(), settings = Get.find<SettingsService>();
    if (ns.permissionGranted.value != true) await ns.requestPermission();
    // Asking for one is reason enough to have them on.
    if (!settings.notifies(NotifyKind.notes)) await settings.setNotifies(NotifyKind.notes, true);
    await repo.setReminder(note.id, at);
    ns.permissionGranted.value == false ? Toast.error('notif_denied'.tr) : Toast.success(describe(at));
  }

  static Future<DateTime?> _pick(DateTime? current) async {
    final now = DateTime.now(), context = Get.context!;
    final from = current != null && current.isAfter(now) ? current : now.add(const Duration(hours: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: from,
      firstDate: now,
      lastDate: DateTime(now.year + 10),
    );
    if (day == null || !context.mounted) return null;
    final minute = await TaskPickers.time(context, initial: from.hour * 60 + from.minute);
    return minute == null ? null : LocalDate.fromDateTime(day).atMinute(minute);
  }
}
