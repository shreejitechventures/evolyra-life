import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/controller.dart';
import '../core/gemini_tasks.dart';
import '../core/models.dart';
import 'strings.dart';

class AiPlannerScreen extends StatefulWidget{
  const AiPlannerScreen({super.key,required this.controller});
  final PlannerController controller;
  @override State<AiPlannerScreen> createState()=>_AiPlannerScreenState();
}
class _AiPlannerScreenState extends State<AiPlannerScreen>{
  final keyInput=TextEditingController(),prompt=TextEditingController();
  final client=http.Client();
  List<String> models=[];
  String? model;
  bool consent=false,busy=false;
  List<PlannerTask> suggestions=[],added=[];
  Set<String> selected={};
  Words get t=>Words(widget.controller.preferences.language);
  @override void dispose(){keyInput.dispose();prompt.dispose();client.close();super.dispose();}
  void notice(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
  Future<void> run(Future<void> Function() action)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await action();}on AiRequestError{notice(t('aiError'));}catch(_){notice(t('error'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> findModels()=>run(()async{
    final values=await GeminiTaskAssistant(client,keyInput.text.trim()).listModels();
    if(mounted)setState((){models=values;model=values.isEmpty?null:values.first;});
  });
  Future<void> generate()=>run(()async{
    final selectedModel=model;if(!consent||selectedModel==null)return;
    final workspace=widget.controller.preferences.workspace;
    final results=await GeminiTaskAssistant(client,keyInput.text.trim()).suggest(selectedModel,prompt.text.trim(),DateTime.now(),workspace);
    if(mounted)setState((){suggestions=results;selected=results.map((task)=>task.id).toSet();});
  });
  Future<void> save()=>run(()async{
    final tasks=suggestions.where((task)=>selected.contains(task.id)).toList();
    int count=0;
    for(final task in tasks){
      if(!mounted)break;
      await widget.controller.saveTask(task);
      added.add(task);count++;
      selected.remove(task.id);suggestions.removeWhere((s)=>s.id==task.id);
    }
    notice('${t('aiAdded')}: $count');
  });
  Future<void> undo()=>run(()async{
    final c=widget.controller;var removed=0;
    for(final task in [...added]){
      final matches=c.tasks.where((t)=>t.id==task.id);
      if(matches.isNotEmpty&&jsonEncode(matches.first.toMap())==jsonEncode(task.toMap())){
        await c.removeTask(matches.first);removed++;
      }
      added.remove(task);
    }
    notice('${t('aiUndone')}: $removed');
  });
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(t('aiAssistant'))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:750),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text(t('aiPrivacy')),const SizedBox(height:12),
      TextField(controller:keyInput,obscureText:true,autocorrect:false,enableSuggestions:false,maxLength:256,enabled:!busy,
        decoration:InputDecoration(labelText:t('aiKey')),onChanged:(_)=>setState((){model=null;models=[];suggestions=[];selected={};consent=false;})),
      OutlinedButton.icon(onPressed:busy||keyInput.text.trim().isEmpty?null:findModels,icon:const Icon(Icons.list),label:Text(t('aiModels'))),
      if(models.isNotEmpty)DropdownButtonFormField<String>(initialValue:model,isExpanded:true,items:models.map((v)=>DropdownMenuItem(value:v,child:Text(v.substring(7),overflow:TextOverflow.ellipsis))).toList(),
        onChanged:busy?null:(v)=>setState(()=>model=v),decoration:InputDecoration(labelText:t('aiModel'))),
      const SizedBox(height:12),
      TextField(controller:prompt,maxLength:4000,maxLines:5,enabled:!busy,decoration:InputDecoration(labelText:t('aiPrompt')),onChanged:(_)=>setState((){consent=false;suggestions=[];selected={};})),
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v??false),title:Text(t('aiConsent'))),
      FilledButton.icon(onPressed:busy||!consent||model==null||prompt.text.trim().isEmpty?null:generate,icon:const Icon(Icons.auto_awesome),label:Text(t('aiSuggest'))),
      if(busy)const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator()),
      if(suggestions.isNotEmpty)...[
        const SizedBox(height:16),Text(t('aiReview'),style:Theme.of(context).textTheme.titleLarge),
        ...suggestions.map((task)=>Card(child:CheckboxListTile(value:selected.contains(task.id),onChanged:busy?null:(v)=>setState((){if(v==true){selected.add(task.id);}else{selected.remove(task.id);}}),
          title:Text(task.title),subtitle:Text('${task.day} · ${task.startMinutes<0?t('anytime'):MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour:task.startMinutes~/60,minute:task.startMinutes%60))} · ${task.durationMinutes} ${t('minutes')}')))),
        FilledButton(onPressed:busy||selected.isEmpty?null:save,child:Text(t('aiAddSelected'))),
      ],
      if(added.isNotEmpty)TextButton(onPressed:busy?null:undo,child:Text(t('aiUndo'))),
    ]))));
}
