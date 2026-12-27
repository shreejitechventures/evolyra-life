import 'dart:convert';
import 'dart:math';
import 'models.dart';

class DaySlot {
  const DaySlot(this.task,this.start);
  final PlannerTask task;
  final int start;
}
class DayPlan {
  const DayPlan(this.day,this.fingerprint,this.slots);
  final String day,fingerprint;
  final List<DaySlot> slots;
}
String dayFingerprint(Iterable<PlannerTask> tasks){
  final sorted=tasks.toList()..sort((a,b)=>a.id.compareTo(b.id));
  return jsonEncode(sorted.map((task)=>task.toMap()).toList());
}

/// Local deterministic, review-only scheduling. Existing appointments are
/// fixed, and no task is shortened or moved without explicit confirmation.
DayPlan buildDayPlan(List<PlannerTask> tasks,String date,int start,int end,int buffer){
  if(start<0||end>1440||start>=end||buffer<0||buffer>60)throw ArgumentError('Invalid planning window.');
  final dayTasks=tasks.where((t)=>t.day==date).toList();
  final candidates=dayTasks.where((t)=>!t.done&&t.startMinutes<0).toList()
    ..sort((a,b){
      final p=b.priority.index.compareTo(a.priority.index);if(p!=0)return p;
      final urgency=((b.urgent?2:0)+(b.important?1:0)).compareTo((a.urgent?2:0)+(a.important?1:0));
      return urgency!=0?urgency:a.id.compareTo(b.id);
    });
  final occupied=dayTasks.where((t)=>t.startMinutes>=0).map((t)=>(start:max(0,t.startMinutes-buffer),end:min(1440,t.startMinutes+t.durationMinutes+buffer))).toList();
  final suggestions=<DaySlot>[];
  for(final task in candidates){
    occupied.sort((a,b)=>a.start.compareTo(b.start));
    var cursor=start;
    for(final interval in occupied){
      if(interval.end<=cursor)continue;
      if(cursor+task.durationMinutes<=interval.start)break;
      cursor=max(cursor,interval.end);
    }
    if(cursor+task.durationMinutes>end)continue;
    suggestions.add(DaySlot(task,cursor));
    occupied.add((start:max(0,cursor-buffer),end:min(1440,cursor+task.durationMinutes+buffer)));
  }
  return DayPlan(date,dayFingerprint(dayTasks),List.unmodifiable(suggestions));
}
