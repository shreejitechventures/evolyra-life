import 'models.dart';

class DueReminder{
  const DueReminder(this.task,this.lastDue,this.count,this.total);
  final PlannerTask task;
  final DateTime lastDue;
  final int count,total;
}

/// Foreground reminder indicators. No OS notifications or network calls.
List<DueReminder> dueReminders(Iterable<PlannerTask> tasks,DateTime now){
  final result=<DueReminder>[];
  final current=now.toLocal();
  for(final task in tasks){
    if(task.done||task.startMinutes<0||task.reminderOffsets.isEmpty)continue;
    final date=DateTime.tryParse(task.day);
    if(date==null)continue;
    final start=DateTime(date.year,date.month,date.day,task.startMinutes~/60,task.startMinutes%60);
    if(!current.isBefore(start.add(Duration(minutes:task.durationMinutes))))continue;
    final due=task.reminderOffsets.map((minutes)=>start.subtract(Duration(minutes:minutes))).where((time)=>!time.isAfter(current)).toList()..sort();
    if(due.isNotEmpty)result.add(DueReminder(task,due.last,due.length,task.reminderOffsets.length));
  }
  return result..sort((a,b)=>b.lastDue.compareTo(a.lastDue));
}

/// Coalesce simultaneous alerts and return the nearest 60 UTC instants.
/// Use the device's time-zone rules for each date, including DST changes.
List<DateTime> upcomingReminderTimes(Iterable<PlannerTask> tasks,DateTime now,
    {int limit=60,Duration horizon=const Duration(days:30)}){
  final end=now.add(horizon);
  final times=<DateTime>{};
  for(final task in tasks){
    if(task.done||task.startMinutes<0)continue;
    final date=DateTime.tryParse(task.day);
    if(date==null)continue;
    final start=DateTime(date.year,date.month,date.day,task.startMinutes~/60,task.startMinutes%60);
    if(start.hour!=task.startMinutes~/60||start.minute!=task.startMinutes%60)continue;
    for(final offset in task.reminderOffsets){
      final at=start.subtract(Duration(minutes:offset));
      if(at.isAfter(now)&&!at.isAfter(end))times.add(at.toUtc());
    }
  }
  return (times.toList()..sort()).take(limit).toList();
}
