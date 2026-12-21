import 'package:get/get.dart';

import '../features/attachments/files_view.dart';
import '../features/authentication/account_view.dart';
import '../features/data_portability/backup_view.dart';
import '../features/model_management/models_view.dart';
import '../features/notes/note_editor_view.dart';
import '../features/notes/trash_archive_view.dart';
import '../features/notifications/reminders_view.dart';
import '../features/onboarding/onboarding_view.dart';
import '../features/organization/pickers.dart';
import '../features/purchases/media_sync_view.dart';
import '../features/recurring_tasks/routines_view.dart';
import '../features/search/search_view.dart';
import '../features/settings/settings_view.dart';
import '../features/shell/home_shell.dart';
import '../features/tasks/task_detail_view.dart';
import '../features/voice_recording/capture_result_view.dart';
import '../features/voice_recording/capture_view.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static final pages = <GetPage<dynamic>>[
    GetPage(name: Routes.onboarding, page: () => const OnboardingView()),
    GetPage(name: Routes.home, page: () => const HomeShell()),
    GetPage(name: Routes.note, page: () => const NoteEditorView(), transition: Transition.cupertino),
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
    GetPage(name: Routes.models, page: () => const ModelsView()),
    GetPage(name: Routes.search, page: () => const SearchView(), transition: Transition.fadeIn),
    GetPage(name: Routes.organize, page: () => const OrganizeView()),
    GetPage(name: Routes.files, page: () => const FilesView()),
    GetPage(name: Routes.settings, page: () => const SettingsView()),
    GetPage(name: Routes.backup, page: () => const BackupView()),
    GetPage(name: Routes.account, page: () => const AccountView()),
    GetPage(name: Routes.purchase, page: () => const MediaSyncView()),
    GetPage(name: Routes.trash, page: () => const TrashView()),
    GetPage(name: Routes.archive, page: () => const ArchiveView()),
    GetPage(name: Routes.reminders, page: () => const RemindersView()),
  ];
}
