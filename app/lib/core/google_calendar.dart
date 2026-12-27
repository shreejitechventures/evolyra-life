import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'cloud_backup.dart';
import 'models.dart';
import 'snapshot.dart';

class CalendarFailure implements Exception{
  const CalendarFailure(this.message);
  final String message;
  @override String toString()=>message;
}

class CalendarSlot{
  const CalendarSlot(this.title,this.day,this.minute,this.duration);
  final String title,day;
  final int minute,duration;
  factory CalendarSlot.fromTask(PlannerTask task)=>CalendarSlot(task.title,task.day,task.startMinutes,task.startMinutes<0?30:task.durationMinutes);
  Map<String,Object?> get payload{
    final date=DateTime.parse(day);
    if(minute<0)return {'summary':title,'start':{'date':day},'end':{'date':dayKey(DateTime(date.year,date.month,date.day+1))}};
    final start=DateTime(date.year,date.month,date.day,minute~/60,minute%60);
    if(start.hour!=minute~/60||start.minute!=minute%60)throw const CalendarFailure('This local time does not exist due to a clock change.');
    return {'summary':title,'start':{'dateTime':start.toUtc().toIso8601String()},
      'end':{'dateTime':start.add(Duration(minutes:duration)).toUtc().toIso8601String()}};
  }
  PlannerTask apply(PlannerTask task)=>task.copyWith(title:title,day:day,startMinutes:minute,durationMinutes:duration,
    reminderMinutes:minute<0?-1:task.reminderMinutes,additionalReminders:minute<0?const []:task.additionalReminders);
  bool same(CalendarSlot other)=>title==other.title&&day==other.day&&minute==other.minute&&duration==other.duration;
}

class DedicatedCalendar{
  const DedicatedCalendar._(this.id,this.workspace);
  final String id;
  final Workspace workspace;
}

class CalendarEvent{
  const CalendarEvent._(this.id,this.etag,this.slot,this.calendarId);
  final String id,etag,calendarId;
  final CalendarSlot slot;
}
class CalendarEvents{
  const CalendarEvents(this.events,this.skipped);
  final List<CalendarEvent> events;
  final int skipped;
}

Future<String> _hash(String value) async=>(await Sha256().hash(utf8.encode(value))).bytes.map((b)=>b.toRadixString(16).padLeft(2,'0')).join();
Future<String> eventIdForTask(PlannerTask task)=>_hash('evolyra-google-v1:${task.workspace.name}:${task.id}');
Future<String> taskIdForEvent(DedicatedCalendar calendar,CalendarEvent event)async=>'gcal-${await _hash('${calendar.workspace.name}:${calendar.id}:${event.id}')}';

