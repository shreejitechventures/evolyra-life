import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/models.dart';
import '../core/pdf_planner.dart';
import 'strings.dart';

class PdfExportScreen extends StatefulWidget {
  const PdfExportScreen({super.key,required this.controller});
  final PlannerController controller;
  @override
  State<PdfExportScreen> createState()=>_PdfExportScreenState();
}
class _PdfExportScreenState extends State<PdfExportScreen>{
  DateTime selected=DateTime.now();
  int year=DateTime.now().year.clamp(2020,2040).toInt();
  bool busy=false;
  Words get t=>Words(widget.controller.preferences.language);

  Future<Uint8List> _titleImage(String title) async {
    final painter=TextPainter(text:TextSpan(text:title,style:const TextStyle(fontSize:15,color:Colors.black)),
      textDirection:TextDirection.ltr,locale:Locale(widget.controller.preferences.language));
    painter.layout(maxWidth:380);
    final recorder=ui.PictureRecorder();
    final canvas=Canvas(recorder)..scale(2,2);
    canvas.drawRect(Rect.fromLTWH(0,0,380,painter.height+4),Paint()..color=Colors.white);
    painter.paint(canvas,const Offset(0,2));
    final picture=recorder.endRecording();
    final image=await picture.toImage(760,((painter.height+4)*2).ceil());
    final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
    image.dispose();picture.dispose();painter.dispose();
    if(bytes==null) throw StateError('Unable to render task title.');
    return bytes.buffer.asUint8List();
  }

  Future<void> export(String mode) async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      final Uint8List bytes;
      final String filename;
      if(mode=='year'){
        bytes=await annualPlanner(year);
        filename='Evolyra-Life-$year-Planner.pdf';
      }else{
        final first=mode=='week'?weekStart(selected):DateTime(selected.year,selected.month,1);
        final last=mode=='week'?moveDays(first,6):DateTime(selected.year,selected.month+1,0);
        final tasks=widget.controller.tasks.where((task)=>task.day.compareTo(dayKey(first))>=0&&task.day.compareTo(dayKey(last))<=0).toList();
        if(tasks.length>300){
          if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('pdfLimit'))));
          return;
        }
        final rows=<PdfTaskRow>[];
        for(final task in tasks){
          if(!mounted)return;
          rows.add(PdfTaskRow(task,await _titleImage(task.title)));
        }
        bytes=await taskPlanPdf(first,last,rows);
        filename='Evolyra-Life-$mode-${dayKey(first)}.pdf';
      }
      if(!mounted)return;
      final result=await FilePicker.platform.saveFile(dialogTitle:t('pdfPlanner'),fileName:filename,bytes:bytes);
      if((result!=null||kIsWeb)&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('pdfSaved'))));
    }catch(_){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('error'))));
    }finally{if(mounted)setState(()=>busy=false);}
  }

  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(t('pdfPlanner'))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:650),child:ListView(padding:const EdgeInsets.all(20),children:[
      Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(t('yearlyPdf'),style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:8),Text(t('yearlyPdfInfo')),
        const SizedBox(height:12),DropdownButtonFormField<int>(initialValue:year,isExpanded:true,items:List.generate(21,(i)=>2020+i).map((y)=>DropdownMenuItem(value:y,child:Text('$y'))).toList(),
          onChanged:busy?null:(y){if(y!=null)setState(()=>year=y);}),
        const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:()=>export('year'),icon:const Icon(Icons.picture_as_pdf_outlined),label:Text(t('exportPdf'))),
      ]))),
      const SizedBox(height:12),
      Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(t('personalPdf'),style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:8),Text(t('personalPdfInfo')),
        const SizedBox(height:12),OutlinedButton.icon(onPressed:busy?null:()async{
          final d=await showDatePicker(context:context,initialDate:selected,firstDate:DateTime(2000),lastDate:DateTime(2100));
          if(d!=null&&mounted)setState(()=>selected=d);
        },icon:const Icon(Icons.calendar_today),label:Text(MaterialLocalizations.of(context).formatFullDate(selected))),
        const SizedBox(height:12),Wrap(spacing:8,runSpacing:8,children:[
          FilledButton.tonal(onPressed:busy?null:()=>export('week'),child:Text(t('weeklyPdf'))),
          FilledButton.tonal(onPressed:busy?null:()=>export('month'),child:Text(t('monthlyPdf'))),
        ]),
      ]))),
      if(busy)const Padding(padding:EdgeInsets.all(16),child:LinearProgressIndicator()),
    ]))));
}
