import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'models.dart';

const _green=PdfColor.fromInt(0xff123d32);
const _muted=PdfColor.fromInt(0xff637971);
const _border=PdfColor.fromInt(0xffb9cebf);
const _paper=PdfColor.fromInt(0xfff7f7ef);
const _months=['January','February','March','April','May','June','July','August','September','October','November','December'];
const _days=['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];

DateTime moveDays(DateTime value,int days)=>DateTime(value.year,value.month,value.day+days);
DateTime weekStart(DateTime value)=>moveDays(value,1-value.weekday);
List<DateTime> weeksOfYear(int year){
  if(year<2000||year>2100)throw ArgumentError('Unsupported planner year.');
  final result=<DateTime>[];
  for(var d=weekStart(DateTime(year,1,1));!d.isAfter(DateTime(year,12,31));d=moveDays(d,7)){result.add(d);}
  return result;
}
String _short(DateTime d)=>'${d.day} ${_months[d.month-1].substring(0,3)}';
String _weekId(DateTime day)=>'week-${dayKey(weekStart(day))}';
String _monthId(int month)=>'month-$month';
pw.Widget _link(String label,String destination)=>pw.Link(destination:destination,child:pw.Container(
  padding:const pw.EdgeInsets.symmetric(horizontal:8,vertical:6),decoration:pw.BoxDecoration(color:_paper,border:pw.Border.all(color:_border),borderRadius:pw.BorderRadius.circular(5)),
  child:pw.Text(label,style:const pw.TextStyle(fontSize:10,color:_green))));
pw.Widget _head(String title,String id,List<pw.Widget> tabs)=>pw.Anchor(name:id,child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
  pw.Text('EVOLYRA LIFE',style:pw.TextStyle(color:_green,fontSize:11,fontWeight:pw.FontWeight.bold)),
  pw.SizedBox(height:5),pw.Text(title,style:pw.TextStyle(color:_green,fontSize:28,fontWeight:pw.FontWeight.bold)),pw.SizedBox(height:12),
  pw.Wrap(spacing:6,runSpacing:6,children:tabs),pw.SizedBox(height:14),
]));
pw.Widget _linedBox({required String heading,required double height,required int rows})=>pw.Container(
  height:height,padding:const pw.EdgeInsets.all(8),decoration:pw.BoxDecoration(border:pw.Border.all(color:_border)),
  child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
    pw.Text(heading,style:pw.TextStyle(fontSize:11,color:_green,fontWeight:pw.FontWeight.bold)),
    for(var i=0;i<rows;i++)pw.Expanded(child:pw.Container(decoration:const pw.BoxDecoration(border:pw.Border(bottom:pw.BorderSide(color:_border,width:0.5))))),
  ]));
pw.Page _page(pw.Widget Function() content)=>pw.Page(pageFormat:PdfPageFormat.a4.landscape,margin:const pw.EdgeInsets.all(28),build:(_)=>content());

