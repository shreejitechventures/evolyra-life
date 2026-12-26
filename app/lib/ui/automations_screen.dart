import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/entry.dart';
import '../core/models.dart';
import 'strings.dart';

class AutomationsScreen extends StatefulWidget{
  const AutomationsScreen({super.key,required this.controller});
  final PlannerController controller;
  @override State<AutomationsScreen> createState()=>_AutomationsScreenState();
}
class _AutomationsScreenState extends State<AutomationsScreen>{
  bool busy=false;
  PlannerController get c=>widget.controller;
  Words get t=>Words(c.preferences.language);
  void notice(String value){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value)));}
  Future<void> run(Future<void> Function() action)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await action();}catch(_){notice(t('error'));}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> edit([PlannerEntry? entry])async{
    final result=await showDialog<PlannerEntry>(context:context,builder:(_)=>RuleEditor(t:t,workspace:c.preferences.workspace,entry:entry));
    if(result!=null)await run(()=>c.saveEntry(result));
  }
  Future<bool> confirm(String message)async=>(await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
    content:Text(message),actions:[TextButton(onPressed:()=>Navigator.pop(dialog,false),child:Text(t('cancel'))),FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:Text(t('proceed')))])))??false;
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:c,builder:(context,_){
    final rules=c.entries(EntryKind.automations);
    return Scaffold(appBar:AppBar(title:Text(t('automations'))),
      floatingActionButton:FloatingActionButton.extended(onPressed:busy?null:()=>edit(),icon:const Icon(Icons.add),label:Text(t('newRule'))),
      body:ListView(padding:const EdgeInsets.fromLTRB(20,20,20,100),children:[
        Text(t('automationInfo')),const SizedBox(height:12),
        FilledButton.icon(onPressed:busy?null:()=>run(()async{final added=await c.runTodayAutomations();notice('${t('automationCreated')}: $added');}),icon:const Icon(Icons.play_arrow),label:Text(t('runRules'))),
        const SizedBox(height:12),
        ...rules.map((rule)=>Card(child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Expanded(child:Text(rule.title,style:Theme.of(context).textTheme.titleMedium)),Switch(value:rule.state=='active',onChanged:busy?null:(v)=>run(()=>c.saveEntry(rule.copyWith(state:v?'active':'paused'))))]),
          Text('${t(rule.category)} · ${rule.value==0?t('anytime'):MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour:(rule.value.toInt()-1)~/60,minute:(rule.value.toInt()-1)%60))} · ${rule.target.toInt()} ${t('minutes')}'),
          Text('${t('date')}: ${rule.day}'),const SizedBox(height:8),
          Text('${t('ruleHistory')}: ${rule.logs.isEmpty?t('none'):rule.logs.reversed.take(7).join(', ')}'),
          Wrap(spacing:8,children:[
            TextButton(onPressed:busy?null:()=>edit(rule),child:Text(t('edit'))),
            TextButton(onPressed:busy||!rule.logs.contains(dayKey(DateTime.now()))?null:()=>run(()async{
              if(await confirm(t('undoRuleInfo'))){final undone=await c.undoTodayAutomation(rule);notice(undone?t('ruleUndone'):t('ruleNothingToUndo'));}
            }),child:Text(t('undoRule'))),
            TextButton(onPressed:busy?null:()=>run(()async{if(await confirm(t('deleteQuestion')))await c.removeEntry(rule);}),child:Text(t('delete'))),
          ])
        ])))),
      ]));
  });
}

class RuleEditor extends StatefulWidget{
  const RuleEditor({super.key,required this.t,required this.workspace,this.entry});
  final Words t;final Workspace workspace;final PlannerEntry? entry;
  @override State<RuleEditor> createState()=>_RuleEditorState();
}
class _RuleEditorState extends State<RuleEditor>{
  final form=GlobalKey<FormState>();
  late final title=TextEditingController(text:widget.entry?.title??'');
  late final notes=TextEditingController(text:widget.entry?.detail??'');
  late String category=widget.entry?.category??'daily';
  late bool enabled=widget.entry?.state!='paused';
  late DateTime start=DateTime.tryParse(widget.entry?.day??'')??DateTime.now();
  late int minute=(widget.entry?.value.toInt()??0)-1;
  late int duration=widget.entry?.target.toInt()??30;
  Words get t=>widget.t;
  @override void dispose(){title.dispose();notes.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(
    title:Text(t(widget.entry==null?'newRule':'edit')),
    content:SingleChildScrollView(child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(controller:title,maxLength:160,decoration:InputDecoration(labelText:t('title')),validator:(v)=>v==null||v.trim().isEmpty?t('title'):null),
      TextFormField(controller:notes,maxLength:2000,maxLines:2,decoration:InputDecoration(labelText:t('notes'))),
      DropdownButtonFormField<String>(initialValue:category,items:['daily','weekdays','weekly'].map((v)=>DropdownMenuItem(value:v,child:Text(t(v)))).toList(),
        decoration:InputDecoration(labelText:t('recurrence')),onChanged:(v){if(v!=null)setState(()=>category=v);}),
      OutlinedButton.icon(onPressed:()async{
        final d=await showDatePicker(context:context,initialDate:start,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));if(d!=null&&mounted)setState(()=>start=d);
      },icon:const Icon(Icons.calendar_today),label:Text(MaterialLocalizations.of(context).formatMediumDate(start))),
      Wrap(children:[OutlinedButton.icon(onPressed:()async{
        final value=await showTimePicker(context:context,initialTime:minute<0?TimeOfDay.now():TimeOfDay(hour:minute~/60,minute:minute%60));
        if(value!=null&&mounted)setState(()=>minute=value.hour*60+value.minute);
      },icon:const Icon(Icons.schedule),label:Text(minute<0?t('anytime'):MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour:minute~/60,minute:minute%60)))),
      if(minute>=0)IconButton(onPressed:()=>setState(()=>minute=-1),icon:const Icon(Icons.clear),tooltip:t('anytime'))]),
      DropdownButtonFormField<int>(initialValue:duration,items:({15,30,45,60,90,120,180,duration}.toList()..sort()).map((v)=>DropdownMenuItem(value:v,child:Text('$v ${t('minutes')}'))).toList(),
        decoration:InputDecoration(labelText:t('duration')),onChanged:(v){if(v!=null)setState(()=>duration=v);}),
      SwitchListTile(title:Text(t('enabledRule')),value:enabled,onChanged:(v)=>setState(()=>enabled=v)),
    ]))),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(t('cancel'))),
      FilledButton(onPressed:(){if(!form.currentState!.validate())return;
        final original=widget.entry??PlannerEntry(id:newId(),workspace:widget.workspace,kind:EntryKind.automations,title:'',day:dayKey(start));
        Navigator.pop(context,original.copyWith(title:title.text.trim(),detail:notes.text.trim(),day:dayKey(start),category:category,state:enabled?'active':'paused',value:(minute+1).toDouble(),target:duration.toDouble()));
      },child:Text(t('save')))],
  );
}
