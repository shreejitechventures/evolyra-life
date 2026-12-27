import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import 'models.dart';
import 'entry.dart';
import 'snapshot.dart';
import 'sync_merge.dart';
import 'automation.dart';
import 'day_architect.dart';
import 'dart:convert';

Future<Database> openLocalDatabase({String? accountStorageKey}) async {
  if (accountStorageKey != null && !RegExp(r'^[a-f0-9]{64}$').hasMatch(accountStorageKey)) {
    throw ArgumentError('Invalid account vault key.');
  }
  final name = accountStorageKey == null ? 'evolyra-life-v1' : 'evolyra-life-account-$accountStorageKey-v1';
  return _openNamedDatabase(name);
}

Future<Database> openVaultRegistryDatabase()=>_openNamedDatabase('evolyra-life-offline-access-v1');

Future<Database> _openNamedDatabase(String name) async {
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

  Future<int> runAutomations(Workspace workspace,DateTime date) async=>db.transaction((txn)async{
    var created=0;
    final key=dayKey(date);
    final records=await _entries.find(txn);
    for(final record in records){
      final entry=PlannerEntry.fromMap(record.value);
      if(entry.workspace!=workspace||entry.kind!=EntryKind.automations)continue;
      AutomationRule.validate(entry);
      final rule=AutomationRule(entry);
      if(!rule.scheduled(date)||entry.logs.contains(key))continue;
      final task=rule.task(date);
      final existing=await _tasks.record(task.id).get(txn);
      if(existing==null){await _tasks.record(task.id).put(txn,task.toMap());created++;}
      else if(PlannerTask.fromMap(existing).workspace!=workspace){throw StateError('Automation ID conflict.');}
      // Do not recreate a deleted task after its rule has already run.
      final logs={...entry.logs,key}.toList()..sort();
      await _entries.record(entry.id).put(txn,entry.copyWith(logs:logs).toMap());
    }
    return created;
  });

  Future<bool> undoAutomation(Workspace workspace,String ruleId,DateTime date) async=>db.transaction((txn)async{
    final raw=await _entries.record(ruleId).get(txn);
    if(raw==null)return false;
    final entry=PlannerEntry.fromMap(raw);
    if(entry.workspace!=workspace||entry.kind!=EntryKind.automations)return false;
    final expected=AutomationRule(entry).task(date);
    final actual=await _tasks.record(expected.id).get(txn);
    if(actual==null)return false;
    if(jsonEncode(PlannerTask.fromMap(actual).toMap())!=jsonEncode(expected.toMap()))throw StateError('This generated task has been edited. Delete it manually if desired.');
    await _tasks.record(expected.id).delete(txn);
    return true;
  });

  Future<void> applyDayPlan(Workspace workspace,DayPlan plan,Set<String> selected) async=>db.transaction((txn)async{
    final all=(await _tasks.find(txn)).map((r)=>PlannerTask.fromMap(r.value)).where((t)=>t.workspace==workspace&&t.day==plan.day).toList();
    if(dayFingerprint(all)!=plan.fingerprint)throw StateError('The day plan changed. Review a new schedule.');
    final proposed=plan.slots.where((s)=>selected.contains(s.task.id)).toList();
    if(proposed.length!=selected.length||proposed.any((s)=>s.task.workspace!=workspace||s.task.startMinutes>=0||s.task.done))throw StateError('Invalid time-block selection.');
    final byId={for(final task in all)task.id:task};
    final occupied=all.where((t)=>t.startMinutes>=0).map((t)=>(start:t.startMinutes,end:t.startMinutes+t.durationMinutes)).toList();
    for(final slot in proposed){
      final actual=byId[slot.task.id],end=slot.start+slot.task.durationMinutes;
      if(actual==null||jsonEncode(actual.toMap())!=jsonEncode(slot.task.toMap())||slot.start<0||end>1440||
         occupied.any((block)=>slot.start<block.end&&end>block.start))throw StateError('Invalid or overlapping time block.');
      occupied.add((start:slot.start,end:end));
    }
    for(final slot in proposed){await _tasks.record(slot.task.id).put(txn,slot.task.copyWith(startMinutes:slot.start).toMap());}
  });

  /// Calendar import never replaces an existing task, even if a sync arrived
  /// while the review dialog was open.
  Future<int> importCalendar(Workspace workspace,List<PlannerTask> selected) => db.transaction((txn) async {
    final rawPrefs=await _preferences.record('local').get(txn);
    final prefs=rawPrefs==null?const Preferences():Preferences.fromMap(rawPrefs);
    if(prefs.workspace!=workspace||selected.any((t)=>t.workspace!=workspace||!t.id.startsWith('ics-')))throw StateError('Calendar workspace changed.');
    PlannerSnapshot.validateTasks(selected);
    final current=(await _tasks.find(txn)).map((r)=>PlannerTask.fromMap(r.value)).toList();
    final ids=current.map((t)=>t.id).toSet();
    final additions=selected.where((t)=>!ids.contains(t.id)).toList();
    PlannerSnapshot.validateTasks([...current,...additions]);
    for(final task in additions){await _tasks.record(task.id).put(txn,task.toMap());}
    return additions.length;
  });

  /// Only reviewed title/date/time fields may be applied from a calendar.
  /// Abort if the record changed (including via cloud sync) during review.
  Future<void> applyCalendarReview(Workspace workspace,PlannerTask? expected,PlannerTask updated) => db.transaction((txn) async{
    final rawPrefs=await _preferences.record('local').get(txn);
    final prefs=rawPrefs==null?const Preferences():Preferences.fromMap(rawPrefs);
    if(prefs.workspace!=workspace||updated.workspace!=workspace||updated.done||
        (expected==null&&!updated.id.startsWith('gcal-'))||
        (expected!=null&&(expected.workspace!=workspace||expected.id!=updated.id)))throw StateError('Calendar workspace changed.');
    final permitted=expected==null?PlannerTask(id:updated.id,workspace:workspace,title:updated.title,day:updated.day,startMinutes:updated.startMinutes,durationMinutes:updated.durationMinutes):expected.copyWith(title:updated.title,day:updated.day,startMinutes:updated.startMinutes,durationMinutes:updated.durationMinutes,reminderMinutes:updated.startMinutes<0?-1:expected.reminderMinutes,additionalReminders:updated.startMinutes<0?const []:expected.additionalReminders);
    if(jsonEncode(permitted.toMap())!=jsonEncode(updated.toMap()))throw StateError('Calendar review contains unapproved changes.');
    final current=await _tasks.record(updated.id).get(txn);
    if(expected==null?current!=null:current==null||jsonEncode(PlannerTask.fromMap(current).toMap())!=jsonEncode(expected.toMap()))throw StateError('Task changed. Review again.');
    final all=(await _tasks.find(txn)).map((r)=>PlannerTask.fromMap(r.value)).where((t)=>t.id!=updated.id).toList();
    PlannerSnapshot.validateTasks([...all,updated]);
    await _tasks.record(updated.id).put(txn,updated.toMap());
  });

  /// Forget local records and their merge base atomically. Without the old
  /// checkpoint the missing rows cannot turn into cloud deletions.
  Future<void> eraseLocalRecords(PlannerSnapshot expected)=>db.transaction((txn)async{
    final tasks=await _tasks.find(txn),entries=await _entries.find(txn);
    final current=PlannerSnapshot(tasks.map((r)=>PlannerTask.fromMap(r.value)).toList(),
        entries.map((r)=>PlannerEntry.fromMap(r.value)).toList());
    if(canonicalSnapshot(current)!=canonicalSnapshot(expected))throw StateError('Records changed during review.');
    await _tasks.delete(txn);
    await _entries.delete(txn);
    await _syncState.delete(txn);
  });

  Future<void> close() => db.close();
}
