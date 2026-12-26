import 'dart:convert';
import 'package:evolyra_life/core/account_vault.dart';
import 'package:evolyra_life/core/cloud_backup.dart';
import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/snapshot.dart';
import 'package:evolyra_life/core/sync_engine.dart';
import 'package:evolyra_life/core/sync_graph.dart';
import 'package:evolyra_life/core/sync_merge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast_memory.dart';

PlannerTask task(String id,String title)=>PlannerTask(id:id,workspace:Workspace.personal,title:title,day:'2027-01-01');

void main(){
  test('Three-way merge handles additions, edits and deletions, review on conflict',()async{
    final original=PlannerSnapshot([task('a','Old'),task('b','Delete me')]);
    final local=PlannerSnapshot([task('a','Local edit')]);
    final remote=PlannerSnapshot([task('a','Old'),task('b','Delete me'),task('c','New')]);
    final merged=await mergeSnapshots(original,local,remote);
    expect(merged.tasks.map((t)=>t.title),['Local edit','New']);
    final edited=PlannerSnapshot([task('a','Different edit'),task('b','Delete me')]);
    await expectLater(mergeSnapshots(original,local,edited),throwsA(isA<SyncConflictError>()));
    final resolved=await mergeSnapshots(original,local,edited,resolve:(_)async=>MergeChoice.keepIncoming);
    expect(resolved.tasks.single.title,'Different edit');
  });
  test('Revision graph finds stable heads and merge base and rejects missing parents',(){
    final root=SyncRef('a',[]),left=SyncRef('b',['a']),right=SyncRef('c',['a']);
    final graph=SyncGraph([root,left,right]);
    expect(graph.heads,['b','c']);expect(graph.commonAncestor(graph.heads),'a');
    expect(()=>SyncGraph([left]),throwsA(isA<SyncGraphError>()));
    expect(()=>SyncGraph([const SyncRef('a',['b']),const SyncRef('b',['a'])]),throwsA(isA<SyncGraphError>()));
  });
  test('Simulated devices synchronize encrypted records, concurrent edits and deletion',()async{
    final files=<String,({String name,String payload})>{};
    final backend=MockClient((req)async{
      if(req.url.host=='openidconnect.googleapis.com')return http.Response('{"sub":"sync-user","email":"owner@example.test","email_verified":true}',200);
      expect(req.url.host,'www.googleapis.com');
      if(req.method=='POST'){
        expect(req.body, isNot(contains('TOP PRIVATE PLAN')));
        final name=RegExp(r'"name":"([^"]+)"').firstMatch(req.body)!.group(1)!;
        final envelope=RegExp(r'\{"format":"evolyra-life-backup".*?\}').firstMatch(req.body)!.group(0)!;
        final id='file-${files.length}';
        files[id]=(name:name,payload:envelope);
        return http.Response(jsonEncode({'id':id,'name':name}),200);
      }
      if(req.url.queryParameters['spaces']=='appDataFolder')return http.Response(jsonEncode({'files':files.entries.map((e)=>{'id':e.key,'name':e.value.name}).toList()}),200);
      if(req.url.queryParameters['alt']=='media')return http.Response(files[req.url.pathSegments.last]!.payload,200);
      return http.Response('',400);
    });
    final cloudA=await CloudBackupClient.open(client:backend,provider:CloudProvider.googleDrive,accessToken:'token-a');
    final cloudB=await CloudBackupClient.open(client:backend,provider:CloudProvider.googleDrive,accessToken:'token-b');
    final vault=await accountStorageKey(cloudA.identity);
    final a=PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('sync-a'),accountKey:vault));
    final b=PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('sync-b'),accountKey:vault));
    const password='a long unique sync password';
    try{
      await a.load();await b.load();
      await a.saveTask(task('a','TOP PRIVATE PLAN'));
      await SyncEngine(a,cloudA).sync(password);
      await SyncEngine(b,cloudB).sync(password);
      expect(b.tasks.single.title,'TOP PRIVATE PLAN');
      await b.saveTask(task('b','From B'));
      await SyncEngine(b,cloudB).sync(password);
      await a.saveTask(task('a','Edited A'));
      await SyncEngine(a,cloudA).sync(password);
      expect(a.tasks.map((t)=>t.title).toSet(),{'Edited A','From B'});
      await a.removeTask(a.tasks.singleWhere((t)=>t.id=='a'));
      await SyncEngine(a,cloudA).sync(password);
      await SyncEngine(b,cloudB).sync(password);
      expect(b.tasks.single.title,'From B');
      expect(files.length,4);
    }finally{
      await a.store.close();await b.store.close();a.dispose();b.dispose();backend.close();
    }
  },timeout:const Timeout(Duration(minutes:4)));
}
