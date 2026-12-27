import 'package:flutter/foundation.dart';
import 'database.dart';
import 'models.dart';
import 'entry.dart';
import 'snapshot.dart';
import 'backup_cipher.dart';
import 'day_architect.dart';

class PlannerController extends ChangeNotifier {
  PlannerController(this.store);
  final PlannerStore store;
  List<PlannerTask> _tasks = [];
  List<PlannerEntry> _entries = [];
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

  List<PlannerEntry> entries(EntryKind kind) => List.unmodifiable(_entries.where((e) =>
      e.workspace == preferences.workspace && e.kind == kind).toList()..sort((a,b) {
        final date = b.day.compareTo(a.day);
        return date == 0 ? a.title.compareTo(b.title) : date;
      }));

  Future<void> saveEntry(PlannerEntry entry) async {
    if (entry.workspace != preferences.workspace) throw StateError('Workspace changed; retry');
    if (entry.title.trim().isEmpty || DateTime.tryParse(entry.day) == null ||
        !entry.value.isFinite || !entry.target.isFinite || entry.value < 0 || entry.target < 0 ||
        entry.attachment.length > 2800000) throw ArgumentError('Invalid planner entry');
    PlannerSnapshot.validateEntry(entry);
    final old = _entries.where((e) => e.id == entry.id).toList();
    if (old.isNotEmpty && (old.first.workspace != entry.workspace || old.first.kind != entry.kind)) {
      throw StateError('Record identity cannot change');
    }
    final updated = entry.copyWith(updatedAt: DateTime.now().toUtc().toIso8601String());
    await store.writeEntry(updated);
    _entries = [..._entries.where((e) => e.id != entry.id), updated];
    notifyListeners();
  }

  Future<void> removeEntry(PlannerEntry entry) async {
    if (entry.workspace != preferences.workspace || _entries.any((e) => e.id == entry.id && (e.workspace != entry.workspace || e.kind != entry.kind))) throw StateError('Workspace changed');
    await store.deleteEntry(entry.id);
    _entries = _entries.where((e) => e.id != entry.id).toList();
    notifyListeners();
  }

  Future<void> logHabit(PlannerEntry habit, DateTime day) async {
    if (habit.kind != EntryKind.habits || !habitScheduled(habit, day)) return;
    final key = dayKey(day);
    final logs = habit.logs.toSet();
    if (!logs.add(key)) logs.remove(key);
    await saveEntry(habit.copyWith(logs: logs.toList()..sort()));
  }

  Future<void> convertInbox(PlannerEntry entry) async {
    if (entry.kind != EntryKind.inbox || entry.workspace != preferences.workspace) throw StateError('Invalid inbox record');
    final id = 'inbox-${entry.id}';
    if (!_tasks.any((task) => task.id == id)) {
      await saveTask(PlannerTask(id: id, workspace: entry.workspace, title: entry.title, day: entry.day, notes: entry.detail));
    }
    await saveEntry(entry.copyWith(state: 'done'));
  }

  Future<void> load() async {
    preferences = await store.readPreferences();
    await store.runAutomations(preferences.workspace,DateTime.now());
    _tasks = await store.readTasks();
    _entries = await store.readEntries();
    notifyListeners();
  }

  Future<int> runTodayAutomations() async{
    final added=await store.runAutomations(preferences.workspace,DateTime.now());
    _tasks=await store.readTasks();_entries=await store.readEntries();notifyListeners();
    return added;
  }

  Future<bool> undoTodayAutomation(PlannerEntry entry) async{
    if(entry.workspace!=preferences.workspace)throw StateError('Workspace changed.');
    final undone=await store.undoAutomation(preferences.workspace,entry.id,DateTime.now());
    _tasks=await store.readTasks();notifyListeners();
    return undone;
  }

  void _verifyWorkspace(PlannerTask task) {
    if (task.workspace != preferences.workspace ||
        _tasks.any((current) => current.id == task.id && current.workspace != task.workspace)) {
      throw StateError('Workspace changed; retry');
    }
  }

