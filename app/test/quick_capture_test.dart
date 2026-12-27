import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/core/quick_capture.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('Monthly bill capture uses next calendar occurrence and exact time',(){
    final task=parseQuickCapture('Pay bill every 5th at 10am',DateTime(2027,1,6),Workspace.personal);
    expect(task.title,'Pay bill');expect(task.day,'2027-02-05');expect(task.startMinutes,600);
    expect(task.recurrence,Recurrence.monthly);expect(task.monthlyDay,5);
  });
  test('Monthly recurrence preserves original day in shorter months',(){
    final feb=nextOccurrence(DateTime(2027,1,31),Recurrence.monthly,monthlyDay:31)!;
    expect(dayKey(feb),'2027-02-28');expect(dayKey(nextOccurrence(feb,Recurrence.monthly,monthlyDay:31)!),'2027-03-31');
  });
  test('Capture translates known phrases, leaves dates invalid or unknown untouched',(){
    final task=parseQuickCapture('Read tomorrow at 8:30 pm for 25 min !high',DateTime(2027,1,1),Workspace.student);
    expect(task.title,'Read');expect(task.day,'2027-01-02');expect(task.startMinutes,1230);expect(task.durationMinutes,25);expect(task.priority,Priority.high);
    final raw=parseQuickCapture('Pay on 2027-02-31',DateTime(2027,1,1),Workspace.personal);
    expect(raw.title,'Pay on 2027-02-31');
    expect(raw.day,'2027-01-01');
  });
}
