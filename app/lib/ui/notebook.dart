import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/entry.dart';
import '../core/ink.dart';
import '../core/models.dart';
import 'strings.dart';

const palette = [Color(0xff173b32),Color(0xff284fa2),Color(0xffae3b36),Color(0xff997022)];

class NotebookScreen extends StatelessWidget {
  const NotebookScreen({super.key, required this.controller});
  final PlannerController controller;
  Future<void> open(BuildContext context,[PlannerEntry? entry]) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotebookEditor(controller:controller,entry:entry)));
  }
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable:controller,builder:(context,_) {
    final t=Words(controller.preferences.language);
    final entries=controller.entries(EntryKind.notebook);
    return Scaffold(appBar:AppBar(title:Text(t('notebook'))),
      floatingActionButton:FloatingActionButton.extended(onPressed:()=>open(context),icon:const Icon(Icons.add),label:Text(t('newPage'))),
      body:ListView(padding:const EdgeInsets.all(20),children:[
        if(entries.isEmpty) Text(t('inkEmpty')),
        ...entries.map((entry)=>Card(child:ListTile(leading:const Icon(Icons.draw_outlined),title:Text(entry.title),
          subtitle:Text(entry.day),onTap:()=>open(context,entry),
          trailing:IconButton(icon:const Icon(Icons.delete_outline),tooltip:t('delete'),onPressed:() async {
            final accepted=await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(title:Text(t('deleteQuestion')),content:Text(entry.title),
              actions:[TextButton(onPressed:()=>Navigator.pop(dialog,false),child:Text(t('cancel'))),FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:Text(t('delete')))]));
            if(accepted==true) {
              try { await controller.removeEntry(entry); }
              catch (_) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('error')))); }
            }
          })))),
      ]));
  });
}

