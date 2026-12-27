import 'dart:math';

enum Workspace { personal, business, student, family }

enum Priority { normal, high, top }

enum Recurrence { none, daily, weekdays, weekly, monthly }

DateTime? nextOccurrence(DateTime day, Recurrence recurrence, {int monthlyDay = 0}) {
  final local = DateTime(day.year, day.month, day.day);
  DateTime addDays(int days) => DateTime(local.year, local.month, local.day + days);
  switch (recurrence) {
    case Recurrence.none: return null;
    case Recurrence.daily: return addDays(1);
    case Recurrence.weekly: return addDays(7);
    case Recurrence.weekdays:
      var next = addDays(1);
      while (next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
        next = DateTime(next.year, next.month, next.day + 1);
      }
      return next;
    case Recurrence.monthly:
      final maxDay = DateTime(local.year, local.month + 2, 0).day;
      return DateTime(local.year, local.month + 1, min(monthlyDay > 0 ? monthlyDay : local.day, maxDay));
  }
}

class ChecklistItem {
  const ChecklistItem(this.id, this.text, this.done);
  final String id, text;
  final bool done;
  ChecklistItem copyWith({String? text, bool? done}) => ChecklistItem(id, text ?? this.text, done ?? this.done);
  Map<String, Object?> toMap() => {'id': id, 'text': text, 'done': done};
  factory ChecklistItem.fromMap(Map<String, Object?> m) => ChecklistItem(m['id'] as String, m['text'] as String, m['done'] as bool);
}


String newId() {
  final random = Random.secure();
  return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

String dayKey(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

class PlannerTask {
  const PlannerTask({
    required this.id,
    required this.workspace,
    required this.title,
    required this.day,
    this.notes = '',
    this.done = false,
    this.priority = Priority.normal,
    this.startMinutes = -1,
    this.durationMinutes = 30,
    this.reminderMinutes = -1,
    this.additionalReminders = const [],
    this.recurrence = Recurrence.none,
    this.monthlyDay = 0,
    this.seriesId = '',
    this.subtasks = const [],
    this.projectId = '',
    this.urgent = false,
    this.important = false,
    this.completedAt = '',

  });

  final String id;
  final Workspace workspace;
  final String title;
  final String day;
  final String notes;
  final bool done;
  final Priority priority;
  final int startMinutes, durationMinutes, reminderMinutes;
  final List<int> additionalReminders;
  List<int> get reminderOffsets => [if(reminderMinutes>=0)reminderMinutes,...additionalReminders]..sort();
  final Recurrence recurrence;
  final int monthlyDay;
  final String seriesId, projectId, completedAt;
  final List<ChecklistItem> subtasks;
  final bool urgent, important;


  PlannerTask copyWith({
    String? id,
    String? title,
    String? day,
    String? notes,
    bool? done,
    Priority? priority,
    int? startMinutes, int? durationMinutes, int? reminderMinutes, List<int>? additionalReminders,
    Recurrence? recurrence, int? monthlyDay, String? seriesId, String? projectId, String? completedAt,
    List<ChecklistItem>? subtasks, bool? urgent, bool? important,
  }) => PlannerTask(
    id: id ?? this.id,
    workspace: workspace,
    title: title ?? this.title,
    day: day ?? this.day,
    notes: notes ?? this.notes,
    done: done ?? this.done,
    priority: priority ?? this.priority,
    startMinutes: startMinutes ?? this.startMinutes,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    additionalReminders: additionalReminders ?? this.additionalReminders,
    recurrence: recurrence ?? this.recurrence,
    monthlyDay: monthlyDay ?? this.monthlyDay,
    seriesId: seriesId ?? this.seriesId,
    subtasks: subtasks ?? this.subtasks,
    projectId: projectId ?? this.projectId,
    urgent: urgent ?? this.urgent, important: important ?? this.important,
    completedAt: completedAt ?? this.completedAt,
  );

  Map<String, Object?> toMap() => {
    'id': id, 'workspace': workspace.name, 'title': title,
    'day': day, 'notes': notes, 'done': done, 'priority': priority.name,
    'startMinutes': startMinutes, 'durationMinutes': durationMinutes,
    'reminderMinutes': reminderMinutes, if(additionalReminders.isNotEmpty)'additionalReminders':additionalReminders, 'recurrence': recurrence.name, 'monthlyDay': monthlyDay,
    'seriesId': seriesId, 'subtasks': subtasks.map((s) => s.toMap()).toList(),
    'projectId': projectId, 'urgent': urgent, 'important': important, 'completedAt': completedAt,
  };

  factory PlannerTask.fromMap(Map<String, Object?> map) => PlannerTask(
    id: map['id'] as String,
    workspace: Workspace.values.byName(map['workspace'] as String),
    title: map['title'] as String,
    day: map['day'] as String,
    notes: map['notes'] as String? ?? '',
    done: map['done'] as bool? ?? false,
    priority: Priority.values.byName(map['priority'] as String? ?? 'normal'),
    startMinutes: (map['startMinutes'] as num?)?.toInt() ?? -1,
    durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 30,
    reminderMinutes: (map['reminderMinutes'] as num?)?.toInt() ?? -1,
    additionalReminders: (map['additionalReminders'] as List? ?? []).cast<int>().toList(),
    monthlyDay: (map['monthlyDay'] as num?)?.toInt() ?? 0,
    recurrence: Recurrence.values.byName(map['recurrence'] as String? ?? 'none'),
    seriesId: map['seriesId'] as String? ?? '',
    subtasks: (map['subtasks'] as List? ?? []).map((s) => ChecklistItem.fromMap(Map<String,Object?>.from(s as Map))).toList(),
    projectId: map['projectId'] as String? ?? '',
    urgent: map['urgent'] as bool? ?? false, important: map['important'] as bool? ?? false,
    completedAt: map['completedAt'] as String? ?? '',

  );
}

class Preferences {
  const Preferences({this.workspace = Workspace.personal, this.language = 'en', this.theme = 'system', this.sponsorsEnabled = true, this.deviceReminders=false,this.cover=0,this.mondayFirst=true});
  final Workspace workspace;
  final String language;
  final String theme;
  final bool sponsorsEnabled,deviceReminders;
  final int cover;
  final bool mondayFirst;

  Preferences copyWith({Workspace? workspace, String? language, String? theme, bool? sponsorsEnabled,bool? deviceReminders,int? cover,bool? mondayFirst}) =>
      Preferences(workspace: workspace ?? this.workspace, language: language ?? this.language, theme: theme ?? this.theme, sponsorsEnabled: sponsorsEnabled ?? this.sponsorsEnabled,deviceReminders:deviceReminders??this.deviceReminders,cover:cover??this.cover,mondayFirst:mondayFirst??this.mondayFirst);

  Map<String, Object?> toMap() => {'workspace': workspace.name, 'language': language, 'theme': theme, 'sponsorsEnabled': sponsorsEnabled,'deviceReminders':deviceReminders,'cover':cover,'mondayFirst':mondayFirst};

  factory Preferences.fromMap(Map<String, Object?> map) => Preferences(
    workspace: Workspace.values.byName(map['workspace'] as String? ?? 'personal'),
    language: map['language'] as String? ?? 'en',
    theme: map['theme'] as String? ?? 'system',
    sponsorsEnabled: map['sponsorsEnabled'] as bool? ?? true,
    deviceReminders:map['deviceReminders'] as bool? ?? false,
    cover:(map['cover'] as int? ?? 0).clamp(0,7).toInt(),
    mondayFirst:map['mondayFirst'] as bool? ?? true,
  );
}
