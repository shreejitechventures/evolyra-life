import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/day_architect.dart';
import '../core/models.dart';
import 'strings.dart';

class DayArchitectScreen extends StatefulWidget {
  const DayArchitectScreen({super.key,required this.controller});
  final PlannerController controller;
  @override State<DayArchitectScreen> createState()=>_DayArchitectScreenState();
}
class _DayArchitectScreenState extends State<DayArchitectScreen>{
  DateTime date=DateTime.now();
  int start=9*60,end=18*60,buffer=10;
  DayPlan? plan;
  Set<String> selected={};
  bool busy=false;
  Words get t=>Words(widget.controller.preferences.language);
  void reset(){plan=null;selected={};}
  String clock(int minutes)=>MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour:minutes~/60%24,minute:minutes%60));
  Future<void> choose(bool first)async{
    final minute=first?start:end;
    final value=await showTimePicker(context:context,initialTime:TimeOfDay(hour:minute~/60,minute:minute%60));
    if(value!=null&&mounted)setState((){if(first){start=value.hour*60+value.minute;}else{end=value.hour*60+value.minute;}reset();});
  }
  void preview(){
    try{
      final result=buildDayPlan(widget.controller.tasks,dayKey(date),start,end,buffer);
      setState((){plan=result;selected=result.slots.map((s)=>s.task.id).toSet();});
    }catch(_){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('dayWindowError'))));}
  }
  Future<void> apply()async{
    final draft=plan;if(draft==null||selected.isEmpty||busy)return;
    setState(()=>busy=true);
    try{
      await widget.controller.applyDayPlan(draft,selected);
      if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('dayScheduled'))));setState(reset);}
    }catch(_){if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('dayStale'))));setState(reset);}}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(t('dayArchitect'))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:680),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text(t('dayArchitectInfo')),const SizedBox(height:12),
      OutlinedButton.icon(onPressed:busy?null:()async{
        final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
        if(d!=null&&mounted)setState((){date=d;reset();});
      },icon:const Icon(Icons.calendar_today),label:Text(MaterialLocalizations.of(context).formatFullDate(date))),
      Wrap(spacing:8,runSpacing:8,children:[
        OutlinedButton(onPressed:busy?null:()=>choose(true),child:Text('${t('dayStart')}: ${clock(start)}')),
        OutlinedButton(onPressed:busy?null:()=>choose(false),child:Text('${t('dayEnd')}: ${clock(end)}')),
      ]),
      DropdownButtonFormField<int>(initialValue:buffer,decoration:InputDecoration(labelText:t('dayBuffer')),items:[0,5,10,15,30].map((v)=>DropdownMenuItem(value:v,child:Text('$v ${t('minutes')}'))).toList(),
        onChanged:busy?null:(v){if(v!=null)setState((){buffer=v;reset();});}),
      const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:preview,icon:const Icon(Icons.auto_fix_high),label:Text(t('review'))),
      if(plan!=null)...[
        const SizedBox(height:12),
        if(plan!.slots.isEmpty)Text(t('dayNoSlots')),
        ...plan!.slots.map((slot)=>Card(child:CheckboxListTile(value:selected.contains(slot.task.id),onChanged:busy?null:(value)=>setState((){if(value==true){selected.add(slot.task.id);}else{selected.remove(slot.task.id);}}),
          title:Text(slot.task.title),subtitle:Text('${clock(slot.start)} – ${clock(slot.start+slot.task.durationMinutes)}')))),
        if(plan!.slots.isNotEmpty)FilledButton(onPressed:busy||selected.isEmpty?null:apply,child:Text(t('dayApply'))),
      ],
    ]))));
}
