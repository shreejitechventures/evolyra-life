import 'package:flutter/foundation.dart';
import 'database.dart';
import 'models.dart';

class PlannerController extends ChangeNotifier {
  PlannerController(this.store);
  final PlannerStore store;
  List<PlannerTask> _tasks = [];
  Preferences preferences = const Preferences();

  List<PlannerTask> get tasks => List.unmodifiable(
    _tasks.where((t) => t.workspace == preferences.workspace).toList()
      ..sort((a, b) {
        if (a.done != b.done) return a.done ? 1 : -1;
        final date = a.day.compareTo(b.day);
        if (date != 0) return date;
        final time = a.startMinutes.compareTo(b.startMinutes);
        if (time != 0) return time;
        final priority = b.priority.index.compareTo(a.priority.index);
        return priority == 0 ? a.title.compareTo(b.title) : priority;
      }),
  );

  List<PlannerTask> get todayTasks => tasks.where((t) => t.day == dayKey(DateTime.now())).toList();

  Future<void> load() async {
    _tasks = await store.readTasks();
    preferences = await store.readPreferences();
    notifyListeners();
  }

  Future<void> saveTask(PlannerTask task) async {
    if (DateTime.tryParse(task.day) == null || task.startMinutes < -1 || task.startMinutes > 1439 ||
        task.durationMinutes < 1 || task.durationMinutes > 1440 || task.reminderMinutes < -1) {
      throw ArgumentError('Invalid scheduled time');
    }
    if (task.title.trim().isEmpty) throw ArgumentError('Task title is required');
    if (task.workspace != preferences.workspace) throw StateError('Workspace changed; retry');
    final top = tasks.where((t) => t.id != task.id && t.day == task.day && t.priority == Priority.top).length;
    if (task.priority == Priority.top && top >= 3) throw StateError('Only three top priorities per day');
    await store.writeTask(task);
    _tasks = [..._tasks.where((t) => t.id != task.id), task];
    notifyListeners();
  }

  Future<void> toggleTask(PlannerTask task, bool done) async {
    if (task.workspace != preferences.workspace) throw StateError('Workspace changed');
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index < 0) throw StateError('Task no longer exists');
    final current = _tasks[index];
    if (current.done == done) return;
    final changed = current.copyWith(done: done, completedAt: done ? DateTime.now().toUtc().toIso8601String() : '');
    final updates = <PlannerTask>[changed];
    if (done) {
      final next = nextOccurrence(DateTime.parse(current.day), current.recurrence);
      if (next != null) {
        final day = dayKey(next);
        final series = current.seriesId.isEmpty ? current.id : current.seriesId;
        final id = '$series-$day';
        if (!_tasks.any((t) => t.id == id)) {
          final tops = tasks.where((t) => t.day == day && t.priority == Priority.top).length;
          updates.add(current.copyWith(id: id, day: day, seriesId: series, done: false,
              completedAt: '', priority: current.priority == Priority.top && tops >= 3 ? Priority.high : current.priority,
              subtasks: current.subtasks.map((s) => s.copyWith(done: false)).toList()));
        }
      }
    }
    await store.writeTasks(updates);
    final ids = updates.map((t) => t.id).toSet();
    _tasks = [..._tasks.where((t) => !ids.contains(t.id)), ...updates];
    notifyListeners();
  }

  Future<void> removeTask(PlannerTask task) async {
    if (task.workspace != preferences.workspace) throw StateError('Workspace changed');
    await store.deleteTask(task.id);
    _tasks = _tasks.where((t) => t.id != task.id).toList();
    notifyListeners();
  }

  Future<void> updatePreferences(Preferences value) async {
    await store.writePreferences(value);
    preferences = value;
    notifyListeners();
  }
}