/// A fully offline, year-independent, stylus-ready template, with named PDF links.
Future<Uint8List> annualPlanner(int year)async{
  final weeks=weeksOfYear(year);
  final document=pw.Document(title:'Evolyra Life $year Planner',author:'Shreeji Tech Ventures');
  document.addPage(_page(()=>pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.stretch,children:[
    _head('$year - Yearly planner','year',[]),
    pw.Text('Yearly vision and quarterly priorities',style:const pw.TextStyle(color:_muted,fontSize:13)),pw.SizedBox(height:12),
    pw.Row(children:[for(var q=1;q<=4;q++)pw.Expanded(child:pw.Padding(padding:const pw.EdgeInsets.all(4),child:_linedBox(heading:'Quarter $q',height:128,rows:5)))]),
    pw.SizedBox(height:18),
    for(var row=0;row<3;row++)pw.Padding(padding:const pw.EdgeInsets.only(bottom:8),child:pw.Row(children:[
      for(var col=1;col<=4;col++)pw.Expanded(child:pw.Padding(padding:const pw.EdgeInsets.symmetric(horizontal:4),
        child:_link(_months[row*4+col-1],_monthId(row*4+col))))
    ])),
    pw.Spacer(),pw.Text('Plan. Progress. Evolve.',style:const pw.TextStyle(color:_muted,fontSize:11))
  ])));
  for(var month=1;month<=12;month++){
    final m=month,first=DateTime(year,month,1),start=weekStart(DateTime(year,month,1));
    document.addPage(_page(()=>pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.stretch,children:[
      _head('${_months[m-1]} $year',_monthId(m),[
        _link('Year','year'),if(m>1)_link('Previous month',_monthId(m-1)),if(m<12)_link('Next month',_monthId(m+1)),
        _link('First week',_weekId(first)),
      ]),
      pw.Row(children:_days.map((d)=>pw.Expanded(child:pw.Container(padding:const pw.EdgeInsets.all(5),color:_green,child:pw.Text(d,style:const pw.TextStyle(color:PdfColors.white,fontSize:10))))).toList()),
      for(var row=0;row<6;row++)pw.Row(children:[
        for(var col=0;col<7;col++)pw.Expanded(child:pw.Container(
          height:55,padding:const pw.EdgeInsets.all(5),decoration:pw.BoxDecoration(border:pw.Border.all(color:_border,width:.5)),
          child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
            if(moveDays(start,row*7+col).month==m)
              pw.Link(destination:_weekId(moveDays(start,row*7+col)),child:pw.Text('${moveDays(start,row*7+col).day}',style:const pw.TextStyle(color:_green,fontSize:10)))
            else pw.Text('${moveDays(start,row*7+col).day}',style:const pw.TextStyle(color:_muted,fontSize:9)),
          ])
        ))
      ]),
      pw.SizedBox(height:10),pw.Text('Select a date to open its weekly page.',style:const pw.TextStyle(fontSize:10,color:_muted)),
    ])));
  }
  for(var index=0;index<weeks.length;index++){
    final i=index,monday=weeks[index],sunday=moveDays(weeks[index],6);
    document.addPage(_page(()=>pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.stretch,children:[
      _head('Week ${i+1} | ${_short(monday)} - ${_short(sunday)}',_weekId(monday),[
        _link('Year','year'),for(final m in {monday,sunday}.where((d)=>d.year==year).map((d)=>d.month).toSet())_link(_months[m-1],_monthId(m)),
        if(i>0)_link('Previous week',_weekId(weeks[i-1])),if(i<weeks.length-1)_link('Next week',_weekId(weeks[i+1])),
      ]),
      pw.Row(children:[for(var d=0;d<7;d++)pw.Expanded(child:pw.Padding(padding:const pw.EdgeInsets.all(2),
        child:_linedBox(heading:'${_days[d]}\n${_short(moveDays(monday,d))}',height:270,rows:9)))]),
      pw.SizedBox(height:10),pw.Row(children:[
        pw.Expanded(child:_linedBox(heading:'Top priorities',height:92,rows:3)),
        pw.SizedBox(width:8),pw.Expanded(child:_linedBox(heading:'Weekly review / notes',height:92,rows:3)),
      ]),
    ])));
  }
  return document.save();
}

class PdfTaskRow {
  const PdfTaskRow(this.task,this.titleImage);
  final PlannerTask task;
  /// The Flutter text engine renders non-Latin titles into PNG images.
  final Uint8List titleImage;
}

String _time(PlannerTask task){
  if(task.startMinutes<0)return 'Anytime';
  return '${(task.startMinutes~/60).toString().padLeft(2,'0')}:${(task.startMinutes%60).toString().padLeft(2,'0')}';
}

Future<Uint8List> taskPlanPdf(DateTime first,DateTime last,List<PdfTaskRow> rows) async {
  if(rows.length>300) throw ArgumentError('Export up to 300 tasks at a time.');
  final document=pw.Document(title:'Evolyra Life Task Plan',author:'Shreeji Tech Ventures');
  document.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,margin:const pw.EdgeInsets.all(30),maxPages:200,
    header:(_)=>pw.Padding(padding:const pw.EdgeInsets.only(bottom:12),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
      pw.Text('Evolyra Life | Task plan',style:pw.TextStyle(fontSize:22,color:_green,fontWeight:pw.FontWeight.bold)),
      pw.Text('${dayKey(first)} to ${dayKey(last)}',style:const pw.TextStyle(fontSize:11,color:_muted)),
    ])),footer:(context)=>pw.Align(alignment:pw.Alignment.centerRight,child:pw.Text('Page ${context.pageNumber}')),
    build:(_)=>[
      if(rows.isEmpty)pw.Text('No scheduled tasks.'),
      for(final row in rows)pw.Container(padding:const pw.EdgeInsets.symmetric(vertical:8),decoration:const pw.BoxDecoration(border:pw.Border(bottom:pw.BorderSide(color:_border,width:.5))),
        child:pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
          pw.SizedBox(width:100,child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
            pw.Text(row.task.day,style:const pw.TextStyle(fontSize:10)),pw.Text('${_time(row.task)} | ${row.task.durationMinutes} min',style:const pw.TextStyle(fontSize:9)),
            pw.Text(row.task.done?'Completed':'Open',style:const pw.TextStyle(fontSize:9,color:_muted)),
          ])),
          pw.Expanded(child:pw.Image(pw.MemoryImage(row.titleImage),fit:pw.BoxFit.contain,alignment:pw.Alignment.topLeft)),
        ]))
    ]));
  return document.save();
}
