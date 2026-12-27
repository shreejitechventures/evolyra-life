import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/diary.dart';
import '../core/entry.dart';
import '../core/models.dart';
import 'notebook.dart';
import 'planner_tools.dart';
import 'strings.dart';

const diaryPalette=[Color(0xffefd995),Color(0xffd6e8c4),Color(0xffc1dbea),Color(0xffedc9d7),Color(0xffb4deca),Color(0xfff4d2b2),Color(0xffe3d8ed),Color(0xffbadfd2),Color(0xffc7dfd2),Color(0xfff1e0ab),Color(0xffd1e5b0),Color(0xffbae0e4),Color(0xffdcd0ec),Color(0xffedcfbf),Color(0xffddd7e5)];
const moodPalette=[Color(0xffe0a29d), Color(0xffe6c08d), Color(0xffdfd88b), Color(0xffa8cfaa), Color(0xff69b99d)];
const moodFaces=[Icons.sentiment_very_dissatisfied,Icons.sentiment_dissatisfied,Icons.sentiment_neutral,Icons.sentiment_satisfied,Icons.sentiment_very_satisfied];
const moodWords=['lowMood','tiredMood','okayMood','goodMood','greatMood'];

class DiaryPage extends StatefulWidget {
  const DiaryPage({super.key,required this.controller,required this.section,this.onDay,this.onNavigate,this.inline=false});
  final PlannerController controller;
  final String section;
  final bool inline;
  final void Function(DateTime)? onDay;
  final void Function(String)? onNavigate;
  @override State<DiaryPage> createState()=>_DiaryPageState();
}
class _DiaryPageState extends State<DiaryPage> {
  PlannerController get c=>widget.controller;
  Words get t=>Words(c.preferences.language);
  DateTime day=dateOnly(DateTime.now());
  DateTime offset(DateTime d,int n)=>DateTime(d.year,d.month,d.day+n);
  String dateLabel(DateTime date)=>MaterialLocalizations.of(context).formatMediumDate(date);
  String monthLabel(DateTime date)=>MaterialLocalizations.of(context).formatMonthYear(date);
  List<PlannerEntry> entries(EntryKind kind)=>c.entries(kind);
  PlannerEntry? record(EntryKind kind,String category,DateTime date){
    for(final e in entries(kind)){if(e.category==category&&e.day==dayKey(date))return e;}
    return null;
  }
  Future<void> run(Future<void> Function() action)async{
    try{await action();}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('error'))));}
  }
  Future<void> store(EntryKind kind,String category,DateTime date,{String detail='',double value=0,String unit='',String? state})=>run(()async{
    final old=record(kind,category,date);
    final entry=old??diaryRecord(c.preferences.workspace,kind,category,date);
    await c.saveEntry(entry.copyWith(title:category,detail:detail,value:value,unit:unit,state:state??entry.state));
  });
  Future<void> editText(String label,String initial,Future<void> Function(String) save,{int lines=3,int limit=4000})async{
    var draft=initial;
    final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(label),
      content:TextFormField(initialValue:initial,onChanged:(value)=>draft=value,autofocus:true,maxLines:lines,maxLength:limit,decoration:InputDecoration(labelText:label)),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,draft.trim()),child:Text(t('save')))]));
    if(result!=null&&mounted)await save(result);
  }
  Future<void> pickDay()async{
    final result=await showDatePicker(context:context,initialDate:day,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
    if(result!=null&&mounted)setState(()=>day=result);
  }
  void shift(int n,String unit)=>setState((){
    final next=unit=='year'?DateTime(day.year+n,day.month,1):unit=='month'?DateTime(day.year,day.month+n,1):offset(day,n*(unit=='week'?7:1));
    if(next.year>=2000&&next.year<=2100)day=next;
  });
  Widget dateBar(String unit)=>Row(children:[
    IconButton(tooltip:t('previous'),onPressed:()=>shift(-1,unit),icon:const Icon(Icons.chevron_left)),
    Expanded(child:TextButton(onPressed:pickDay,child:Text(unit=='year'?'${day.year}':unit=='month'?monthLabel(day):dateLabel(day),textAlign:TextAlign.center))),
    IconButton(tooltip:t('next'),onPressed:()=>shift(1,unit),icon:const Icon(Icons.chevron_right)),
  ]);
  Widget title(String s)=>Padding(padding:const EdgeInsets.fromLTRB(0,4,0,10),child:Text(s,style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w500)));
  Widget sub(String s)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Text(s,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w600)));
  Widget card(List<Widget> children,{Color? color})=>Card(color:color,margin:const EdgeInsets.only(bottom:12),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children)));
  Widget paper(List<Widget> children)=>Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children));
  Widget pages(List<Widget> left,List<Widget> right)=>LayoutBuilder(builder:(context,box){
    final wide=box.maxWidth>=790;
    return SingleChildScrollView(padding:const EdgeInsets.fromLTRB(6,6,6,24),child:wide?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:paper(left)),const _Binding(),Expanded(child:paper(right)),
    ]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[paper(left),const Divider(),paper(right)]));
  });
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:c,builder:(context,_){
    return switch(widget.section){
      'year'=>year(), 'habits'=>habits(), 'moodDiary'=>mood(), 'health'=>health(), 'meals'=>meals(), 'grocery'=>grocery(),
      'lists'=>lists(), 'checkIn'=>checkIn(), 'notes'=>notes(),
      _=>const SizedBox.shrink(),
    };
  });

  Widget year(){
    final yearWord=record(EntryKind.diary,'yearWord',DateTime(day.year,1,1));
    final months=List.generate(12,(i)=>monthCard(i+1));
    return pages([title('${t('year')} ${day.year}'),dateBar('year'),
      card([sub(t('yearWord')),TextButton(onPressed:()=>editText(t('yearWord'),yearWord?.detail??'',(v)=>store(EntryKind.diary,'yearWord',DateTime(day.year,1,1),detail:v),lines:1,limit:70),child:Text(yearWord?.detail.isNotEmpty==true?yearWord!.detail:t('add')))]),
      monthGrid(months.take(6).toList())],
      [title(t('yearVision')),OutlinedButton.icon(onPressed:()=>widget.onNavigate?.call('goals'),icon:const Icon(Icons.flag_outlined),label:Text(t('goals'))),const SizedBox(height:10),monthGrid(months.skip(6).toList())]);
  }
  Widget monthGrid(List<Widget> cards)=>LayoutBuilder(builder:(context,box){
    final cols=box.maxWidth>=255?2:1;
    return Wrap(spacing:7,runSpacing:7,children:cards.map((v)=>SizedBox(width:(box.maxWidth-(cols-1)*7)/cols,child:v)).toList());
  });
  Widget monthCard(int month){
    final first=DateTime(day.year,month,1), count=DateTime(day.year,month+1,0).day;
    final offset=c.preferences.mondayFirst?first.weekday-1:first.weekday%7;
    final dark=Theme.of(context).brightness==Brightness.dark;
    return Material(color:dark?Theme.of(context).colorScheme.surfaceContainerHigh:diaryPalette[(month-1)%diaryPalette.length],borderRadius:BorderRadius.circular(12),child:Padding(padding:const EdgeInsets.all(7),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(monthLabel(first),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:11)),
      const SizedBox(height:6),
      GridView.count(crossAxisCount:7,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),mainAxisSpacing:2,crossAxisSpacing:1,children:[
        ...(c.preferences.mondayFirst?['M','T','W','T','F','S','S']:['S','M','T','W','T','F','S']).map((s)=>Center(child:Text(s,style:const TextStyle(fontSize:9,fontWeight:FontWeight.bold)))),
        ...List.generate(offset,(_)=>const SizedBox()),
        ...List.generate(count,(i){
          final d=DateTime(day.year,month,i+1),marked=c.tasks.any((task)=>task.day==dayKey(d))||entries(EntryKind.lists).any((e)=>annualDate(e,d));
          return Tooltip(message:dateLabel(d),child:InkWell(onTap:()=>widget.onDay?.call(d),child:DecoratedBox(decoration:BoxDecoration(borderRadius:BorderRadius.circular(4),border:marked?Border.all(color:Theme.of(context).colorScheme.primary):null),child:Center(child:FittedBox(child:Text('${i+1}',style:const TextStyle(fontSize:10)))))));
        }),
      ]),
    ])));
  }
  Widget habits(){
    final all=entries(EntryKind.habits),count=DateTime(day.year,day.month+1,0).day;
    Future<void> edit([PlannerEntry? e])async{
      final result=await showDialog<PlannerEntry>(context:context,builder:(_)=>EntryEditor(controller:c,kind:EntryKind.habits,workspace:c.preferences.workspace,t:t,entry:e));
      if(result!=null&&mounted)await run(()=>c.saveEntry(result));
    }
    Widget habit(PlannerEntry h)=>card([
      Row(children:[Expanded(child:sub(h.title)),IconButton(tooltip:t('edit'),onPressed:()=>edit(h),icon:const Icon(Icons.edit_outlined)),IconButton(tooltip:t('delete'),onPressed:()=>remove(h),icon:const Icon(Icons.delete_outline))]),
      Text('${habitStreak(h,dateOnly(DateTime.now()))} ${t('streak')}'),
      const SizedBox(height:8),
      GridView.count(crossAxisCount:7,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:List.generate(count,(i){
        final d=DateTime(day.year,day.month,i+1),on=h.logs.contains(dayKey(d));
        return Padding(padding:const EdgeInsets.all(2),child:Material(color:on?const Color(0xff9dceaa):Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(6),child:InkWell(onTap:habitScheduled(h,d)?()=>run(()=>c.logHabit(h,d)):null,child:Center(child:Text('${i+1}')))));
      })),
    ]);
    return pages([title(t('habits')),dateBar('month'),OutlinedButton.icon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:Text(t('add'))),
      if(all.isEmpty)Text(t('noRecords')),...all.map(habit)],[title(t('checkIn')),dateBar('day'),for(final h in all)CheckboxListTile(title:Text(h.title),value:h.logs.contains(dayKey(day)),onChanged:habitScheduled(h,day)?(_)=>run(()=>c.logHabit(h,day)):null)]);
  }
  int? moodIndex(DateTime date){
    final e=record(EntryKind.diary,'mood',date);
    final v=e?.value.toInt()??0;
    return v>=1&&v<=5?v-1:null;
  }
  Future<void> selectMood(DateTime d)async{
    final result=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:Text(dateLabel(d)),content:Column(mainAxisSize:MainAxisSize.min,children:[
      for(var i=0;i<5;i++)ListTile(leading:Icon(moodFaces[i],size:26,color:moodPalette[i]),title:Text(t(moodWords[i])),onTap:()=>Navigator.pop(ctx,i+1)),
      TextButton(onPressed:()=>Navigator.pop(ctx,0),child:Text(t('clearMood'))),
    ])));
    if(result!=null&&mounted){setState(()=>day=d);await store(EntryKind.diary,'mood',d,value:result.toDouble());}
  }
  Widget moodButtons(DateTime d)=>Wrap(spacing:5,runSpacing:5,children:List.generate(5,(i)=>ChoiceChip(label:Icon(moodFaces[i],size:22,semanticLabel:t(moodWords[i])),selected:moodIndex(d)==i,selectedColor:moodPalette[i],onSelected:(_)=>store(EntryKind.diary,'mood',d,value:(i+1).toDouble()))));
  Widget mood(){
    final counts=List.generate(5,(i)=>entries(EntryKind.diary).where((e)=>e.category=='mood'&&e.day.startsWith('${day.year}-')&&e.value==i+1).length);
    return pages([title(t('yearPixels')),dateBar('year'),Text(t('moodTap')),const SizedBox(height:10),
      Wrap(spacing:6,children:List.generate(5,(i)=>Chip(label:Icon(moodFaces[i],semanticLabel:t(moodWords[i])),backgroundColor:moodPalette[i]))),const SizedBox(height:8),
      for(var r=0;r<=31;r++)Row(children:[
        SizedBox(width:19,child:Text(r==0?'':'$r',style:const TextStyle(fontSize:10))),
        for(var m=1;m<=12;m++)Expanded(child:Padding(padding:const EdgeInsets.all(1),child:r==0?Center(child:Text('JFMAMJJASOND'[m-1],style:const TextStyle(fontSize:10))):
          r>DateTime(day.year,m+1,0).day?const SizedBox(height:19):
          _moodPixel(DateTime(day.year,m,r)))),
      ])],[title(t('checkIn')),dateBar('day'),moodButtons(day),const SizedBox(height:12),
      for(var i=0;i<5;i++)card([Row(children:[Icon(moodFaces[i],semanticLabel:t(moodWords[i])),const SizedBox(width:8),Expanded(child:Text(t(moodWords[i]))),Text('${counts[i]}')])])]);
  }
  Widget _moodPixel(DateTime d){
    final i=moodIndex(d);
    return Semantics(button:true,label:'${dateLabel(d)} ${i==null?t('noRecords'):t(moodWords[i])}',child:InkWell(onTap:()=>selectMood(d),child:AspectRatio(aspectRatio:1,child:Container(decoration:BoxDecoration(color:i==null?Theme.of(context).colorScheme.surfaceContainerHighest:moodPalette[i],borderRadius:BorderRadius.circular(3),border:dayKey(day)==dayKey(d)?Border.all(color:Theme.of(context).colorScheme.primary):null)))));
  }
  Widget counter(String label,String category,String unit,double step,double max){
    final entry=record(EntryKind.health,category,day);
    final v=entry?.value??0;
    return card([sub(t(label)),Row(children:[
      IconButton(tooltip:t('previous'),onPressed:()=>store(EntryKind.health,category,day,value:(v-step).clamp(0.0,max).toDouble(),unit:unit),icon:const Icon(Icons.remove_circle_outline)),
      Expanded(child:Text('${entry==null?'—':v.toStringAsFixed(step==0.5?1:0)} $unit',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),
      IconButton(tooltip:t('add'),onPressed:()=>store(EntryKind.health,category,day,value:(v+step).clamp(0.0,max).toDouble(),unit:unit),icon:const Icon(Icons.add_circle_outline)),
    ])]);
  }
  Widget health(){
    final quality=record(EntryKind.health,'quality',day)?.detail;
    final cycles=entries(EntryKind.health).where((e)=>e.category=='cycle'&&e.state=='done').map((e)=>e.day).toSet();
    final first=DateTime(day.year,day.month,1),count=DateTime(day.year,day.month+1,0).day;
    return pages([title(t('health')),dateBar('month'),dateBar('day'),counter('sleep','sleep','h',.5,24),
      card([sub(t('sleepQuality')),Wrap(spacing:6,children:['rough','okayMood','greatMood'].map((q)=>ChoiceChip(label:Text(t(q)),selected:quality==q,onSelected:(_)=>store(EntryKind.health,'quality',day,detail:q))).toList())]),
      counter('water','water','glasses',1,50),counter('activity','activity','min',5,1440),
      card([sub(t('sleepHistory')),Wrap(spacing:3,runSpacing:5,children:List.generate(count,(i){
        final d=DateTime(day.year,day.month,i+1),v=record(EntryKind.health,'sleep',d)?.value??0;
        return Tooltip(message:'${dateLabel(d)} · ${v.toStringAsFixed(1)} h',child:InkWell(onTap:()=>setState(()=>day=d),child:Column(mainAxisSize:MainAxisSize.min,children:[SizedBox(height:30,width:10,child:Align(alignment:Alignment.bottomCenter,child:Container(height:(v/24*30).clamp(2.0,30.0).toDouble(),width:8,color:Theme.of(context).colorScheme.primary))),Text('${i+1}',style:const TextStyle(fontSize:8))])));
      }))])],[title(t('cycleLog')),Text(t('cycleInfo')),dateBar('month'),
        GridView.count(crossAxisCount:7,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[
          ...List.generate(c.preferences.mondayFirst?first.weekday-1:first.weekday%7,(_)=>const SizedBox()),
          ...List.generate(count,(i){
            final d=DateTime(day.year,day.month,i+1),on=cycles.contains(dayKey(d));
            return Padding(padding:const EdgeInsets.all(2),child:Material(color:on?moodPalette[0]:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(8),child:InkWell(onTap:()=>store(EntryKind.health,'cycle',d,state:on?'active':'done'),child:Center(child:Text('${i+1}')))));
          }),
        ])]);
  }
  Widget meals(){
    final monday=offset(day,c.preferences.mondayFirst?1-day.weekday:-(day.weekday%7)),dates=List.generate(7,(i)=>offset(monday,i));
    Widget menu(DateTime d)=>card([sub(dateLabel(d)),for(final category in mealCategories)ListTile(dense:true,contentPadding:EdgeInsets.zero,
      title:Text(t(category)),subtitle:Text(record(EntryKind.meals,category,d)?.detail??t('add')),
      trailing:const Icon(Icons.edit_outlined,size:16),
      onTap:()=>editText(t(category),record(EntryKind.meals,category,d)?.detail??'',(v)=>store(EntryKind.meals,category,d,detail:v)))]);
    return pages([title(t('mealPlan')),dateBar('week'),...dates.take(4).map(menu)],
      [title(t('mealPlan')), ...dates.skip(4).map(menu),OutlinedButton.icon(onPressed:()=>widget.onNavigate?.call('grocery'),icon:const Icon(Icons.shopping_basket_outlined),label:Text(t('grocery')))]);
  }
  Future<void> addCollection(EntryKind kind,String category)async{
    var draft='';
    DateTime date=day;
    final result=await showDialog<PlannerEntry>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:Text(t(category)),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(onChanged:(value)=>draft=value,maxLength:160,decoration:InputDecoration(labelText:t('title'))),
        if(['birthday','anniversary'].contains(category))TextButton.icon(onPressed:()async{final d=await showDatePicker(context:ctx,initialDate:date,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));if(d!=null&&ctx.mounted)update(()=>date=d);},icon:const Icon(Icons.calendar_today),label:Text(dateLabel(date))),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('cancel'))),FilledButton(onPressed:(){
        final name=draft.trim();if(name.isEmpty)return;
        Navigator.pop(ctx,PlannerEntry(id:newId(),workspace:c.preferences.workspace,kind:kind,title:name,category:category,day:dayKey(date)));
      },child:Text(t('add')))])));
    if(result!=null&&mounted)await run(()=>c.saveEntry(result));
  }
  Future<void> remove(PlannerEntry e)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(t('deleteQuestion')),content:Text(e.title),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('delete')))]));
    if(ok==true&&mounted)await run(()=>c.removeEntry(e));
  }
  Widget collection(EntryKind kind,String category)=>card([
    Row(children:[Expanded(child:sub(t(category))),IconButton(tooltip:'${t('add')} ${t(category)}',onPressed:()=>addCollection(kind,category),icon:const Icon(Icons.add_circle_outline))]),
    for(final e in entries(kind).where((v)=>v.category==category))Row(children:[
      if(!['birthday','anniversary'].contains(category))Checkbox(value:e.state=='done',onChanged:(v)=>run(()=>c.saveEntry(e.copyWith(state:v==true?'done':'active')))),
      Expanded(child:InkWell(onTap:()=>editText(t('title'),e.title,(v)async{if(v.isNotEmpty)await run(()=>c.saveEntry(e.copyWith(title:v)));},limit:160,lines:1),child:Text(['birthday','anniversary'].contains(category)?'${e.title} · ${e.day.substring(5)}':e.title,style:TextStyle(decoration:e.state=='done'?TextDecoration.lineThrough:null)))),
      IconButton(tooltip:t('delete'),onPressed:()=>remove(e),icon:const Icon(Icons.close,size:18)),
    ]),
  ]);
  Widget grocery()=>pages([title(t('grocery')), ...groceryCategories.take(3).map((s)=>collection(EntryKind.grocery,s))],
    [title(t('shoppingNotes')),...groceryCategories.skip(3).map((s)=>collection(EntryKind.grocery,s)),
    TextButton(onPressed:()=>editText(t('shoppingNotes'),record(EntryKind.diary,'shoppingNotes',DateTime(2000))?.detail??'',(v)=>store(EntryKind.diary,'shoppingNotes',DateTime(2000),detail:v)),child:Text(t('shoppingNotes')))]);
  Widget lists()=>pages([title(t('lists')), ...listCategories.take(4).map((s)=>collection(EntryKind.lists,s))],
    [title(t('importantDates')), ...listCategories.skip(4).map((s)=>collection(EntryKind.lists,s))]);

  Widget notes()=>pages([title(t('notebook')),OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>NotebookEditor(controller:c))),icon:const Icon(Icons.draw_outlined),label:Text(t('newPage'))),
    for(final e in entries(EntryKind.notebook))card([ListTile(title:Text(e.title),subtitle:Text(e.day),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>NotebookEditor(controller:c,entry:e))),trailing:IconButton(tooltip:t('delete'),onPressed:()=>remove(e),icon:const Icon(Icons.delete_outline)))])],
    [title(t('notes')),OutlinedButton.icon(onPressed:()=>PlannerTools(controller:c,t:t).open(context,EntryKind.notes),icon:const Icon(Icons.notes),label:Text(t('notes'))),
    for(final e in entries(EntryKind.notes).take(12))card([Text(e.title,style:const TextStyle(fontWeight:FontWeight.bold)),Text(e.detail,maxLines:6,overflow:TextOverflow.ellipsis)])]);
  Widget checkIn(){
    final body=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      title(t('checkIn')),dateBar('day'),
      card([sub(t('dailyIntention')),TextButton(onPressed:()=>editText(t('dailyIntention'),record(EntryKind.diary,'dailyIntention',day)?.detail??'',(v)=>store(EntryKind.diary,'dailyIntention',day,detail:v)),child:Text(record(EntryKind.diary,'dailyIntention',day)?.detail??t('add')))]),
      card([sub(t('habits')),Wrap(spacing:4,runSpacing:4,children:entries(EntryKind.habits).map((e)=>FilterChip(label:Text(e.title),selected:e.logs.contains(dayKey(day)),onSelected:habitScheduled(e,day)?(_)=>run(()=>c.logHabit(e,day)):null)).toList()),TextButton(onPressed:()=>widget.onNavigate?.call('habits'),child:Text(t('habits')))]),
      card([sub(t('moodDiary')),moodButtons(day)]),
      counter('water','water','glasses',1,50),
      card([sub(t('gratitude')),TextButton(onPressed:()=>editText(t('gratitude'),record(EntryKind.diary,'gratitude',day)?.detail??'',(v)=>store(EntryKind.diary,'gratitude',day,detail:v)),child:Text(record(EntryKind.diary,'gratitude',day)?.detail??t('add')))]),
      card([sub(t('dailyNotes')),TextButton(onPressed:()=>editText(t('dailyNotes'),record(EntryKind.diary,'dailyNotes',day)?.detail??'',(v)=>store(EntryKind.diary,'dailyNotes',day,detail:v)),child:Text(record(EntryKind.diary,'dailyNotes',day)?.detail??t('add')))]),
      OutlinedButton.icon(onPressed:()=>widget.onNavigate?.call('memories'),icon:const Icon(Icons.photo_album_outlined),label:Text(t('memories'))),
      OutlinedButton.icon(onPressed:()=>widget.onNavigate?.call('notes'),icon:const Icon(Icons.draw_outlined),label:Text(t('notebook'))),
    ]);
    return widget.inline?body:SingleChildScrollView(padding:const EdgeInsets.all(15),child:body);
  }
}
class _Binding extends StatelessWidget {
  const _Binding();
  @override Widget build(BuildContext context)=>SizedBox(width:25,child:Column(children:List.generate(12,(_)=>Container(height:12,margin:const EdgeInsets.symmetric(vertical:23),decoration:BoxDecoration(color:Theme.of(context).colorScheme.outlineVariant,borderRadius:BorderRadius.circular(8),border:Border.all(color:Theme.of(context).colorScheme.outline))))));
}
