import 'dart:convert';
import 'package:evolyra_life/core/google_calendar.dart';
import 'package:evolyra_life/core/cloud_backup.dart';
import 'package:evolyra_life/core/oauth_client.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast_memory.dart';

void main(){
  const identity=CloudIdentity(CloudProvider.googleDrive,'owner','owner@example.com');
  const task=PlannerTask(id:'task-1',workspace:Workspace.personal,title:'Prepare plan · યોજના',day:'2027-01-01',notes:'PRIVATE NOTES');
  final marker=GoogleCalendarClient.marker(Workspace.personal);
  http.Response json(Object body,[int status=200])=>http.Response.bytes(utf8.encode(jsonEncode(body)),status,headers:{'content-type':'application/json; charset=utf-8'});
  test('scope only requests app-created calendar when separately authorized',()async{
    final pkce=await PkceRequest.generate();
    final auth=pkce.googleAuthorization('mock.apps.googleusercontent.com',Uri.parse('http://127.0.0.1:12345/callback'),calendar:true);
    expect(auth.queryParameters['scope'],contains(GoogleCalendarClient.scope));
    expect(auth.queryParameters['scope'],isNot(contains('drive.appdata')));
    expect(auth.queryParameters['scope'],isNot(contains('auth/calendar.events')));
  });
  test('account check, limited discovery, publish and conditional update without notes',()async{
    final id=await eventIdForTask(task);
    Map<String,Object?>? remote;
    var failConditional=false;
    final client=MockClient((r)async{
      expect(r.headers['authorization']??r.headers['Authorization'],'Bearer mock-token');
      if(r.url.host=='openidconnect.googleapis.com')return json({'sub':'owner','email':'owner@example.com','email_verified':true});
      expect(r.url.host,'www.googleapis.com');
      expect(r.url.path,isNot(contains('primary')));
      if(r.url.path.endsWith('/calendarList'))return json({'items':[
        {'id':'dedicated@group.calendar.google.com','description':marker,'accessRole':'owner'},
        {'id':'primary','primary':true,'description':marker,'accessRole':'owner'},
        {'id':'other','description':'another calendar','accessRole':'owner'},
      ]});
      expect(r.url.pathSegments,contains('dedicated@group.calendar.google.com'));
      if(r.method=='GET')return json({'items':[if(remote!=null)remote,
        {'id':'recurring','etag':'e1','summary':'Skip','recurrence':['RRULE:FREQ=DAILY']}]});
      final body=jsonDecode(r.body) as Map<String,dynamic>;
      expect(r.body,isNot(contains('PRIVATE NOTES')));
      expect(r.url.queryParameters['sendUpdates'],'none');
      expect(body.keys.toSet(),r.method=='POST'?{'id','summary','start','end'}:{'summary','start','end'});
      if(r.method=='PATCH'){
        expect(r.headers['if-match']??r.headers['If-Match'],'"v1"');
        if(failConditional)return json({},412);
      }else{expect(body['id'],id);}
      final response=<String,Object?>{'id':id,'etag':'"v1"','status':'confirmed',...body};
      remote=response;
      return json(response);
    });
    final api=await GoogleCalendarClient.open(client,'mock-token',identity);
    try{
      final calendars=await api.find(Workspace.personal);
      expect(calendars.length,1);
      final cal=calendars.single;
      final first=await api.list(cal);expect(first.skipped,1);
      final preview=await reviewCalendar(cal,[task],first.events);
      expect(preview.single.task?.id,task.id);
      final created=await api.publish(cal,task);
      expect(created.slot.title,task.title);
      expect(await reviewCalendar(cal,[task],(await api.list(cal)).events),isEmpty);
      final edited=task.copyWith(title:'Updated');
      final changed=(await reviewCalendar(cal,[edited],(await api.list(cal)).events)).single;
      failConditional=true;
      await expectLater(api.publish(cal,edited,previous:changed.event),throwsA(isA<CalendarFailure>()));
      failConditional=false;
      expect((await api.publish(cal,edited,previous:changed.event)).slot.title,'Updated');
    }finally{api.close();}
  });
  test('reject wrong account before making calendar API request',()async{
    final client=MockClient((r)async{expect(r.url.host,'openidconnect.googleapis.com');return json({'sub':'someone-else','email':'other@example.com','email_verified':true});});
    await expectLater(GoogleCalendarClient.open(client,'token',identity),throwsA(isA<CalendarFailure>()));
  });
  test('reviewed calendar import and update preserve task notes and reject stale edits',()async{
    final store=PlannerStore(await newDatabaseFactoryMemory().openDatabase('calendar-review'));
    try{
      final imported=task.copyWith(id:'gcal-test',notes:'');
      await store.applyCalendarReview(Workspace.personal,null,imported);
      await store.writeTask(imported.copyWith(notes:'PRIVATE NOTES'));
      final reviewed=imported.copyWith(notes:'PRIVATE NOTES');
      final slot=const CalendarSlot('Calendar version','2027-01-02',60,45);
      final applied=slot.apply(reviewed);
      expect(applied.notes,'PRIVATE NOTES');
      await store.applyCalendarReview(Workspace.personal,reviewed,applied);
      await expectLater(store.applyCalendarReview(Workspace.personal,imported,applied),throwsStateError);
      expect((await store.readTasks()).single.title,'Calendar version');
    }finally{await store.close();}
  });
}