  Future<String> exportEncrypted(String passphrase) async {
    final snapshot = await store.readSnapshot();
    PlannerSnapshot.validateTasks(snapshot.tasks);
    PlannerSnapshot.validateEntries(snapshot.entries);
    return BackupCipher.encrypt(snapshot.toMap(), passphrase);
  }

  Future<PlannerSnapshot> unlockBackup(String envelope, String passphrase) async =>
      PlannerSnapshot.fromMap(await BackupCipher.decrypt(envelope, passphrase));

  Future<int> importBackup(PlannerSnapshot snapshot) async {
    final added = await store.importSnapshot(snapshot);
    await load();
    return added;
  }

  Future<void> applyDayPlan(DayPlan plan,Set<String> selected) async{
    await store.applyDayPlan(preferences.workspace,plan,selected);
    _tasks=await store.readTasks();notifyListeners();
  }

  Future<void> saveTask(PlannerTask task) async {
    _verifyWorkspace(task);
    if (DateTime.tryParse(task.day) == null || task.startMinutes < -1 || task.startMinutes > 1439 ||
        task.durationMinutes < 1 || task.durationMinutes > 1440 || task.reminderMinutes < -1) {
      throw ArgumentError('Invalid scheduled time');
    }
    if (task.title.trim().isEmpty) throw ArgumentError('Task title is required');
    PlannerSnapshot.validateTask(task);
    final top = tasks.where((t) => t.id != task.id && t.day == task.day && t.priority == Priority.top).length;
    if (task.priority == Priority.top && top >= 3) throw StateError('Only three top priorities per day');
    await store.writeTask(task);
    _tasks = [..._tasks.where((t) => t.id != task.id), task];
    notifyListeners();
  }

  Future<void> toggleTask(PlannerTask task, bool done) async {
    _verifyWorkspace(task);
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index < 0) throw StateError('Task no longer exists');
    final current = _tasks[index];
    if (current.done == done) return;
    final changed = current.copyWith(done: done, completedAt: done ? DateTime.now().toUtc().toIso8601String() : '');
    final updates = <PlannerTask>[changed];
    if (done) {
      final anchor = current.monthlyDay > 0 ? current.monthlyDay : DateTime.parse(current.day).day;
      final next = nextOccurrence(DateTime.parse(current.day), current.recurrence, monthlyDay: anchor);
      if (next != null) {
        final day = dayKey(next);
        final series = current.seriesId.isEmpty ? current.id : current.seriesId;
        final id = '$series-$day';
        if (!_tasks.any((t) => t.id == id)) {
          final tops = tasks.where((t) => t.day == day && t.priority == Priority.top).length;
          updates.add(current.copyWith(id: id, day: day, seriesId: series, done: false, monthlyDay: current.recurrence == Recurrence.monthly ? anchor : 0,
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

  Future<int> importCalendar(Workspace workspace,List<PlannerTask> tasks) async {
    if(preferences.workspace!=workspace)throw StateError('Workspace changed.');
    final count=await store.importCalendar(workspace,tasks);
    _tasks=await store.readTasks();
    notifyListeners();
    return count;
  }

  Future<void> applyCalendarReview(Workspace workspace,PlannerTask? expected,PlannerTask updated) async {
    if(preferences.workspace!=workspace)throw StateError('Workspace changed.');
    await store.applyCalendarReview(workspace,expected,updated);
    _tasks=await store.readTasks();
    notifyListeners();
  }

  Future<void> removeTask(PlannerTask task) async {
    _verifyWorkspace(task);
    await store.deleteTask(task.id);
    _tasks = _tasks.where((t) => t.id != task.id).toList();
    notifyListeners();
  }

  Future<void> eraseLocalRecords(PlannerSnapshot expected) async {
    await store.eraseLocalRecords(expected);
    _tasks=[];
    _entries=[];
    notifyListeners();
  }

  Future<void> updatePreferences(Preferences value) async {
    final changedWorkspace=preferences.workspace!=value.workspace;
    await store.writePreferences(value);
    preferences = value;
    if(changedWorkspace){await store.runAutomations(value.workspace,DateTime.now());_tasks=await store.readTasks();_entries=await store.readEntries();}
    notifyListeners();
  }
}
