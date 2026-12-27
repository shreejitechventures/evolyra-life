import 'package:evolyra_life/core/automation.dart';
import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/entry.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

PlannerEntry rule(String id,Workspace workspace,{String state='active'})=>PlannerEntry(id:id,workspace:workspace,kind:EntryKind.automations,title:'Review project',day:'2027-01-01',category:'weekdays',state:state,value:601,target:30);

void main(){
  test('Automation execution is idempotent, workspace scoped and preserves undo history',()async{
    final c=PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('automation')));
    try{
      await c.load();
      final r=rule('a',Workspace.personal);
      await c.saveEntry(r);
      await c.saveEntry(rule('paused',Workspace.personal,state:'paused'));
      await c.updatePreferences(const Preferences(workspace:Workspace.business));
      await c.saveEntry(rule('b',Workspace.business));
      final monday=DateTime(2027,1,4);
      expect(await c.store.runAutomations(Workspace.personal,DateTime(2027,1,2)),0);
      expect(await c.store.runAutomations(Workspace.personal,monday),1);
      expect(await c.store.runAutomations(Workspace.personal,monday),0);
      expect((await c.store.readTasks()).where((t)=>t.id==AutomationRule(r).taskId(monday)).single.startMinutes,600);
      expect(await c.store.undoAutomation(Workspace.business,'a',monday),false);
      expect(await c.store.undoAutomation(Workspace.personal,'a',monday),true);
      expect(await c.store.runAutomations(Workspace.personal,monday),0);
      expect((await c.store.readEntries()).singleWhere((e)=>e.id=='a').logs,contains('2027-01-04'));
    }finally{await c.store.close();c.dispose();}
  });
}
