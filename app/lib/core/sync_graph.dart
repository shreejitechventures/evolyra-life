import 'dart:convert';
import 'snapshot.dart';

class SyncGraphError implements Exception{
  const SyncGraphError(this.message);
  final String message;
  @override String toString()=>message;
}
class SyncRef{
  const SyncRef(this.id,this.parents);
  final String id;
  final List<String> parents;
  static final pattern=RegExp(r'^evolyra-sync-([a-f0-9]{32})-(root|[a-f0-9]{32}(?:_[a-f0-9]{32}){0,3})\.evolyra$');
  static SyncRef? fromFilename(String filename){
    final match=pattern.firstMatch(filename);
    if(match==null)return null;
    final id=match.group(1)!;
    final parents=match.group(2)=='root'?<String>[]:match.group(2)!.split('_');
    if(parents.toSet().length!=parents.length||parents.contains(id))throw const SyncGraphError('Invalid sync revision metadata.');
    final ordered=parents.toList()..sort();
    if(jsonEncode(ordered)!=jsonEncode(parents))throw const SyncGraphError('Noncanonical sync revision metadata.');
    return SyncRef(id,List.unmodifiable(parents));
  }
}
class SyncGraph{
  SyncGraph(Iterable<SyncRef> refs){
    for(final ref in refs){
      if(nodes.containsKey(ref.id))throw const SyncGraphError('Duplicate sync revision.');
      nodes[ref.id]=ref;
    }
    final counts=<String,int>{},children=<String,List<String>>{};
    for(final ref in nodes.values){
      counts[ref.id]=ref.parents.length;
      for(final parent in ref.parents){
        if(!nodes.containsKey(parent))throw const SyncGraphError('Cloud sync history is incomplete. No records were changed.');
        (children[parent]??=[]).add(ref.id);
      }
    }
    final queue=counts.entries.where((e)=>e.value==0).map((e)=>e.key).toList();
    var visited=0;
    while(queue.isNotEmpty){
      final id=queue.removeLast();visited++;
      for(final child in children[id]??const <String>[]){
        final left=counts[child]!-1;counts[child]=left;
        if(left==0)queue.add(child);
      }
    }
    if(visited!=nodes.length)throw const SyncGraphError('Invalid sync revision graph.');
    heads=nodes.keys.where((id)=>!children.containsKey(id)).toList()..sort();
  }
  final nodes=<String,SyncRef>{};
  late final List<String> heads;

  Set<String> ancestors(String id){
    if(!nodes.containsKey(id))throw const SyncGraphError('Sync checkpoint not found in this account.');
    final result=<String>{},pending=[id];
    while(pending.isNotEmpty){
      final current=pending.removeLast();
      if(result.add(current))pending.addAll(nodes[current]!.parents);
    }
    return result;
  }

  /// The unique latest shared ancestor, or null when independent roots exist.
  String? commonAncestor(List<String> revisions){
    if(revisions.isEmpty)return null;
    var common=ancestors(revisions.first);
    for(final id in revisions.skip(1)){common=common.intersection(ancestors(id));}
    final nonMaximal=<String>{};
    for(final id in common){nonMaximal.addAll(nodes[id]!.parents);}
    final maximal=common.difference(nonMaximal);
    if(maximal.length>1)throw const SyncGraphError('Multiple common ancestors require a manual recovery review.');
    return maximal.isEmpty?null:maximal.single;
  }
}
class SyncRevision{
  const SyncRevision(this.ref,this.vault,this.snapshot);
  final SyncRef ref;
  final String vault;
  final PlannerSnapshot snapshot;
  Map<String,Object?> toMap()=>{'kind':'evolyra-sync','version':1,'id':ref.id,'parents':ref.parents,'vault':vault,'snapshot':snapshot.toMap()};
  factory SyncRevision.fromMap(Map<String,Object?> data,SyncRef expected,String vault){
    if(data['kind']!='evolyra-sync'||data['version']!=1||data['id']!=expected.id||data['vault']!=vault||
       jsonEncode(data['parents'])!=jsonEncode(expected.parents)||data['snapshot'] is! Map){
      throw const SyncGraphError('Encrypted revision belongs to another vault or has invalid metadata.');
    }
    return SyncRevision(expected,vault,PlannerSnapshot.fromMap(Map<String,Object?>.from(data['snapshot'] as Map)));
  }
}
