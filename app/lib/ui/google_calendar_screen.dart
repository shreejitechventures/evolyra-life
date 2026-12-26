import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/controller.dart';
import '../core/google_calendar.dart';
import '../core/models.dart';
import '../core/oauth_client.dart';
import 'cloud_connect.dart';
import 'strings.dart';

class GoogleCalendarScreen extends StatefulWidget{
  const GoogleCalendarScreen({super.key,required this.controller,required this.connection});
  final PlannerController controller;
  final CloudConnection connection;
  @override State<GoogleCalendarScreen> createState()=>_GoogleCalendarScreenState();
}
class _GoogleCalendarScreenState extends State<GoogleCalendarScreen>{
  late final workspace=widget.controller.preferences.workspace;
  GoogleCalendarClient? client;
  DedicatedCalendar? calendar;
  AuthCancellation? cancellation;
  List<DedicatedCalendar> calendars=[];
  List<CalendarReviewRow> rows=[];
  int skipped=0;
  bool busy=false,loaded=false;
  Words get t=>Words(widget.controller.preferences.language);
  void notice(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
  @override void dispose(){cancellation?.cancel();client?.close();super.dispose();}
  Future<void> run(Future<void> Function() action) async{
    if(busy)return;
    setState(()=>busy=true);
    try{if(widget.controller.preferences.workspace!=workspace)throw const CalendarFailure('Workspace changed.');await action();}
    catch(_){notice(t('gcalError'));if(mounted)setState((){rows=[];loaded=false;});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<bool> confirm(String title,String info)async=>(await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    title:Text(title),content:SingleChildScrollView(child:Text(info)),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('proceed')))])))??false;
  Future<void> connect()=>run(()async{
    final authorize=widget.connection.authorizeCalendar;
    if(authorize==null)return;
    if(!await confirm(t('gcalConnect'),t('gcalConsent'))||!mounted)return;
    final c=AuthCancellation();cancellation=c;
    final token=await authorize(c);c.check();
    final transport=await GoogleCalendarClient.open(http.Client(),token,widget.connection.identity);
    if(!mounted||c.cancelled){transport.close();return;}
    client=transport;
    await find();
  });
  Future<void> find()async{
    final result=await client!.find(workspace);
    if(!mounted)return;
    setState((){calendars=result;calendar=null;rows=[];loaded=false;});
  }
  Future<void> create()=>run(()async{
    if(!await confirm(t('gcalCreate'),t('gcalCreateInfo'))||!mounted)return;
    calendar=await client!.create(workspace);
    await refresh();
  });
  Future<void> refresh()async{
    final selected=calendar;
    if(selected==null)return;
    final result=await client!.list(selected);
    final review=await reviewCalendar(selected,widget.controller.tasks,result.events);
    if(mounted)setState((){rows=review;skipped=result.skipped;loaded=true;});
  }
  String describe(CalendarSlot slot)=>'${slot.title}\n${slot.day} · ${slot.minute<0?t('anytime'):TimeOfDay(hour:slot.minute~/60,minute:slot.minute%60).format(context)} · ${slot.minute<0?'': '${slot.duration} ${t('minutes')}'}';
  Future<void> publish(CalendarReviewRow row)=>run(()async{
    final task=row.task,selected=calendar;
    if(task==null||selected==null)return;
    if(!await confirm(t('gcalKeepPlanner'),'${t('gcalPlaintext')}\n\n${describe(CalendarSlot.fromTask(task))}')||!mounted)return;
    final matches=(await widget.controller.store.readTasks()).where((item)=>item.id==task.id).toList();
    if(matches.length!=1||jsonEncode(matches.single.toMap())!=jsonEncode(task.toMap()))throw const CalendarFailure('Planner task changed.');
    await client!.publish(selected,task,previous:row.event);
    await refresh();
  });
  Future<void> receive(CalendarReviewRow row)=>run(()async{
    final event=row.event,selected=calendar;
    if(event==null||selected==null)return;
    if(!await confirm(t('gcalUseCalendar'),describe(event.slot))||!mounted)return;
    // Re-read the event and compare ETag before writing a planner record.
    final matches=(await client!.list(selected)).events.where((item)=>item.id==event.id).toList();
    if(matches.length!=1||matches.single.etag!=event.etag)throw const CalendarFailure('Calendar event changed.');
    final task=row.task??PlannerTask(id:await taskIdForEvent(selected,event),workspace:workspace,title:event.slot.title,day:event.slot.day);
    await widget.controller.applyCalendarReview(workspace,row.task,event.slot.apply(task));
    await refresh();
  });
  void disconnect(){
    cancellation?.cancel();client?.close();
    setState((){client=null;calendar=null;calendars=[];rows=[];loaded=false;});
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(t('gcalTitle'))),body:Center(
    child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:780),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text(t('gcalConsent')),const SizedBox(height:12),
      if(client==null)FilledButton.icon(onPressed:busy?null:connect,icon:const Icon(Icons.calendar_month_outlined),label:Text(t('gcalConnect')))
      else...[
        Wrap(spacing:8,runSpacing:8,children:[
          if(calendar==null)OutlinedButton(onPressed:busy?null:()=>run(find),child:Text(t('gcalFind')))
          else FilledButton.tonalIcon(onPressed:busy?null:()=>run(refresh),icon:const Icon(Icons.sync),label:Text(t('gcalReview'))),
          TextButton(onPressed:busy?null:disconnect,child:Text(t('cloudDisconnect'))),
        ]),
        if(calendar==null)...[
          if(calendars.isEmpty)FilledButton.icon(onPressed:busy?null:create,icon:const Icon(Icons.add),label:Text(t('gcalCreate'))),
          ...calendars.map((item)=>ListTile(title:Text('Evolyra Life · ${workspace.name}'),subtitle:Text(item.id),onTap:busy?null:()=>run(()async{calendar=item;await refresh();}))),
        ]else...[
          const SizedBox(height:12),Text('Evolyra Life · ${workspace.name}',style:Theme.of(context).textTheme.titleLarge),
          Text(t('gcalReviewInfo')),if(loaded)Text('${t('icsSkipped')}: $skipped · ${t('gcalChanges')}: ${rows.length}'),
          if(loaded&&rows.isEmpty)Text(t('gcalNoChanges')),
          if(rows.length>100)Text(t('gcalBatch')),
          ...rows.take(100).map((row)=>Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(row.task!=null)...[Text(t('gcalPlanner'),style:Theme.of(context).textTheme.labelMedium),Text(describe(CalendarSlot.fromTask(row.task!)))],
            if(row.event!=null)...[const SizedBox(height:8),Text(t('gcalRemote'),style:Theme.of(context).textTheme.labelMedium),Text(describe(row.event!.slot))],
            const SizedBox(height:12),
            Wrap(spacing:8,runSpacing:8,children:[
              if(row.task!=null)OutlinedButton(onPressed:busy?null:()=>publish(row),child:Text(t('gcalKeepPlanner'))),
              if(row.event!=null)FilledButton.tonal(onPressed:busy?null:()=>receive(row),child:Text(t('gcalUseCalendar'))),
            ]),
          ])))),
        ],
      ],
      if(busy)...[const SizedBox(height:12),const LinearProgressIndicator(),
        if(client==null)TextButton(onPressed:()=>cancellation?.cancel(),child:Text(t('cancel')))],
    ])),
  ));
}
