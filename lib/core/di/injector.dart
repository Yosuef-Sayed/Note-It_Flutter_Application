import 'package:get/get.dart';
import 'package:get_it/get_it.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../data/repositories/counter_repository.dart';
import '../../data/repositories/flashcard_repository.dart';
import '../../data/repositories/note_repository_impl.dart';
import '../../data/repositories/other_repositories_impl.dart';
import '../../data/repositories/task_repository_impl.dart';
import '../../domain/repositories/repositories.dart';
import '../services/file_storage.dart';
import '../services/settings_service.dart';

/// Service locator for data-layer singletons (repositories, platform
/// services). GetX controllers resolve their dependencies from here, which
/// keeps them testable: tests register fakes in [sl].
final GetIt sl = GetIt.instance;

/// Registers the data layer and returns the stored key-value snapshot, so
/// startup needs a single query for settings, sync state and clock tools.
Future<Map<String, String>> configureDependencies({AppDatabase? database, FileStorage? files}) async {
  final db = database ?? AppDatabase.open();
  sl.registerSingleton<AppDatabase>(db, dispose: (d) => d.close());

  final kv = await db.allKv();
  final tracker = ChangeTracker(db)..apply(kv);
  sl.registerSingleton<ChangeTracker>(tracker);
  sl.registerLazySingleton<FileStorage>(() => files ?? FileStorage());

  sl.registerLazySingleton<NoteRepository>(() => NoteRepositoryImpl(db, tracker));
  sl.registerLazySingleton<TaskRepository>(() => TaskRepositoryImpl(db, tracker));
  sl.registerLazySingleton<OrganizationRepository>(() => OrganizationRepositoryImpl(db, tracker));
  sl.registerLazySingleton<AttachmentRepository>(() => AttachmentRepositoryImpl(db, sl<FileStorage>()));
  sl.registerLazySingleton<CaptureRepository>(() => CaptureRepositoryImpl(db));
  sl.registerLazySingleton<SearchRepository>(
    () => SearchRepositoryImpl(db, sl<NoteRepository>(), sl<TaskRepository>()),
  );

  sl.registerLazySingleton<FlashcardRepository>(() => FlashcardRepository(db, tracker));
  sl.registerLazySingleton<CounterRepository>(() => CounterRepository(db, tracker));

  // App-wide reactive services live in GetX so views can Obx() them.
  Get.put<SettingsService>(SettingsService(db).apply(kv), permanent: true);
  return kv;
}
