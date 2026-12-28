import 'package:get/get.dart';

import '../features/attachments/files_view.dart';
import '../features/clock/clock_view.dart';
import '../features/clock/pomodoro_view.dart';
import '../features/counters/counters_view.dart';
import '../features/authentication/account_view.dart';
import '../features/data_portability/backup_view.dart';
import '../features/flashcards/deck_view.dart';
import '../features/flashcards/flashcards_view.dart';
import '../features/flashcards/study_view.dart';
import '../features/home_widgets/widgets_view.dart';
import '../features/model_management/models_view.dart';
import '../features/notes/note_router.dart';
import '../features/notes/trash_archive_view.dart';
import '../features/notifications/notification_settings_view.dart';
import '../features/notifications/reminders_view.dart';
import '../features/onboarding/onboarding_view.dart';
import '../features/organization/organize_view.dart';
import '../features/privacy/private_space_view.dart';
import '../features/plans/plans_view.dart';
import '../features/recurring_tasks/routines_view.dart';
import '../features/scanner/scan_view.dart';
import '../features/search/search_view.dart';
import '../features/security/security_view.dart';
import '../features/settings/settings_view.dart';
import '../features/shell/home_shell.dart';
import '../features/tasks/matrix_view.dart';
import '../features/tasks/task_detail_view.dart';
import '../features/voice_recording/capture_result_view.dart';
import '../features/voice_recording/capture_view.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static final pages = <GetPage<dynamic>>[
    GetPage(name: Routes.onboarding, page: () => const OnboardingView()),
    GetPage(name: Routes.home, page: () => const HomeShell()),
    GetPage(name: Routes.note, page: () => const NoteRouter(), transition: Transition.cupertino),
    GetPage(name: Routes.task, page: () => const TaskDetailView(), transition: Transition.cupertino),
    GetPage(name: Routes.routines, page: () => const RoutinesView()),
    GetPage(
      name: Routes.capture,
      page: () => const CaptureView(),
      transition: Transition.downToUp,
      fullscreenDialog: true,
    ),
    GetPage(name: Routes.captureResult, page: () => const CaptureResultView()),
    GetPage(name: Routes.captures, page: () => const CapturesView()),
    GetPage(name: Routes.scan, page: () => const ScanView()),
    GetPage(name: Routes.models, page: () => const ModelsView()),
    GetPage(name: Routes.search, page: () => const SearchView(), transition: Transition.fadeIn),
    GetPage(name: Routes.organize, page: () => const OrganizeView()),
    GetPage(name: Routes.files, page: () => const FilesView()),
    GetPage(name: Routes.settings, page: () => const SettingsView()),
    GetPage(name: Routes.backup, page: () => const BackupView()),
    GetPage(name: Routes.account, page: () => const AccountView()),
    GetPage(name: Routes.purchase, page: () => const PlansView()),
    GetPage(name: Routes.widgets, page: () => const WidgetsView()),
    GetPage(name: Routes.trash, page: () => const TrashView()),
    GetPage(name: Routes.privateSpace, page: () => const PrivateSpaceView()),
    GetPage(name: Routes.archive, page: () => const ArchiveView()),
    GetPage(name: Routes.reminders, page: () => const RemindersView()),
    GetPage(name: Routes.security, page: () => const SecurityView()),
    GetPage(name: Routes.notifications, page: () => const NotificationSettingsView()),
    GetPage(name: Routes.flashcards, page: () => const FlashcardsView()),
    GetPage(name: Routes.clock, page: () => const ClockView()),
    GetPage(
      name: Routes.alarmRing,
      page: () => const AlarmRingView(),
      transition: Transition.fadeIn,
      fullscreenDialog: true,
    ),
    GetPage(name: Routes.pomodoro, page: () => const PomodoroView()),
    GetPage(name: Routes.counters, page: () => const CountersView()),
    GetPage(name: Routes.matrix, page: () => const MatrixView()),
    GetPage(name: Routes.deck, page: () => const DeckView(), transition: Transition.cupertino),
    GetPage(name: Routes.study, page: () => const StudyView(), transition: Transition.downToUp, fullscreenDialog: true),
  ];
}
