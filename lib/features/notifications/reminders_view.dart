import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/notify_kind.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand_mark.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/illustrations.dart';
import '../../core/widgets/paper.dart';
import '../../data/database/app_database.dart';
import '../../domain/entities/entities.dart';
import 'notification_service.dart';

/// Upcoming scheduled reminders (the next 14-day window).
class RemindersView extends StatelessWidget {
  const RemindersView({super.key});

  @override
  Widget build(BuildContext context) {
    final ns = Get.find<NotificationService>();
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text('reminders'.tr)),
      body: FutureBuilder<List<ScheduledNotificationRow>>(
        future: ns.rescheduleAll().then((_) => ns.upcoming()),
        builder: (context, snap) {
          if (!snap.hasData) return const BrandLoader();
          final rows = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(Gap.xl),
            children: [
              Obx(
                () => ns.permissionGranted.value == false
                    ? MarginCard(
                        railColor: t.warning,
                        child: Row(
                          children: [
                            Expanded(child: Text('notif_denied'.tr)),
                            TextButton(onPressed: ns.requestPermission, child: Text('continue'.tr)),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (rows.isEmpty)
                EmptyState(compact: true, illustration: Illustration.reminders, title: 'reminders_empty'.tr, body: '')
              else
                for (final r in rows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: t.accentSoft,
                      child: Icon(
                        r.kind == NotifyKind.notes.name ? Icons.sticky_note_2_outlined : Icons.alarm_rounded,
                        color: t.accent,
                      ),
                    ),
                    title: AutoDirText(r.title, maxLines: 1),
                    subtitle: Text(
                      '${Fmt.relativeDate(LocalDate.fromDateTime(r.fireAt.toLocal()))} · ${Fmt.time(r.fireAt.toLocal())}',
                    ),
                    onTap: r.entityId == null ? null : () => ns.handlePayload(r.payload),
                  ),
            ],
          );
        },
      ),
    );
  }
}