class NotebookEditor extends StatefulWidget {
  const NotebookEditor({super.key,required this.controller,this.entry});
  final PlannerController controller;
  final PlannerEntry? entry;
  @override
  State<NotebookEditor> createState()=>_NotebookEditorState();
}
class _NotebookEditorState extends State<NotebookEditor> {
  late final Workspace workspace=widget.entry?.workspace??widget.controller.preferences.workspace;
  late final title=TextEditingController(text:widget.entry?.title??'');
  late List<InkStroke> strokes;
  List<List<double>> current=[];
  int color=0;
  String tool='pen',paper='ruled';
  final redo=<InkStroke>[];
  int? pointer;
  bool busy=false,dirty=false,invalid=false;
  Words get t=>Words(widget.controller.preferences.language);
  @override
  void initState() {
    super.initState();
    try { final page=InkPage.decode(widget.entry?.attachment??'');strokes=[...page.strokes];paper=page.paper; }
    catch (_) { strokes=[];invalid=true; }
  }
  @override
  void dispose(){title.dispose();super.dispose();}
  List<double> point(Offset p,Size s)=>[(p.dx/s.width).clamp(0.0,1.0).toDouble(),(p.dy/s.height).clamp(0.0,1.0).toDouble()];
  void finish() {
    if(current.isNotEmpty) {strokes.add(InkStroke(color,current,tool:tool));redo.clear();}
    current=[];pointer=null;dirty=true;
  }
  Future<void> save() async {
    if(title.text.trim().isEmpty || invalid || busy || pointer!=null) return;
    setState(()=>busy=true);
    try {
      final entry=widget.entry??PlannerEntry(id:newId(),workspace:workspace,kind:EntryKind.notebook,title:'',day:dayKey(DateTime.now()));
      await widget.controller.saveEntry(entry.copyWith(title:title.text.trim(),attachment:InkPage(strokes,paper).encode()));
      if(mounted) {setState(()=>dirty=false);Navigator.pop(context);}
    } catch (_) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('error')))); }
    finally {if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(t('notebook')),actions:[TextButton(onPressed:busy||invalid?null:save,child:Text(t('save')))]),
    body:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(16,8,16,0),child:TextField(controller:title,maxLength:160,onChanged:(_)=>setState(()=>dirty=true),decoration:InputDecoration(labelText:t('title')))),
      if(invalid) Padding(padding:const EdgeInsets.all(8),child:Text(t('inkInvalid'))),
      if(dirty) Text(t('unsaved')),
      Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
        for(var i=0;i<palette.length;i++) IconButton(tooltip:'${t('inkColor')} ${i+1}',onPressed:pointer!=null?null:()=>setState(()=>color=i),
          icon:Icon(color==i?Icons.radio_button_checked:Icons.circle,color:palette[i])),
        for(final mode in ['pen','marker','erase']) ChoiceChip(label:Text(t(mode)),selected:tool==mode,onSelected:pointer!=null?null:(_)=>setState(()=>tool=mode)),
        DropdownButton<String>(value:paper,items:['ruled','dotted','blank'].map((v)=>DropdownMenuItem(value:v,child:Text(t(v)))).toList(),onChanged:pointer!=null?null:(v){if(v!=null)setState((){paper=v;dirty=true;});}),
        IconButton(tooltip:t('undo'),onPressed:strokes.isEmpty||pointer!=null?null:()=>setState((){redo.add(strokes.removeLast());dirty=true;}),icon:const Icon(Icons.undo)),
        IconButton(tooltip:t('redo'),onPressed:redo.isEmpty||pointer!=null?null:()=>setState((){strokes.add(redo.removeLast());dirty=true;}),icon:const Icon(Icons.redo)), 
        IconButton(tooltip:t('clearPage'),onPressed:strokes.isEmpty||pointer!=null?null:()async{
          final yes=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(title:Text(t('clearPage')),actions:[
            TextButton(onPressed:()=>Navigator.pop(d,false),child:Text(t('cancel'))),
            FilledButton(onPressed:()=>Navigator.pop(d,true),child:Text(t('clearPage')))]));
          if(yes==true&&mounted)setState((){strokes.clear();redo.clear();dirty=true;});
        },icon:const Icon(Icons.delete_sweep_outlined)),
      ])),
      Expanded(child:Padding(padding:const EdgeInsets.all(16),child:Center(child:AspectRatio(aspectRatio:0.7071,child:LayoutBuilder(builder:(context,box){
        final size=Size(box.maxWidth,box.maxHeight);
        final page=InkPage(strokes);
        return ClipRRect(borderRadius:BorderRadius.circular(10),child:Listener(
          behavior:HitTestBehavior.opaque,
          onPointerDown:(e){
            if(pointer!=null||invalid||busy||page.pointCount>=InkPage.maxPoints) return;
            setState((){pointer=e.pointer;current=[point(e.localPosition,size)];});
          },
          onPointerMove:(e){
            if(e.pointer!=pointer||page.pointCount+current.length>=InkPage.maxPoints)return;
            setState(()=>current.add(point(e.localPosition,size)));
          },
          onPointerUp:(e){if(e.pointer==pointer)setState(finish);},
          onPointerCancel:(e){if(e.pointer==pointer)setState(finish);},
          child:CustomPaint(painter:_PaperPainter([...strokes,if(current.isNotEmpty) InkStroke(color,current,tool:tool)],paper),size:size),
        ));
      }))))),
    ])));
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.strokes,this.paper);
  final String paper;
  final List<InkStroke> strokes;
  @override
  void paint(Canvas canvas,Size size) {
    canvas.drawRect(Offset.zero&size,Paint()..color=const Color(0xfffffdf5));
    final lines=Paint()..color=const Color(0xffe0e3dc)..strokeWidth=0.7;
    if(paper=='ruled')for(double y=24;y<size.height;y+=24) canvas.drawLine(Offset(0,y),Offset(size.width,y),lines);
    if(paper=='dotted')for(double y=20;y<size.height;y+=20)for(double x=20;x<size.width;x+=20)canvas.drawCircle(Offset(x,y),.8,lines);
    canvas.saveLayer(Offset.zero&size,Paint());
    for(final s in strokes) {
      if(s.points.isEmpty)continue;
      final paint=Paint()..color=(s.tool=='marker'?palette[s.color].withValues(alpha:.32):palette[s.color])..strokeWidth=(s.tool=='marker'?12:s.tool=='erase'?24:2.3)..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke;
      if(s.tool=='erase')paint.blendMode=BlendMode.clear;
      final first=Offset(s.points.first[0]*size.width,s.points.first[1]*size.height);
      if(s.points.length==1){canvas.drawCircle(first,paint.strokeWidth/2,paint..style=PaintingStyle.fill);continue;}
      final path=Path()..moveTo(first.dx,first.dy);
      for(final p in s.points.skip(1))path.lineTo(p[0]*size.width,p[1]*size.height);
      canvas.drawPath(path,paint);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _PaperPainter oldDelegate)=>true;
}
