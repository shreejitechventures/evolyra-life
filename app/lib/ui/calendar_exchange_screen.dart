import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/calendar_exchange.dart';
import '../core/controller.dart';
import '../core/models.dart';
import 'strings.dart';

class CalendarExchangeScreen extends StatefulWidget {
  const CalendarExchangeScreen({super.key,required this.controller,required this.day});
  final PlannerController controller;
  final DateTime day;
  @override
  State<CalendarExchangeScreen> createState()=>_CalendarExchangeScreenState();
}

class _CalendarExchangeScreenState extends State<CalendarExchangeScreen>{
  bool busy=false;
  Words get t=>Words(widget.controller.preferences.language);
  void notice(String message){
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
  }
  Future<void> run(Future<void> Function() action)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await action();}catch(_){notice(t('icsError'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> export() => run(()async{
    final controller=widget.controller;
    final prefix=dayKey(widget.day).substring(0,7);
    final selected=controller.tasks.where((task)=>task.day.startsWith(prefix)&&!task.done).toList();
    if(selected.isEmpty){notice(t('icsEmpty'));return;}
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(t('icsExport')),content:Text('${t('icsPlaintext')}\n\n$prefix · ${selected.length} ${t('tasks')}'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('icsExport')))]));
    if(confirmed!=true||!mounted)return;
    final output=await CalendarExchange.export(selected);
    if(!mounted)return;
    final result=await FilePicker.platform.saveFile(fileName:'Evolyra-Life-$prefix.ics',bytes:Uint8List.fromList(utf8.encode(output)));
    if(result!=null||kIsWeb)notice(t('backupSaveVerify'));
  });
  Future<void> importFile() => run(()async{
    final controller=widget.controller;
    final workspace=controller.preferences.workspace;
    final picked=await FilePicker.platform.pickFiles(allowMultiple:false,type:FileType.any,withReadStream:true,withData:false);
    if(picked==null||!mounted)return;
    final file=picked.files.single;
    if(file.size>CalendarExchange.maxBytes)throw const FormatException('Limit');
    final builder=BytesBuilder(copy:false);
    if(file.readStream!=null){
      await for(final chunk in file.readStream!){
        if(builder.length+chunk.length>CalendarExchange.maxBytes)throw const FormatException('Limit');
        builder.add(chunk);
      }
    }else if(file.bytes!=null){builder.add(file.bytes!);}
    else{throw const FormatException('Unreadable');}
    if(!mounted)return;
    final review=await CalendarExchange.parse(utf8.decode(builder.takeBytes()),workspace,controller.tasks);
    if(!mounted)return;
    final chosen=<String>{for(final task in review.tasks)task.id};
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
      title:Text(t('icsReview')),content:SizedBox(width:500,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('${t('icsSkipped')}: ${review.skipped} · ${t('icsDuplicates')}: ${review.duplicates}'),
        Text(t('icsAddOnly')),
        ...review.tasks.map((task)=>CheckboxListTile(
          value:chosen.contains(task.id),title:Text(task.title),subtitle:Text('${task.day} · ${task.startMinutes<0?t('anytime'):TimeOfDay(hour:task.startMinutes~/60,minute:task.startMinutes%60).format(ctx)}'),
          onChanged:(checked)=>update((){if(checked==true){chosen.add(task.id);}else{chosen.remove(task.id);}}))),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
        FilledButton(onPressed:chosen.isEmpty?null:()=>Navigator.pop(ctx,true),child:Text('${t('icsImport')} (${chosen.length})'))],
    )));
    if(accepted!=true||!mounted||controller.preferences.workspace!=workspace)return;
    final count=await controller.importCalendar(workspace,review.tasks.where((task)=>chosen.contains(task.id)).toList());
    notice('${t('icsAdded')}: $count');
  });
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(t('icsExchange'))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:650),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text(t('icsInfo')),
      const SizedBox(height:20),
      FilledButton.icon(onPressed:busy?null:export,icon:const Icon(Icons.file_download_outlined),label:Text('${t('icsExport')} · ${dayKey(widget.day).substring(0,7)}')),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:busy?null:importFile,icon:const Icon(Icons.file_upload_outlined),label:Text(t('icsImport'))),
      if(busy)const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator()),
    ]))),
  );
}
