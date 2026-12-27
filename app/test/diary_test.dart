import 'dart:convert';
import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/diary.dart';
import 'package:evolyra_life/core/entry.dart';
import 'package:evolyra_life/core/ink.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main(){
  test('dated records have stable workspace-scoped identities and persist',()async{
    final store=PlannerStore(await newDatabaseFactoryMemory().openDatabase('diary'));
    final c=PlannerController(store);
    try{
      await c.load();
      final d=DateTime(2027,1,15);
      final mood=diaryRecord(Workspace.personal,EntryKind.diary,'mood',d,value:3);
      final revised=diaryRecord(Workspace.personal,EntryKind.diary,'mood',d,value:5);
      expect(mood.id,revised.id);
      expect(mood.id,isNot(diaryRecord(Workspace.business,EntryKind.diary,'mood',d).id));
      await c.saveEntry(mood);await c.saveEntry(revised);
      await c.saveEntry(diaryRecord(Workspace.personal,EntryKind.meals,'breakfast',d,detail:'Toast'));
      await c.load();
      expect(c.entries(EntryKind.diary).single.value,5);
      expect(c.entries(EntryKind.meals).single.detail,'Toast');
      final snapshot=await store.readSnapshot();
      expect(PlannerSnapshot.fromMap(snapshot.toMap()).entries.length,2);
    }finally{c.dispose();await store.close();}
  });
  test('important dates repeat by month and day only',(){
    const record=PlannerEntry(id:'b',workspace:Workspace.personal,kind:EntryKind.lists,title:'Birthday',category:'birthday',day:'2026-02-28');
    expect(annualDate(record,DateTime(2027,2,28)),isTrue);
    expect(annualDate(record,DateTime(2027,3,1)),isFalse);
  });
  test('memory attachments and new diary records are portable in snapshots',(){
    // Minimal JPEG framing is sufficient for container validation; UI decodes real selected images.
    final photo=PlannerEntry(id:'photo',workspace:Workspace.personal,kind:EntryKind.memories,title:'A good day',day:'2027-01-01',detail:'Story',attachment:base64Encode([255,216,255,217]));
    final round=PlannerSnapshot.fromMap(PlannerSnapshot([], [photo]).toMap());
    expect(round.entries.single.attachment,photo.attachment);
    expect(round.entries.single.detail,'Story');
    expect(()=>PlannerSnapshot.validateEntry(photo.copyWith(attachment:'invalid')),throwsFormatException);
  });
  test('ink tools and paper remain portable and legacy pages read',(){
    final old=InkPage.decode('{"v":1,"strokes":[{"color":0,"points":[[0,0]]}]}');
    expect(old.paper,'ruled');expect(old.strokes.single.tool,'pen');
    final next=InkPage([InkStroke(1,[[.1,.2]],tool:'marker'),InkStroke(0,[[.1,.2]],tool:'erase')],'dotted');
    final decoded=InkPage.decode(next.encode());
    expect(decoded.paper,'dotted');expect(decoded.strokes.map((s)=>s.tool),['marker','erase']);
  });
}
