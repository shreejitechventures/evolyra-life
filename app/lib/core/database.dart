import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import 'models.dart';
import 'entry.dart';
import 'snapshot.dart';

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
  PlannerStore(this.db);
  final Database db;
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

  Future<void> close() => db.close();
}
