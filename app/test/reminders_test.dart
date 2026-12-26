import 'package:flutter_test/flutter_test.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/snapshot.dart';
import 'package:evolyra_life/core/reminders.dart';

void main(){
  const task=PlannerTask(id:'a',workspace:Workspace.personal,title:'Task',day:'2027-01-02',startMinutes:15,durationMinutes:30,reminderMinutes:0,additionalReminders:[5,15,60,1440]);
  test('five reminders include earlier day and expire after time block',(){
    expect(dueReminders([task],DateTime(2027,1,1,0,14)),isEmpty);
    expect(dueReminders([task],DateTime(2027,1,1,0,15)).single.count,1);
    expect(dueReminders([task],DateTime(2027,1,1,23,16)).single.count,2);
    expect(dueReminders([task],DateTime(2027,1,2,0,15)).single.count,5);
    expect(dueReminders([task],DateTime(2027,1,2,0,45)),isEmpty);
    expect(dueReminders([task.copyWith(done:true)],DateTime(2027,1,2,0,15)),isEmpty);
    expect(dueReminders([task.copyWith(startMinutes:-1)],DateTime(2027,1,2,0,15)),isEmpty);
  });
  test('old snapshots remain importable; strict new limits; bad offsets rejected',(){
    final old=task.copyWith(additionalReminders:[],reminderMinutes:15).toMap();
    final imported=PlannerSnapshot.fromMap({'schema':2,'tasks':[old],'entries':[]});
    expect(imported.tasks.single.reminderOffsets,[15]);
    expect(PlannerSnapshot.fromMap(PlannerSnapshot([task]).toMap()).tasks.single.reminderOffsets,[0,5,15,60,1440]);
    expect(()=>PlannerSnapshot.validateTask(task.copyWith(additionalReminders:[0])),throwsFormatException);
    expect(()=>PlannerSnapshot.validateTask(task.copyWith(additionalReminders:[1,2,3,4,5])),throwsFormatException);
    expect(()=>PlannerSnapshot.validateTask(task.copyWith(additionalReminders:[10081])),throwsFormatException);
    expect(()=>PlannerSnapshot.validateTask(task.copyWith(reminderMinutes:-1)),throwsFormatException);
  });
  test('device alerts coalesce and honor horizon, previous day and completion',(){
    final now=DateTime(2027,1,1);
    final times=upcomingReminderTimes([task,task.copyWith(id:'other'),
      task.copyWith(id:'old',day:'2026-12-30'),task.copyWith(id:'later',day:'2027-02-05')],now);
    expect(times.length,5);
    expect(times.first,DateTime(2027,1,1,0,15).toUtc());
    expect(times.last,DateTime(2027,1,2,0,15).toUtc());
    expect(upcomingReminderTimes([task],times.first,limit:2),times.skip(1).take(2).toList());
    expect(upcomingReminderTimes([task.copyWith(done:true)],now),isEmpty);
    expect(upcomingReminderTimes([task.copyWith(startMinutes:-1)],now),isEmpty);
    expect(Preferences.fromMap({}).deviceReminders,isFalse);
    expect(Preferences.fromMap(const Preferences(deviceReminders:true).toMap()).deviceReminders,isTrue);
  });
}
