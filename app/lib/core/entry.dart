import 'models.dart';

enum EntryKind { goals, vision, habits, countdowns, projects, notes, journal, finance, health, learning, inbox, routines, clients, focusHistory, notebook, automations, memories, meals, grocery, lists, diary }

class PlannerEntry {
  const PlannerEntry({
    required this.id,
    required this.workspace,
    required this.kind,
    required this.title,
    required this.day,
    this.detail = '',
    this.category = '',
    this.state = 'active',
    this.value = 0,
    this.target = 0,
    this.unit = '',
    this.relatedId = '',
    this.checklist = const [],
    this.logs = const [],
    this.attachment = '',
    this.updatedAt = '',
    this.alertMinute = -1,
  });
  final String id, title, day, detail, category, state, unit, relatedId, attachment, updatedAt;
  final Workspace workspace;
  final int alertMinute;
  final EntryKind kind;
  final double value, target;
  final List<ChecklistItem> checklist;
  final List<String> logs;

  double get progress => target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble();
  PlannerEntry copyWith({
    String? title, String? day, String? detail, String? category, String? state,
    double? value, double? target, String? unit, String? relatedId,
    List<ChecklistItem>? checklist, List<String>? logs, String? attachment, String? updatedAt, int? alertMinute,
  }) => PlannerEntry(
    id: id, workspace: workspace, kind: kind, alertMinute:alertMinute??this.alertMinute, title: title ?? this.title,
    day: day ?? this.day, detail: detail ?? this.detail, category: category ?? this.category,
    state: state ?? this.state, value: value ?? this.value, target: target ?? this.target,
    unit: unit ?? this.unit, relatedId: relatedId ?? this.relatedId,
    checklist: checklist ?? this.checklist, logs: logs ?? this.logs,
    attachment: attachment ?? this.attachment, updatedAt: updatedAt ?? this.updatedAt,
  );
  Map<String, Object?> toMap() => {
    'id': id, 'workspace': workspace.name, 'kind': kind.name,
    if(alertMinute>=0)'alertMinute':alertMinute, 'title': title,
    'day': day, 'detail': detail, 'category': category, 'state': state,
    'value': value, 'target': target, 'unit': unit, 'relatedId': relatedId,
    'checklist': checklist.map((item) => item.toMap()).toList(),
    'logs': logs, 'attachment': attachment, 'updatedAt': updatedAt,
  };
  factory PlannerEntry.fromMap(Map<String, Object?> map) => PlannerEntry(
    id: map['id'] as String, alertMinute:map['alertMinute'] as int? ?? -1,
    workspace: Workspace.values.byName(map['workspace'] as String),
    kind: EntryKind.values.byName(map['kind'] as String),
    title: map['title'] as String, day: map['day'] as String,
    detail: map['detail'] as String? ?? '', category: map['category'] as String? ?? '',
    state: map['state'] as String? ?? 'active',
    value: (map['value'] as num?)?.toDouble() ?? 0,
    target: (map['target'] as num?)?.toDouble() ?? 0,
    unit: map['unit'] as String? ?? '', relatedId: map['relatedId'] as String? ?? '',
    checklist: (map['checklist'] as List? ?? []).map((v) => ChecklistItem.fromMap(Map<String,Object?>.from(v as Map))).toList(),
    logs: (map['logs'] as List? ?? []).cast<String>(), attachment: map['attachment'] as String? ?? '',
    updatedAt: map['updatedAt'] as String? ?? '',
  );
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year,b.month,b.day).difference(DateTime.utc(a.year,a.month,a.day)).inDays;

bool habitScheduled(PlannerEntry habit, DateTime date) {
  final start = DateTime.tryParse(habit.day);
  if (start != null && daysBetween(start, date) < 0) return false;
  if (habit.category == 'weekdays') return date.weekday <= DateTime.friday;
  if (habit.category == 'weekly') return start?.weekday == date.weekday;
  return true;
}

int habitStreak(PlannerEntry habit, DateTime today) {
  final logged = habit.logs.toSet();
  var date = dateOnly(today);
  if (habitScheduled(habit, date) && !logged.contains(dayKey(date))) {
    date = DateTime(date.year, date.month, date.day - 1);
  }
  var streak = 0;
  // A bounded loop also protects against malformed infinite historical recurrence.
  for (var i=0; i<36600; i++) {
    final start = DateTime.tryParse(habit.day);
    if (start != null && daysBetween(start, date) < 0) break;
    if (habitScheduled(habit, date)) {
      if (!logged.contains(dayKey(date))) break;
      streak++;
    }
    date = DateTime(date.year, date.month, date.day - 1);
  }
  return streak;
}

Map<String, Map<String,double>> financeTotals(List<PlannerEntry> entries, {String? month}) {
  final result = <String, Map<String,double>>{};
  for (final entry in entries.where((e) => e.kind == EntryKind.finance && (month == null || e.day.startsWith(month)))) {
    final totals = result.putIfAbsent(entry.unit, () => {'income': 0, 'expense': 0, 'budget': 0, 'savings': 0});
    if (totals.containsKey(entry.category)) {
      totals[entry.category] = totals[entry.category]! + entry.value;
    }
  }
  return result;
}
