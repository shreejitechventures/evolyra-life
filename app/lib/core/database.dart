import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import 'models.dart';
import 'entry.dart';
import 'snapshot.dart';
import 'sync_merge.dart';

Future<Database> openLocalDatabase({String? accountStorageKey}) async {
  if (accountStorageKey != null && !RegExp(r'^[a-f0-9]{64}$').hasMatch(accountStorageKey)) {
    throw ArgumentError('Invalid account vault key.');
  }
  final name = accountStorageKey == null ? 'evolyra-life-v1' : 'evolyra-life-account-$accountStorageKey-v1';
  if (kIsWeb) return databaseFactoryWeb.openDatabase(name);
  final directory = await getApplicationSupportDirectory();
  await directory.create(recursive: true);
  return databaseFactoryIo.openDatabase(p.join(directory.path, '$name.db'));
}

class PlannerStore {
  PlannerStore(this.db,{this.accountKey});
  final Database db;
  final String? accountKey;
  final _syncState=stringMapStoreFactory.store('sync_state');
  final _tasks = stringMapStoreFactory.store('tasks');
  final _entries = stringMapStoreFactory.store('entries');
  final _preferences = stringMapStoreFactory.store('preferences');

  Future<List<PlannerTask>> readTasks() async =>
      (await _tasks.find(db)).map((record) => PlannerTask.fromMap(record.value)).toList();

  Future<void> writeTask(PlannerTask task) async {
    await _tasks.record(task.id).put(db, task.toMap());
  }

  Future<void> writeTasks(List<PlannerTask> tasks) async {
    await db.transaction((transaction) async {
      for (final task in tasks) {
        await _tasks.record(task.id).put(transaction, task.toMap());
      }
    });
  }

  Future<void> deleteTask(String id) async {
    await _tasks.record(id).delete(db);
  }

  Future<List<PlannerEntry>> readEntries() async =>
      (await _entries.find(db)).map((record) => PlannerEntry.fromMap(record.value)).toList();

  Future<void> writeEntry(PlannerEntry entry) async {
    await _entries.record(entry.id).put(db, entry.toMap());
  }

  Future<void> deleteEntry(String id) async {
    await _entries.record(id).delete(db);
  }

  Future<Preferences> readPreferences() async {
    final record = await _preferences.record('local').get(db);
    return record == null ? const Preferences() : Preferences.fromMap(record);
  }

  Future<void> writePreferences(Preferences preferences) async {
    await _preferences.record('local').put(db, preferences.toMap());
  }

  Future<PlannerSnapshot> readSnapshot() => db.transaction((txn) async => PlannerSnapshot(
    (await _tasks.find(txn)).map((r) => PlannerTask.fromMap(r.value)).toList(),
    (await _entries.find(txn)).map((r) => PlannerEntry.fromMap(r.value)).toList(),
  ));

  Future<int> importSnapshot(PlannerSnapshot snapshot) => db.transaction((txn) async {
    final current = (await _tasks.find(txn)).map((r) => PlannerTask.fromMap(r.value)).toList();
    final entries = (await _entries.find(txn)).map((r) => PlannerEntry.fromMap(r.value)).toList();
    final additions = snapshot.additionsTo(current);
    final newEntries = snapshot.entryAdditionsTo(entries);
    for (final task in additions) {
      await _tasks.record(task.id).put(txn, task.toMap());
    }
    for (final entry in newEntries) {
      await _entries.record(entry.id).put(txn, entry.toMap());
    }
    return additions.length + newEntries.length;
  });

  void _checkVault(String vault) {
    if(accountKey==null||accountKey!=vault)throw StateError('Sync is only allowed in the selected account vault.');
  }

  Future<String?> syncCheckpoint(String vault) async {
    _checkVault(vault);
    final record=await _syncState.record('checkpoint').get(db);
    if(record==null)return null;
    if(record['vault']!=vault||record['revision'] is! String)throw StateError('Invalid sync checkpoint.');
    return record['revision'] as String;
  }

  Future<void> applySync(String vault,PlannerSnapshot expected,PlannerSnapshot merged,String revision) async{
    _checkVault(vault);
    PlannerSnapshot.validateTasks(merged.tasks);
    PlannerSnapshot.validateEntries(merged.entries);
    await db.transaction((txn)async{
      final tasks=await _tasks.find(txn),entries=await _entries.find(txn);
      final current=PlannerSnapshot(tasks.map((r)=>PlannerTask.fromMap(r.value)).toList(),entries.map((r)=>PlannerEntry.fromMap(r.value)).toList());
      if(canonicalSnapshot(current)!=canonicalSnapshot(expected))throw StateError('Local data changed during synchronization. Retry.');
      final taskIds=merged.tasks.map((t)=>t.id).toSet(),entryIds=merged.entries.map((e)=>e.id).toSet();
      for(final record in tasks){if(!taskIds.contains(record.key))await _tasks.record(record.key).delete(txn);}
      for(final record in entries){if(!entryIds.contains(record.key))await _entries.record(record.key).delete(txn);}
      for(final task in merged.tasks){await _tasks.record(task.id).put(txn,task.toMap());}
      for(final entry in merged.entries){await _entries.record(entry.id).put(txn,entry.toMap());}
      await _syncState.record('checkpoint').put(txn,{'vault':vault,'revision':revision});
    });
  }

  Future<void> close() => db.close();
}