/// Direct OAuth-session transport. Only app-created secondary calendars are
/// discovered, and only the user-selected dedicated workspace calendar is used.
/// Never receives the planner database, notes, attachments, or contact records.
class GoogleCalendarClient{
  GoogleCalendarClient._(this._http,this._token,this.identity);
  final http.Client _http;
  String? _token;
  final CloudIdentity identity;
  final Map<String,DedicatedCalendar> _calendars={};
  static const scope='https://www.googleapis.com/auth/calendar.app.created';
  static const scopes=['openid','email',scope];
  static const _host='www.googleapis.com';
  static String marker(Workspace workspace)=>'Evolyra Life managed calendar v1 · ${workspace.name}';
  static bool _safeId(String id)=>id.isNotEmpty&&id.length<=512&&RegExp(r'^[A-Za-z0-9_.@+-]+$').hasMatch(id)&&id!='primary';
  static Future<GoogleCalendarClient> open(http.Client client,String token,CloudIdentity expected) async{
    if(expected.provider!=CloudProvider.googleDrive||token.isEmpty||token.length>16384||token.contains(RegExp(r'\s')))throw const CalendarFailure('Google Calendar authorization required.');
    final session=GoogleCalendarClient._(client,token,expected);
    try{
      final info=await session._request('GET',Uri.https('openidconnect.googleapis.com','/v1/userinfo'));
      if(info['sub']!=expected.subject||info['email_verified']!=true||info['email'] is! String)throw const CalendarFailure('Calendar account does not match the selected vault.');
      return session;
    }catch(_){session.close();rethrow;}
  }
  void close(){_token=null;_calendars.clear();_http.close();}
  Uri _uri(List<String> path,[Map<String,String>? query])=>Uri(scheme:'https',host:_host,pathSegments:['calendar','v3',...path],queryParameters:query);
  Future<Map<String,dynamic>> _request(String method,Uri uri,{Map<String,Object?>? body,String? etag})async{
    final token=_token;
    if(token==null||uri.scheme!='https'||![_host,'openidconnect.googleapis.com'].contains(uri.host))throw const CalendarFailure('Calendar session closed.');
    final request=http.Request(method,uri)..followRedirects=false;
    request.headers.addAll({'Authorization':'Bearer $token','Accept':'application/json'});
    if(etag!=null)request.headers['If-Match']=etag;
    if(body!=null){request.headers['Content-Type']='application/json; charset=utf-8';request.bodyBytes=utf8.encode(jsonEncode(body));}
    try{
      final response=await _http.send(request).timeout(const Duration(seconds:25));
      final bytes=await response.stream.timeout(const Duration(seconds:25)).fold<List<int>>([],(buffer,chunk){
        if(buffer.length+chunk.length>4*1024*1024)throw const CalendarFailure('Calendar response too large.');
        return buffer..addAll(chunk);
      });
      if(response.statusCode==412||response.statusCode==409)throw const CalendarFailure('Calendar changed. Review refreshed events before trying again.');
      if(response.statusCode!=200&&response.statusCode!=201)throw const CalendarFailure('Calendar request failed. Check account, scope, quota or connectivity.');
      final decoded=jsonDecode(utf8.decode(bytes));
      if(decoded is! Map<String,dynamic>)throw const CalendarFailure('Invalid calendar response.');
      return decoded;
    }on CalendarFailure{rethrow;}catch(_){throw const CalendarFailure('Calendar request could not be completed.');}
  }
  void _verify(DedicatedCalendar calendar){
    if(_calendars[calendar.id]!=calendar||_token==null)throw const CalendarFailure('Select a dedicated calendar first.');
  }
  Future<List<DedicatedCalendar>> find(Workspace workspace) async{
    final matches=<DedicatedCalendar>[];
    String? page;
    for(var n=0;n<20;n++){
      final response=await _request('GET',_uri(['users','me','calendarList'],{'maxResults':'250','minAccessRole':'owner','showHidden':'true',if(page!=null)'pageToken':page}));
      final items=response['items']??const [];
      if(items is! List)throw const CalendarFailure('Invalid calendar list.');
      for(final item in items){
        if(item is! Map||item['description']!=marker(workspace)||item['primary']==true||item['accessRole']!='owner'||item['id'] is! String)continue;
        final id=item['id'] as String;
        if(!_safeId(id))continue;
        final cal=DedicatedCalendar._(id,workspace);_calendars[id]=cal;matches.add(cal);
      }
      final next=response['nextPageToken'];
      if(next==null)return matches;
      if(next is! String||next.isEmpty||next==page||next.length>2048)throw const CalendarFailure('Invalid calendar page.');
      page=next;
    }
    throw const CalendarFailure('Too many calendar pages.');
  }
  Future<DedicatedCalendar> create(Workspace workspace)async{
    if((await find(workspace)).isNotEmpty)throw const CalendarFailure('An existing dedicated calendar was found; select it instead.');
    final map=await _request('POST',_uri(['calendars']),body:{'summary':'Evolyra Life · ${workspace.name}','description':marker(workspace)});
    final id=map['id'];
    if(id is! String||!_safeId(id)||map['description']!=marker(workspace))throw const CalendarFailure('Calendar creation could not be verified.');
    final cal=DedicatedCalendar._(id,workspace);_calendars[id]=cal;return cal;
  }
  CalendarEvent? _event(Object? raw,String calendarId){
    if(raw is! Map||raw['status']=='cancelled'||raw['recurrence']!=null||raw['recurringEventId']!=null||
        (raw['attendees']!=null&&(raw['attendees'] is! List||(raw['attendees'] as List).isNotEmpty))||raw['attendeesOmitted']==true||raw['eventType']!=null&&raw['eventType']!='default')return null;
    final id=raw['id'],etag=raw['etag'],title=raw['summary'],start=raw['start'],end=raw['end'];
    if(id is! String||!_safeId(id)||etag is! String||etag.isEmpty||etag.length>512||etag.contains(RegExp(r'[\r\n]'))||
        title is! String||title.trim().isEmpty||title.length>160||start is! Map||end is! Map)return null;
    try{
      final CalendarSlot slot;
      if(start['date'] is String&&end['date'] is String){
        final date=DateTime.parse(start['date'] as String),finish=DateTime.parse(end['date'] as String);
        if(dayKey(date)!=start['date']||dayKey(finish)!=end['date']||dayKey(DateTime(date.year,date.month,date.day+1))!=dayKey(finish))return null;
        slot=CalendarSlot(title,dayKey(date),-1,30);
      }else if(start['dateTime'] is String&&end['dateTime'] is String){
        final a=start['dateTime'] as String,b=end['dateTime'] as String;
        final zone=RegExp(r'(Z|[+-]\d\d:\d\d)$');
        if(!zone.hasMatch(a)||!zone.hasMatch(b))return null;
        final date=DateTime.parse(a).toLocal(),finish=DateTime.parse(b).toLocal();
        final duration=finish.difference(date).inMinutes;
        if(date.second!=0||date.millisecond!=0||finish.second!=0||finish.millisecond!=0||duration<1||duration>1440)return null;
        slot=CalendarSlot(title,dayKey(date),date.hour*60+date.minute,duration);
      }else{return null;}
      PlannerSnapshot.validateTask(slot.apply(const PlannerTask(id:'validation',workspace:Workspace.personal,title:'',day:'2027-01-01')));
      return CalendarEvent._(id,etag,slot,calendarId);
    }catch(_){return null;}
  }
  Future<CalendarEvents> list(DedicatedCalendar calendar)async{
    _verify(calendar);
    final events=<CalendarEvent>[];
    var skipped=0;
    String? page;
    final ids=<String>{};
    for(var n=0;n<10;n++){
      final map=await _request('GET',_uri(['calendars',calendar.id,'events'],{'maxResults':'250','showDeleted':'false','singleEvents':'false',if(page!=null)'pageToken':page}));
      final items=map['items']??const [];
      if(items is! List)throw const CalendarFailure('Invalid event list.');
      for(final item in items){
        final event=_event(item,calendar.id);
        if(event==null){skipped++;continue;}
        if(!ids.add(event.id))throw const CalendarFailure('Duplicate calendar event.');
        events.add(event);
      }
      final next=map['nextPageToken'];
      if(next==null)return CalendarEvents(List.unmodifiable(events),skipped);
      if(next is! String||next.isEmpty||next==page||next.length>2048)throw const CalendarFailure('Invalid event page.');
      page=next;
    }
    throw const CalendarFailure('Too many calendar events. Narrow the dedicated calendar.');
  }
  Future<CalendarEvent> publish(DedicatedCalendar calendar,PlannerTask task,{CalendarEvent? previous})async{
    _verify(calendar);
    if(task.workspace!=calendar.workspace||task.done)throw const CalendarFailure('Select an open task in this workspace.');
    PlannerSnapshot.validateTask(task);
    final id=previous?.id??await eventIdForTask(task);
    if(previous!=null&&previous.calendarId!=calendar.id)throw const CalendarFailure('Event belongs to another calendar.');
    if(previous!=null&&await eventIdForTask(task)!=id&&await taskIdForEvent(calendar,previous)!=task.id)throw const CalendarFailure('Event is linked to another task.');
    final body=CalendarSlot.fromTask(task).payload;
    final response=previous==null
      ?await _request('POST',_uri(['calendars',calendar.id,'events'],{'sendUpdates':'none'}),body:{'id':id,...body})
      :await _request('PATCH',_uri(['calendars',calendar.id,'events',id],{'sendUpdates':'none'}),body:body,etag:previous.etag);
    final event=_event(response,calendar.id);
    if(event==null||event.id!=id)throw const CalendarFailure('The calendar write could not be verified. Refresh before retrying.');
    return event;
  }
}

