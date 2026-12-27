import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:evolyra_life/core/calendar_exchange.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:sembast/sembast_memory.dart';

void main(){
  test('Unicode folding, escaped title, date and midnight crossing round trip',()async{
    final tasks=[
      PlannerTask(id:'a',workspace:Workspace.personal,title:'ગુજરાતી, Hindi; '+List.filled(16,'યોજના').join(' '),day:'2027-01-05',notes:'PRIVATE',startMinutes:1420,durationMinutes:40),
      const PlannerTask(id:'b',workspace:Workspace.personal,title:'All day',day:'2027-01-06'),
      const PlannerTask(id:'c',workspace:Workspace.personal,title:'Completed',day:'2027-01-06',done:true),
    ];
    final data=await CalendarExchange.export(tasks,now:DateTime.utc(2026,12,31));
    expect(data,contains('DTEND:20270106T002000'));
    expect(data,contains('DTSTART;VALUE=DATE:20270106'));
    expect(data, isNot(contains('PRIVATE')));
    expect(data,isNot(contains('Completed')));
    expect(data.split('\r\n').every((line)=>utf8.encode(line).length<=75),isTrue);
    final result=await CalendarExchange.parse(data,Workspace.business,[]);
    expect(result.skipped,0);
    expect(result.tasks.length,2);
    expect(result.tasks.first.title,tasks.first.title);
    expect(result.tasks.first.durationMinutes,40);
    expect(result.tasks.first.startMinutes,1420);
    expect(result.tasks.last.startMinutes,-1);
    expect(result.tasks.every((task)=>task.workspace==Workspace.business),isTrue);
    final duplicates=await CalendarExchange.parse(data,Workspace.personal,tasks);
    expect(duplicates.duplicates,2);
  });
  test('unsupported recurrence, named zone and invalid date skip instead of guessing',()async{
    String event(String uid,String date,[String extra=''])=>'BEGIN:VEVENT\nUID:$uid\nSUMMARY:Event\n$date\n$extra\nEND:VEVENT\n';
    final data='BEGIN:VCALENDAR\nVERSION:2.0\n'
      +event('1','DTSTART;TZID=Asia/Kolkata:20270101T100000')
      +event('2','DTSTART:20270101T100000','RRULE:FREQ=DAILY')
      +event('3','DTSTART;VALUE=DATE:20270231')
      +event('4','DTSTART:20270101T100000Z')
      +event('4','DTSTART:20270101T100000Z')
      +'END:VCALENDAR\n';
    final result=await CalendarExchange.parse(data,Workspace.personal,[]);
    expect(result.skipped,3);expect(result.duplicates,1);expect(result.tasks.length,1);
    final local=DateTime.utc(2027,1,1,10).toLocal();
    expect(result.tasks.single.day,dayKey(local));
    expect(result.tasks.single.startMinutes,local.hour*60+local.minute);
  });
  test('add only import preserves edited records and checks workspace',()async{
    final store=PlannerStore(await newDatabaseFactoryMemory().openDatabase('calendar-test'));
    try{
      final input=await CalendarExchange.export([const PlannerTask(id:'a',workspace:Workspace.personal,title:'Event',day:'2027-01-01')]);
      final parsed=await CalendarExchange.parse(input,Workspace.personal,[]);
      expect(await store.importCalendar(Workspace.personal,parsed.tasks),1);
      await store.writeTask(parsed.tasks.single.copyWith(title:'Edited'));
      expect(await store.importCalendar(Workspace.personal,parsed.tasks),0);
      expect((await store.readTasks()).single.title,'Edited');
      await store.writePreferences(const Preferences(workspace:Workspace.business));
      await expectLater(store.importCalendar(Workspace.personal,parsed.tasks),throwsStateError);
    }finally{await store.close();}
  });
}
