import 'dart:convert';
import 'models.dart';
import 'entry.dart';
import 'ink.dart';
import 'automation.dart';

/// Versioned snapshot, independent of encryption and the transport layer.
class PlannerSnapshot {
  PlannerSnapshot(List<PlannerTask> tasks, [List<PlannerEntry> entries = const []])
      : tasks = List.unmodifiable(tasks), entries = List.unmodifiable(entries);
  final List<PlannerTask> tasks;
  final List<PlannerEntry> entries;
  static const schema = 3;
  static const maxTasks = 10000;

  Map<String, Object?> toMap() => {
    'schema': schema,
    'tasks': tasks.map((task) => task.toMap()).toList(),
    'entries': entries.map((entry) => entry.toMap()).toList(),
  };

  static bool _validDay(String value) {
    final date = DateTime.tryParse(value);
    return date != null && date.year >= 2000 && date.year <= 2100 && dayKey(date) == value;
  }

  static void validateTask(PlannerTask task) {
    if (task.id.isEmpty || task.id.length > 128 || task.title.trim().isEmpty ||
        task.title.length > 160 || task.notes.length > 2000 || !_validDay(task.day) ||
        task.startMinutes < -1 || task.startMinutes > 1439 ||
        task.durationMinutes < 1 || task.durationMinutes > 1440 ||
        task.reminderMinutes < -1 || task.reminderMinutes > 10080 ||
        task.additionalReminders.length>4 || task.additionalReminders.any((v)=>v<0||v>10080) ||
        task.reminderOffsets.toSet().length!=task.reminderOffsets.length ||
        (task.additionalReminders.isNotEmpty&&task.reminderMinutes<0) || task.monthlyDay < 0 || task.monthlyDay > 31 ||
        task.seriesId.length > 128 || task.projectId.length > 128 || task.subtasks.length > 500 ||
        (task.completedAt.isNotEmpty && DateTime.tryParse(task.completedAt) == null)) {
      throw const FormatException('Invalid task data.');
    }
    final subIds = <String>{};
    for (final item in task.subtasks) {
      if (item.id.isEmpty || item.id.length > 128 || item.text.trim().isEmpty ||
          item.text.length > 160 || !subIds.add(item.id)) {
        throw const FormatException('Invalid subtask data.');
      }
    }
  }

  static void validateTasks(Iterable<PlannerTask> tasks) {
    final ids = <String>{};
    final tops = <String,int>{};
    for (final task in tasks) {
      validateTask(task);
      if (!ids.add(task.id) || ids.length > maxTasks) throw const FormatException('Duplicate or too many tasks.');
      if (task.priority == Priority.top) {
        final key = '${task.workspace.name}:${task.day}';
        final count = (tops[key] ?? 0) + 1;
        if (count > 3) throw const FormatException('Too many top priorities for a day.');
        tops[key] = count;
      }
    }
  }

  factory PlannerSnapshot.fromMap(Map<String,Object?> data) {
    if (![1, 2, schema].contains(data['schema']) || data.keys.any((key) => !['schema','tasks','entries'].contains(key))) {
      throw const FormatException('Unsupported snapshot schema.');
    }
    final list = data['tasks'];
    if (list is! List || list.length > maxTasks) throw const FormatException('Invalid snapshot size.');
    final tasks = <PlannerTask>[];
    try {
      for (final value in list) {
        if (value is! Map) throw const FormatException('Invalid record.');
        final map = Map<String,Object?>.from(value);
        for (final key in ['startMinutes','durationMinutes','reminderMinutes','monthlyDay']) {
          if (map[key] != null && map[key] is! int) throw const FormatException('Invalid integer field.');
        }
        final task = PlannerTask.fromMap(map);
        if (map.keys.any((key) => !task.toMap().containsKey(key))) {
          throw const FormatException('Unknown task field.');
        }
        tasks.add(task);
      }
      validateTasks(tasks);
      final rawEntries = data['entries'] ?? (data['schema'] == 1 ? const [] : null);
      if (rawEntries is! List || rawEntries.length > maxTasks) throw const FormatException('Invalid entries.');
      final entries = <PlannerEntry>[];
      for (final raw in rawEntries) {
        if (raw is! Map) throw const FormatException('Invalid entry.');
        final map = Map<String,Object?>.from(raw);
        final entry = PlannerEntry.fromMap(map);
        if (map.keys.any((key) => !entry.toMap().containsKey(key))) throw const FormatException('Unknown entry field.');
        entries.add(entry);
      }
      validateEntries(entries);
      return PlannerSnapshot(tasks, entries);
    } catch (_) {
      throw const FormatException('Invalid or incompatible snapshot contents.');
    }
  }

