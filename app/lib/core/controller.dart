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
    if (task.title.trim().isEmpty) throw ArgumentError('Task title is required');
    if (task.workspace != preferences.workspace) throw StateError('Workspace changed; retry');
    final top = tasks.where((t) => t.id != task.id && t.day == task.day && t.priority == Priority.top).length;
    if (task.priority == Priority.top && top >= 3) throw StateError('Only three top priorities per day');
    await store.writeTask(task);
    _tasks = [..._tasks.where((t) => t.id != task.id), task];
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