/// Explicit review, not background sync. The only write directions are
/// publish an unmatched local task, add an unmatched calendar event, or
/// explicitly choose either side for a linked event. No automatic deletions.
class CalendarReviewRow{
  const CalendarReviewRow(this.task,this.event);
  final PlannerTask? task;
  final CalendarEvent? event;
  bool get differs=>task==null||event==null||!CalendarSlot.fromTask(task!).same(event!.slot);
}
Future<List<CalendarReviewRow>> reviewCalendar(DedicatedCalendar calendar,List<PlannerTask> tasks,List<CalendarEvent> events)async{
  final local=tasks.where((t)=>t.workspace==calendar.workspace).toList();
  final byId={for(final task in local)task.id:task};
  final byEvent={for(final task in local)(await eventIdForTask(task)):task};
  final matched=<String>{};
  final rows=<CalendarReviewRow>[];
  for(final event in events){
    final published=byEvent[event.id],imported=byId[await taskIdForEvent(calendar,event)];
    if(published!=null&&imported!=null&&published.id!=imported.id)throw const CalendarFailure('Ambiguous calendar link.');
    final task=published??imported;
    if(task!=null){if(!matched.add(task.id))throw const CalendarFailure('Duplicate linked event.');if(task.done)continue;}
    rows.add(CalendarReviewRow(task,event));
  }
  for(final task in local){
    if(!task.done&&!matched.contains(task.id)&&!task.id.startsWith('gcal-'))rows.add(CalendarReviewRow(task,null));
  }
  return rows.where((row)=>row.differs).toList();
}
