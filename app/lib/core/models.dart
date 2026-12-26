import 'dart:math';

enum Workspace { personal, business, student, family }

enum Priority { normal, high, top }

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
  });

  final String id;
  final Workspace workspace;
  final String title;
  final String day;
  final String notes;
  final bool done;
  final Priority priority;

  PlannerTask copyWith({
    String? title,
    String? day,
    String? notes,
    bool? done,
    Priority? priority,
  }) => PlannerTask(
    id: id,
    workspace: workspace,
    title: title ?? this.title,
    day: day ?? this.day,
    notes: notes ?? this.notes,
    done: done ?? this.done,
    priority: priority ?? this.priority,
  );

  Map<String, Object?> toMap() => {
    'id': id, 'workspace': workspace.name, 'title': title,
    'day': day, 'notes': notes, 'done': done, 'priority': priority.name,
  };

  factory PlannerTask.fromMap(Map<String, Object?> map) => PlannerTask(
    id: map['id'] as String,
    workspace: Workspace.values.byName(map['workspace'] as String),
    title: map['title'] as String,
    day: map['day'] as String,
    notes: map['notes'] as String? ?? '',
    done: map['done'] as bool? ?? false,
    priority: Priority.values.byName(map['priority'] as String? ?? 'normal'),
  );
}

class Preferences {
  const Preferences({this.workspace = Workspace.personal, this.language = 'en', this.theme = 'system'});
  final Workspace workspace;
  final String language;
  final String theme;

  Preferences copyWith({Workspace? workspace, String? language, String? theme}) =>
      Preferences(workspace: workspace ?? this.workspace, language: language ?? this.language, theme: theme ?? this.theme);

  Map<String, Object?> toMap() => {'workspace': workspace.name, 'language': language, 'theme': theme};

  factory Preferences.fromMap(Map<String, Object?> map) => Preferences(
    workspace: Workspace.values.byName(map['workspace'] as String? ?? 'personal'),
    language: map['language'] as String? ?? 'en',
    theme: map['theme'] as String? ?? 'system',
  );
}
