import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/entry.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/ui/execution_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test('module records persist and are scoped to a workspace', () async {
    final store = PlannerStore(await newDatabaseFactoryMemory().openDatabase('modules'));
    final c = PlannerController(store);
    await c.load();
    final goal = PlannerEntry(id: newId(), workspace: Workspace.personal, kind: EntryKind.goals,
      title: 'Read 10 books', day: '2027-01-01', value: 5, target: 10);
    await c.saveEntry(goal);
    expect(c.entries(EntryKind.goals).single.progress, 0.5);
    final restored = PlannerController(store);
    await restored.load();
    expect(restored.entries(EntryKind.goals).single.title, 'Read 10 books');
    await c.updatePreferences(const Preferences(workspace: Workspace.business));
    expect(c.entries(EntryKind.goals), isEmpty);
    await expectLater(c.saveEntry(goal), throwsStateError);
    c.dispose(); restored.dispose(); await store.close();
  });

  test('habit logs and streak account for scheduled weekdays', () async {
    final store = PlannerStore(await newDatabaseFactoryMemory().openDatabase('habits'));
    final c = PlannerController(store);
    await c.load();
    final habit = PlannerEntry(id: newId(),workspace: Workspace.personal, kind: EntryKind.habits,
      title: 'Walk', day: '2027-01-01', category: 'weekdays', logs: const ['2027-01-01']);
    await c.saveEntry(habit);
    expect(habitStreak(c.entries(EntryKind.habits).single, DateTime(2027,1,4)), 1);
    await c.logHabit(c.entries(EntryKind.habits).single, DateTime(2027,1,4));
    expect(habitStreak(c.entries(EntryKind.habits).single, DateTime(2027,1,4)), 2);
    await c.logHabit(c.entries(EntryKind.habits).single, DateTime(2027,1,4));
    expect(c.entries(EntryKind.habits).single.logs, ['2027-01-01']);
    c.dispose(); await store.close();
  });

  test('inbox conversion is repeatable without creating duplicate tasks', () async {
    final store = PlannerStore(await newDatabaseFactoryMemory().openDatabase('inbox'));
    final c = PlannerController(store); await c.load();
    final entry = PlannerEntry(id: newId(), workspace: Workspace.personal, kind: EntryKind.inbox, title: 'Follow up', day: '2027-01-01');
    await c.saveEntry(entry);
    await c.convertInbox(entry);
    await c.convertInbox(entry);
    expect(c.tasks.length, 1);
    expect(c.entries(EntryKind.inbox).single.state, 'done');
    c.dispose(); await store.close();
  });

  test('finance totals isolate currencies and month', () {
    PlannerEntry finance(String unit, String category, double value, String day) => PlannerEntry(id: newId(), workspace: Workspace.personal, kind: EntryKind.finance, title: category, day: day, unit: unit, category: category, value: value);
    final totals = financeTotals([
      finance('INR','income',100,'2027-01-01'), finance('INR','expense',20,'2027-01-02'),
      finance('USD','income',10,'2027-01-01'), finance('INR','expense',80,'2027-02-01'),
    ], month:'2027-01');
    expect(totals['INR']!['expense'],20);
    expect(totals['USD']!['income'],10);
  });

  test('focus remaining time derives from deadline and persisted pause', () {
    final entry = PlannerEntry(id: 'f', workspace: Workspace.personal, kind: EntryKind.focusHistory,
      title: 'Focus', day: '2027-01-01', state: 'running', category: 'focus', value: 1500,
      detail: '2027-01-01T09:25:00.000Z');
    expect(remainingFocus(entry, DateTime.utc(2027,1,1,9,20)),300);
    expect(remainingFocus(entry.copyWith(state:'paused', target:120),DateTime.utc(2027,1,2)),120);
    expect(remainingFocus(entry, DateTime.utc(2027,1,2)),0);
  });
}
