import 'dart:io';

import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sembast/sembast_io.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test('task and preferences survive reopening the local database', () async {
    final directory = await Directory.systemTemp.createTemp('evolyra-test');
    final path = p.join(directory.path, 'planner.db');
    try {
      final first = PlannerController(PlannerStore(await databaseFactoryIo.openDatabase(path)));
      await first.load();
      final task = PlannerTask(id: newId(), workspace: Workspace.personal, title: 'Read', day: dayKey(DateTime.now()), priority: Priority.top);
      await first.saveTask(task);
      await first.saveTask(task.copyWith(done: true));
      await first.updatePreferences(const Preferences(language: 'gu', theme: 'dark'));
      await first.store.close();
      first.dispose();

      final second = PlannerController(PlannerStore(await databaseFactoryIo.openDatabase(path)));
      await second.load();
      expect(second.tasks.single.title, 'Read');
      expect(second.tasks.single.done, isTrue);
      expect(second.preferences.language, 'gu');
      expect(second.preferences.theme, 'dark');
      await second.store.close();
      second.dispose();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('workspaces are isolated in the application and writes are scoped', () async {
    final controller = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('workspaces')));
    await controller.load();
    final personal = PlannerTask(id: newId(), workspace: Workspace.personal, title: 'Personal', day: '2027-01-01');
    await controller.saveTask(personal);
    await controller.updatePreferences(const Preferences(workspace: Workspace.business));
    expect(controller.tasks, isEmpty);
    await expectLater(controller.saveTask(personal), throwsStateError);
    await controller.saveTask(PlannerTask(id: newId(), workspace: Workspace.business, title: 'Business', day: '2027-01-01'));
    expect(controller.tasks.single.title, 'Business');
    await controller.updatePreferences(const Preferences(workspace: Workspace.personal));
    expect(controller.tasks.single.title, 'Personal');
    await controller.store.close();
    controller.dispose();
  });

  test('daily top priorities are limited to three; blank task titles are rejected', () async {
    final controller = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('priorities')));
    await controller.load();
    PlannerTask task(String title) => PlannerTask(id: newId(), workspace: Workspace.personal, title: title, day: '2027-01-01', priority: Priority.top);
    for (var index = 0; index < 3; index++) { await controller.saveTask(task('Task $index')); }
    await expectLater(controller.saveTask(task('Fourth')), throwsStateError);
    await expectLater(controller.saveTask(task(' ')), throwsArgumentError);
    expect(controller.tasks.length, 3);
    await controller.removeTask(controller.tasks.first);
    expect(controller.tasks.length, 2);
    await controller.store.close();
    controller.dispose();
  });
  test('recurrence is deterministic and carries reset subtasks', () async {
    final controller = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('recurring')));
    await controller.load();
    final recurring = PlannerTask(
      id: newId(), workspace: Workspace.personal, title: 'Weekly review',
      day: '2027-01-01', recurrence: Recurrence.weekly,
      startMinutes: 540, durationMinutes: 30,
      subtasks: const [ChecklistItem('check', 'Review goals', true)],
    );
    await controller.saveTask(recurring);
    await controller.toggleTask(recurring, true);
    expect(controller.tasks.length, 2);
    final next = controller.tasks.singleWhere((task) => task.id != recurring.id);
    expect(next.day, '2027-01-08');
    expect(next.startMinutes, 540);
    expect(next.subtasks.single.done, isFalse);
    await controller.toggleTask(recurring, false);
    await controller.toggleTask(recurring, true);
    expect(controller.tasks.length, 2);
    expect(dayKey(nextOccurrence(DateTime(2027, 1, 1), Recurrence.weekdays)!), '2027-01-04');
    expect(dayKey(nextOccurrence(DateTime(2027, 1, 31), Recurrence.monthly)!), '2027-02-28');
    await controller.store.close();
    controller.dispose();
  });

}
