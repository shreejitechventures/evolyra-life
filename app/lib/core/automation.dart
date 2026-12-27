import 'entry.dart';
import 'models.dart';

class AutomationRule {
  const AutomationRule(this.record);
  final PlannerEntry record;

  static void validate(PlannerEntry rule){
    if(rule.kind!=EntryKind.automations||rule.id.length>90||!['daily','weekdays','weekly'].contains(rule.category)||
       !['active','paused'].contains(rule.state)||rule.detail.length>2000||
       !rule.value.isFinite||rule.value<0||rule.value>1440||rule.value!=rule.value.roundToDouble()||
       !rule.target.isFinite||rule.target<5||rule.target>180||rule.target!=rule.target.roundToDouble()){
      throw const FormatException('Invalid automation rule.');
    }
  }
  bool scheduled(DateTime day)=>record.state=='active'&&habitScheduled(record,day);
  String taskId(DateTime day)=>'auto-${record.id}-${dayKey(day)}';
  PlannerTask task(DateTime day)=>PlannerTask(
    id:taskId(day),workspace:record.workspace,title:record.title,notes:record.detail,day:dayKey(day),
    startMinutes:record.value.toInt()-1,durationMinutes:record.target.toInt(),
  );
}