  static void validateEntry(PlannerEntry entry) {
    if(entry.kind==EntryKind.memories){
      if(entry.attachment.isEmpty||entry.attachment.length>2800000)throw const FormatException('Invalid memory photo.');
      final bytes=base64Decode(entry.attachment);
      if(bytes.length<4||bytes[0]!=255||bytes[1]!=216||bytes[bytes.length-2]!=255||bytes.last!=217)throw const FormatException('Invalid memory photo.');
    }
    if (entry.kind == EntryKind.notebook) InkPage.decode(entry.attachment);
    if (entry.kind == EntryKind.automations) AutomationRule.validate(entry);
    if (entry.alertMinute < -1 || entry.alertMinute > 1439 ||
        (entry.alertMinute>=0 && ![EntryKind.habits,EntryKind.countdowns].contains(entry.kind)) ||
        entry.id.isEmpty || entry.id.length > 128 || entry.title.trim().isEmpty ||
        entry.title.length > 160 || !_validDay(entry.day) || entry.detail.length > 4000 ||
        entry.category.length > 128 || entry.state.length > 64 || entry.unit.length > 12 ||
        entry.relatedId.length > 128 || entry.attachment.length > 2800000 ||
        !entry.value.isFinite || !entry.target.isFinite || entry.value < 0 || entry.target < 0 ||
        entry.checklist.length > 500 || entry.logs.length > 36600 ||
        (entry.updatedAt.isNotEmpty && DateTime.tryParse(entry.updatedAt) == null)) {
      throw const FormatException('Invalid entry data.');
    }
    final subIds = <String>{};
    for (final item in entry.checklist) {
      if (item.id.isEmpty || item.id.length > 128 || item.text.trim().isEmpty ||
          item.text.length > 160 || !subIds.add(item.id)) throw const FormatException('Invalid checklist.');
    }
    if (entry.logs.any((day) => !_validDay(day)) || entry.logs.toSet().length != entry.logs.length) {
      throw const FormatException('Invalid log dates.');
    }
  }

  static void validateEntries(Iterable<PlannerEntry> entries) {
    final ids = <String>{};
    for (final entry in entries) {
      validateEntry(entry);
      if (!ids.add(entry.id) || ids.length > maxTasks) throw const FormatException('Duplicate or too many entries.');
    }
  }

  List<PlannerEntry> entryAdditionsTo(List<PlannerEntry> existing) {
    validateEntries(entries);
    final byId = {for (final entry in existing) entry.id: entry};
    final additions = <PlannerEntry>[];
    for (final entry in entries) {
      final previous = byId[entry.id];
      if (previous == null) {
        additions.add(entry);
      } else if (jsonEncode(previous.toMap()) != jsonEncode(entry.toMap())) {
        throw const FormatException('Backup conflicts with an existing entry. No data was changed.');
      }
    }
    validateEntries([...existing, ...additions]);
    return additions;
  }

  /// Existing data is left untouched on conflict. No silent overwrite or delete.
  List<PlannerTask> additionsTo(List<PlannerTask> existing) {
    validateTasks(tasks);
    final byId = {for (final task in existing) task.id: task};
    final additions = <PlannerTask>[];
    for (final task in tasks) {
      final previous = byId[task.id];
      if (previous == null) {
        additions.add(task);
      } else if (jsonEncode(previous.toMap()) != jsonEncode(task.toMap())) {
        throw const FormatException('Backup conflicts with an existing task. No data was changed.');
      }
    }
    validateTasks([...existing, ...additions]);
    return additions;
  }
}
