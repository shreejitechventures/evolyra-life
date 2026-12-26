import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/entry.dart';
import 'package:evolyra_life/core/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

PlannerTask task(String id, {Workspace workspace = Workspace.personal, String title = 'Task'}) =>
    PlannerTask(id: id, workspace: workspace, title: title, day: '2027-01-01');

void main() {
  test('local erasure rejects stale review and forgets cloud merge base',()async{
    final store=PlannerStore(await newDatabaseFactoryMemory().openDatabase('erase'),accountKey:'vault');
    try{
      final original=PlannerSnapshot([task('a')]);
      await store.applySync('vault',PlannerSnapshot([]),original,'remote');
      await store.writeTask(task('b',workspace:Workspace.business));
      await expectLater(store.eraseLocalRecords(original),throwsStateError);
      expect((await store.readTasks()).length,2);
      expect(await store.syncCheckpoint('vault'),'remote');
      await store.eraseLocalRecords(await store.readSnapshot());
      expect(await store.readTasks(),isEmpty);
      expect(await store.syncCheckpoint('vault'),isNull);
    }finally{await store.close();}
  });
  test('snapshot contains both workspaces, and rejects invalid records', () {
    final snapshot = PlannerSnapshot([task('a'), task('b', workspace: Workspace.business)]);
    final decoded = PlannerSnapshot.fromMap(snapshot.toMap());
    expect(decoded.tasks.map((t) => t.workspace), [Workspace.personal, Workspace.business]);
    expect(() => PlannerSnapshot.fromMap(PlannerSnapshot([task('a'),task('a')]).toMap()), throwsFormatException);
    expect(() => PlannerSnapshot.fromMap(PlannerSnapshot([task('a').copyWith(day: '2027-02-30')]).toMap()), throwsFormatException);
    expect(() => PlannerSnapshot.fromMap({'schema': 99, 'tasks': []}), throwsFormatException);
  });

  test('encrypted export preserves all workspaces; conflict aborts entire restore', () async {
    final source = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('source')));
    final target = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('target')));
    try {
      await source.load();
      await target.load();
      await source.saveTask(task('a'));
      await source.updatePreferences(const Preferences(workspace: Workspace.business));
      await source.saveTask(task('b', workspace: Workspace.business));
      await source.saveEntry(const PlannerEntry(id:'goal', workspace:Workspace.business, kind:EntryKind.goals,title:'Launch project',day:'2027-01-01'));
      await target.saveTask(task('a', title: 'Different content'));
      const passphrase = 'a long unique test passphrase';
      final encrypted = await source.exportEncrypted(passphrase);
      final snapshot = await target.unlockBackup(encrypted, passphrase);
      expect(snapshot.tasks.length, 2);
      expect(snapshot.entries.single.title, 'Launch project');
      await expectLater(target.importBackup(snapshot), throwsFormatException);
      expect((await target.store.readTasks()).map((t) => t.title), ['Different content']);
      await target.removeTask(target.tasks.single);
      expect(await target.importBackup(snapshot), 3);
      expect(await target.importBackup(snapshot), 0);
      expect(target.tasks.single.id, 'a');
      await target.updatePreferences(const Preferences(workspace: Workspace.business));
      expect(target.tasks.single.id, 'b');
      expect(target.entries(EntryKind.goals).single.id, 'goal');
      // Caller cannot forge an existing ID across workspaces.
      final forged = task('a', workspace: Workspace.business);
      await expectLater(target.saveTask(forged), throwsStateError);
      await expectLater(target.removeTask(forged), throwsStateError);
      await expectLater(target.toggleTask(forged,true), throwsStateError);
    } finally {
      await source.store.close();
      await target.store.close();
      source.dispose();
      target.dispose();
    }
  });
}
