import 'package:evolyra_life/core/day_architect.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('Day architect fits higher priority first, respects fixed blocks and buffer',(){
    const scheduled=PlannerTask(id:'fixed',workspace:Workspace.personal,title:'Meeting',day:'2027-01-01',startMinutes:600,durationMinutes:60);
    const high=PlannerTask(id:'high',workspace:Workspace.personal,title:'Important',day:'2027-01-01',durationMinutes:45,priority:Priority.high);
    const another=PlannerTask(id:'another',workspace:Workspace.personal,title:'Read',day:'2027-01-01',durationMinutes:60);
    final plan=buildDayPlan([scheduled,high,another],'2027-01-01',540,780,10);
    expect(plan.slots.map((s)=>s.task.id),['high','another']);
    expect(plan.slots.map((s)=>s.start),[540,670]);
    expect(high.startMinutes,-1);
  });
}
