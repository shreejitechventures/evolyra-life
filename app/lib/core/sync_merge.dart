import 'dart:convert';
import 'entry.dart';
import 'models.dart';
import 'snapshot.dart';

enum MergeChoice { keepLocal, keepIncoming }

class SyncConflict {
  const SyncConflict(this.key,this.original,this.local,this.incoming);
  final String key;
  final Map<String,Object?>? original,local,incoming;
}
class SyncConflictError implements Exception {
  const SyncConflictError(this.conflicts);
  final List<SyncConflict> conflicts;
  @override String toString()=> 'Conflicting records require review.';
}

Map<String,Map<String,Object?>> snapshotRecords(PlannerSnapshot snapshot)=> {
  for(final task in snapshot.tasks) 'task:${task.id}':task.toMap(),
  for(final entry in snapshot.entries) 'entry:${entry.id}':entry.toMap(),
};

String canonicalSnapshot(PlannerSnapshot snapshot){
  final records=snapshotRecords(snapshot);
  final keys=records.keys.toList()..sort();
  return jsonEncode({for(final key in keys)key:records[key]});
}

bool _same(Object? a,Object? b)=>jsonEncode(a)==jsonEncode(b);

/// A missing record relative to a known base is a deletion. Concurrent
/// changes to the same record are never silently resolved.
Future<PlannerSnapshot> mergeSnapshots(PlannerSnapshot base,PlannerSnapshot local,PlannerSnapshot incoming,{
  Future<MergeChoice?> Function(SyncConflict)? resolve,
}) async {
  final original=snapshotRecords(base),ours=snapshotRecords(local),theirs=snapshotRecords(incoming);
  final keys={...original.keys,...ours.keys,...theirs.keys}.toList()..sort();
  final merged=<String,Map<String,Object?>>{},conflicts=<SyncConflict>[];
  for(final key in keys){
    final a=original[key],b=ours[key],c=theirs[key];
    Map<String,Object?>? value;
    if(_same(b,c)){value=b;}
    else if(_same(a,b)){value=c;}
    else if(_same(a,c)){value=b;}
    else{
      final conflict=SyncConflict(key,a,b,c);
      final decision=resolve==null?null:await resolve(conflict);
      if(decision==null){conflicts.add(conflict);continue;}
      value=decision==MergeChoice.keepLocal?b:c;
    }
    if(value!=null)merged[key]=value;
  }
  if(conflicts.isNotEmpty)throw SyncConflictError(conflicts);
  final tasks=<PlannerTask>[],entries=<PlannerEntry>[];
  for(final e in merged.entries){
    if(e.key.startsWith('task:'))tasks.add(PlannerTask.fromMap(e.value));
    else entries.add(PlannerEntry.fromMap(e.value));
  }
  PlannerSnapshot.validateTasks(tasks);
  PlannerSnapshot.validateEntries(entries);
  return PlannerSnapshot(tasks,entries);
}
