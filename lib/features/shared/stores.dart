import 'dart:async';

import 'package:collection/collection.dart';
import 'package:get/get.dart';

import '../../core/di/injector.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/task_planner.dart';

/// App-wide live view of tasks and routine completions. Several screens
/// (Today, Tasks, Calendar, Routines) read from this single subscription
/// instead of each opening their own database watchers.
class TaskStore extends GetxController {
  TaskStore() : _repo = sl<TaskRepository>();
  final TaskRepository _repo;

  final tasks = <TaskItem>[].obs;
  final completionKeys = <String>{}.obs;
  final loaded = false.obs;
  final today = LocalDate.today().obs;

  StreamSubscription<List<TaskItem>>? _tasksSub;
  StreamSubscription<List<OccurrenceCompletion>>? _compSub;
  Timer? _midnight;

  @override
  void onInit() {
    super.onInit();
    _tasksSub = _repo.watchTopLevel().listen((v) {
      tasks.assignAll(v);
      loaded.value = true;
    });
    _compSub = _repo.watchCompletions().listen((v) {
      completionKeys
        ..clear()
        ..addAll(v.map((c) => TaskPlanner.key(c.taskId, c.date)));
      completionKeys.refresh();
    });
    _scheduleMidnight();
  }

  /// Rolls "today" over at midnight so open screens re-bucket.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _midnight = Timer(next.difference(now), () {
      today.value = LocalDate.today();
      _scheduleMidnight();
    });
  }

  /// Called on app resume (timers don't run while suspended).
  void refreshToday() {
    final t = LocalDate.today();
    if (t != today.value) today.value = t;
    _scheduleMidnight();
  }

  TaskBuckets get buckets => TaskPlanner.bucket(tasks, completionKeys, today: today.value);

  /// In the order the user dragged them into; untouched ones keep the
  /// database's order.
  List<TaskItem> get routines =>
      tasks.where((t) => t.isRecurring && !t.isTrashed).toList().sortedBy<num>((t) => t.sortOrder);

  bool isOccurrenceDone(String taskId, LocalDate d) => completionKeys.contains(TaskPlanner.key(taskId, d));

  Future<void> toggle(TaskItem t) => _repo.setDone(t.id, !t.isDone);

  Future<void> toggleOccurrence(TaskItem t, LocalDate d) =>
      _repo.setOccurrenceDone(t.id, d, !isOccurrenceDone(t.id, d));

  @override
  void onClose() {
    _tasksSub?.cancel();
    _compSub?.cancel();
    _midnight?.cancel();
    super.onClose();
  }
}

class OrganizationStore extends GetxController {
  OrganizationStore() : repo = sl<OrganizationRepository>();
  final OrganizationRepository repo;

  final folders = <Folder>[].obs;
  final tags = <Tag>[].obs;
  StreamSubscription<List<Folder>>? _f;
  StreamSubscription<List<Tag>>? _t;

  Folder? folder(String? id) => id == null ? null : folders.firstWhereOrNull((f) => f.id == id);
  Tag? tag(String id) => tags.firstWhereOrNull((t) => t.id == id);

  @override
  void onInit() {
    super.onInit();
    _f = repo.watchFolders().listen(folders.assignAll);
    _t = repo.watchTags().listen(tags.assignAll);
  }

  @override
  void onClose() {
    _f?.cancel();
    _t?.cancel();
    super.onClose();
  }
}
