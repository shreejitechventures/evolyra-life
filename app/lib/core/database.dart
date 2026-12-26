import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import 'models.dart';

Future<Database> openLocalDatabase() async {
  if (kIsWeb) return databaseFactoryWeb.openDatabase('evolyra-life-v1');
  final directory = await getApplicationSupportDirectory();
  await directory.create(recursive: true);
  return databaseFactoryIo.openDatabase(p.join(directory.path, 'evolyra-life-v1.db'));
}

class PlannerStore {
  PlannerStore(this.db);
  final Database db;
  final _tasks = stringMapStoreFactory.store('tasks');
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

  Future<Preferences> readPreferences() async {
    final record = await _preferences.record('local').get(db);
    return record == null ? const Preferences() : Preferences.fromMap(record);
  }

  Future<void> writePreferences(Preferences preferences) async {
    await _preferences.record('local').put(db, preferences.toMap());
  }

  Future<void> close() => db.close();
}
