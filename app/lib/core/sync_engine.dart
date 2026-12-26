import 'dart:async';
import 'package:flutter/foundation.dart';
import 'account_vault.dart';
import 'backup_cipher.dart';
import 'cloud_backup.dart';
import 'controller.dart';
import 'models.dart';
import 'snapshot.dart';
import 'sync_graph.dart';
import 'sync_merge.dart';

class SyncEngine {
  const SyncEngine(this.controller,this.cloud);
  final PlannerController controller;
  final CloudBackupClient cloud;

  Future<void> sync(String passphrase,{Future<MergeChoice?> Function(SyncConflict)? resolve}) async {
    final vault=await accountStorageKey(cloud.identity),key=cloud.identity.vaultKey;
    final checkpoint=await controller.store.syncCheckpoint(vault);
    final local=await controller.store.readSnapshot();
    final files=await cloud.list(key);
    final refs=<SyncRef>[],byRevision=<String,CloudBackupFile>{};
    for(final file in files){
      final ref=SyncRef.fromFilename(file.name);
      if(ref!=null){refs.add(ref);byRevision[ref.id]=file;}
    }
    final graph=SyncGraph(refs);
    if(graph.heads.length>4)throw const SyncGraphError('Too many parallel revisions. Review the history before trying again.');
    if(checkpoint!=null&&!graph.nodes.containsKey(checkpoint))throw const SyncGraphError('The last synchronization checkpoint is missing from your account. No data was changed.');
    final cached=<String,PlannerSnapshot>{};
    Future<PlannerSnapshot> load(String? id) async {
      if(id==null)return PlannerSnapshot([]);
      final known=cached[id];if(known!=null)return known;
      final file=byRevision[id],ref=graph.nodes[id];
      if(file==null||ref==null)throw const SyncGraphError('Revision not available.');
      final envelope=await cloud.download(key,file);
      final revision=SyncRevision.fromMap(await BackupCipher.decrypt(envelope,passphrase),ref,vault);
      cached[id]=revision.snapshot;
      return revision.snapshot;
    }

    // Filename metadata is only an index. Validate encrypted parent links
    // along the relevant ancestry before using a checkpoint as a merge base.
    Future<void> verifyPath(String head,String? ancestor) async {
      final pending=<String>[head],seen=<String>{};
      while(pending.isNotEmpty){
        final id=pending.removeLast();
        if(!seen.add(id))continue;
        if(seen.length>64)throw const SyncGraphError('Too many unverified revisions. Recover from a portable backup or review the history.');
        await load(id);
        if(id==ancestor)continue;
        final parents=graph.nodes[id]!.parents;
        for(final parent in parents){
          if(ancestor==null||graph.ancestors(parent).contains(ancestor))pending.add(parent);
        }
      }
      if(ancestor!=null&&!seen.contains(ancestor))throw const SyncGraphError('No verified path to the previous checkpoint.');
    }

    var remote=PlannerSnapshot([]);
    if(graph.heads.isNotEmpty){
      final commonId=graph.commonAncestor(graph.heads);
      if(graph.heads.length>1){for(final head in graph.heads){await verifyPath(head,commonId);}}
      if(checkpoint!=null){
        final heads=graph.heads.where((head)=>graph.ancestors(head).contains(checkpoint)).toList();
        if(heads.isEmpty)throw const SyncGraphError('The previous checkpoint has no current descendant.');
        for(final head in heads){await verifyPath(head,checkpoint);}
      }
      final common=await load(commonId);
      remote=await load(graph.heads.first);
      for(final id in graph.heads.skip(1)){
        remote=await mergeSnapshots(common,remote,await load(id),resolve:resolve);
      }
    }
    final base=await load(checkpoint);
    final merged=await mergeSnapshots(base,local,remote,resolve:resolve);
    if(canonicalSnapshot(await controller.store.readSnapshot())!=canonicalSnapshot(local))throw const SyncGraphError('Local data changed during synchronization. Retry.');
    final String revision;
    if(graph.heads.length==1&&canonicalSnapshot(merged)==canonicalSnapshot(remote)){
      revision=graph.heads.single;
    }else{
      revision=newId();
      final ref=SyncRef(revision,graph.heads);
      final payload=SyncRevision(ref,vault,merged);
      final encrypted=await BackupCipher.encrypt(payload.toMap(),passphrase);
      await cloud.uploadRevision(key,encrypted,revision,ref.parents);
    }
    // If the local writer raced with upload, this transaction aborts without
    // replacing local edits. The uploaded revision remains a recoverable branch.
    await controller.store.applySync(vault,local,merged,revision);
    await controller.load();
  }
}

class SyncSession extends ChangeNotifier {
  SyncSession(this.engine);
  final SyncEngine engine;
  bool busy=false,automatic=false,needsReview=false;
  DateTime? lastSuccess;
  String? _passphrase;
  Timer? _timer;
  Future<void>? _running;
  bool _disposed=false;
  void _notify(){if(!_disposed)notifyListeners();}
  Future<void> run(String passphrase,{Future<MergeChoice?> Function(SyncConflict)? resolve}) async{
    if(busy||_disposed)return;
    busy=true;needsReview=false;_notify();
    final work=engine.sync(passphrase,resolve:resolve);
    _running=work;
    try{await work;lastSuccess=DateTime.now();}
    catch(_){needsReview=true;stopAutomatic();rethrow;}
    finally{busy=false;_running=null;_notify();}
  }
  void startAutomatic(String passphrase){
    if(lastSuccess==null||_disposed)return;
    _passphrase=passphrase;automatic=true;_timer?.cancel();
    _timer=Timer.periodic(const Duration(minutes:2),(_) async{
      final phrase=_passphrase;
      if(phrase==null||busy||!automatic)return;
      try{await run(phrase);}catch(_){/* status is reported; no silent retry on a conflict */}
    });
    _notify();
  }
  void stopAutomatic(){_timer?.cancel();_timer=null;automatic=false;_passphrase=null;_notify();}
  Future<void> close() async{
    stopAutomatic();
    try{await _running;}catch(_){}
    dispose();
  }
  @override void dispose(){_disposed=true;_timer?.cancel();_passphrase=null;super.dispose();}
}
