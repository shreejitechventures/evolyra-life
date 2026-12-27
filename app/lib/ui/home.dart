import 'dart:async';
import 'package:flutter/material.dart';
import '../core/reminders.dart';
import '../core/device_reminders.dart';
import '../core/controller.dart';
import '../core/models.dart';
import '../core/entry.dart';
import '../core/quick_capture.dart';
import 'strings.dart';
import 'sponsor_card.dart';
import 'offline_vault_panel.dart';
import '../core/account_vault.dart';
import 'calendar.dart';
import 'diary_pages.dart';
import '../core/diary.dart';
import 'planner_tools.dart';
import 'backup_panel.dart';
import 'cloud_connect.dart';
import 'cloud_panel.dart';
import '../core/sync_engine.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.controller, this.cloud, this.sync, this.onSwitchVault,this.onSwitchOffline,this.reminders});
  final PlannerController controller;
  final CloudConnection? cloud;
  final SyncSession? sync;
  final Future<void> Function(CloudConnection?)? onSwitchVault;
  final Future<void> Function(OfflineVault)? onSwitchOffline;
  final DeviceReminders? reminders;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int page = 0;
  DateTime? chosenDay;
  final tabScroll=ScrollController();
  static const railPages=[0,2,5,6,7,8,9,10,11,12,13,14,15,16,4];
  static const railNames=['today','week','month','year','habits','moodDiary','goals','finance','health','meals','grocery','lists','memories','notes','settings'];
  void go(String key){final i=railNames.indexOf(key);if(i>=0)setState(()=>page=railPages[i]);}
  Widget rail({required bool vertical}){
    final active=railPages.indexOf(page);
    final dark=Theme.of(context).brightness==Brightness.dark;
    return SingleChildScrollView(controller:tabScroll,scrollDirection:vertical?Axis.vertical:Axis.horizontal,
      child:Flex(direction:vertical?Axis.vertical:Axis.horizontal,children:List.generate(railPages.length,(i){
        final selected=active==i;
        return Padding(padding:vertical?const EdgeInsets.only(bottom:4):const EdgeInsets.only(right:4),
          child:Semantics(selected:selected,button:true,label:t(railNames[i]),child:Material(
            color:selected?const Color(0xff174337):dark?Theme.of(context).colorScheme.surfaceContainerHighest:diaryPalette[i],
            borderRadius:vertical?const BorderRadius.horizontal(right:Radius.circular(10)):const BorderRadius.vertical(top:Radius.circular(10)),
            child:InkWell(onTap:()=>setState(()=>page=railPages[i]),child:Container(
              height:vertical?49:42,width:vertical?64:null,padding:EdgeInsets.symmetric(horizontal:vertical?3:11),
              alignment:Alignment.center,child:Text(t(railNames[i]),textAlign:TextAlign.center,
                maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:vertical?10:13,fontWeight:FontWeight.w600,color:selected?Colors.white:dark?Theme.of(context).colorScheme.onSurface:const Color(0xff173a30))))),
          )));
      })));
  }
  Widget diary(String name)=>DiaryPage(key:ValueKey(name),controller:c,section:name,onNavigate:go,
    onDay:(date)=>setState((){chosenDay=date;page=5;}));
  Widget records(EntryKind kind)=>EntryScreen(key:ValueKey(kind),controller:c,kind:kind,embedded:true);
  Widget paperBook(Widget content){
    final scheme=Theme.of(context).colorScheme;
    return Container(clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:scheme.surface,borderRadius:BorderRadius.circular(18),
      border:Border.all(color:[const Color(0xff315e4a),const Color(0xffa97d2c),const Color(0xff283b62),const Color(0xff9e5366),const Color(0xff706392),const Color(0xff416c91),const Color(0xff5f743f),const Color(0xff555b63)][c.preferences.cover],width:3),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.10),blurRadius:10,offset:const Offset(0,5))]),child:Material(color:scheme.surface,child:content));
  }
  int filter = 0;
  String search = '';
  String projectFilter = '';
  Timer? reminderClock;
  @override void initState(){super.initState();reminderClock=Timer.periodic(const Duration(seconds:30),(_){if(mounted&&page==0)setState((){});});}
  @override void dispose(){reminderClock?.cancel();tabScroll.dispose();super.dispose();}
  PlannerController get c => widget.controller;
  Words get t => Words(c.preferences.language);

  Future<void> perform(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is StateError ? e.message.toString() : t('error'))));
    }
  }

  Future<void> edit([PlannerTask? task, DateTime? initialDate, int? minute]) async {
    final result = await showDialog<PlannerTask>(
      context: context,
      builder: (_) => TaskEditor(t: t, task: task, workspace: c.preferences.workspace, initialDate: initialDate, minute: minute, projects: c.entries(EntryKind.projects)),
    );
    if (result != null) await perform(() => c.saveTask(result));
  }

  Future<void> quickCapture() async {
    final workspace = c.preferences.workspace;
    final input = await showDialog<String>(context: context, builder: (_) => QuickCaptureDialog(t: t));
    if (input == null || !mounted) return;
    try {
      final draft = parseQuickCapture(input, DateTime.now(), workspace);
      final result = await showDialog<PlannerTask>(context: context, builder: (_) => TaskEditor(t: t, draft: draft, workspace: workspace, projects: c.entries(EntryKind.projects)));
      if (result != null) await perform(() => c.saveTask(result));
    } on FormatException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('quickInvalid'))));
    }
  }

  Future<void> askDelete(PlannerTask task) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(t('deleteQuestion')),
      content: Text(task.title),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('delete'))),
      ],
    ));
    if (ok == true) await perform(() => c.removeTask(task));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final wide = constraints.maxWidth >= 760;
    Widget calendarPage(String mode)=>PlannerCalendar(key:ValueKey(mode),initialMode:mode,initialDay:chosenDay,
      controller:c,t:t,cloud:widget.cloud,add:(date,minute)=>edit(null,date,minute),edit:(task)=>edit(task),move:(task,date,minute)=>perform(()=>c.saveTask(task.copyWith(day:dayKey(date),startMinutes:minute))));
    final content = switch(page){
      0 => wide?Row(children:[Expanded(child:today()),const VerticalDivider(width:1),Expanded(child:diary('checkIn'))]):today(),
      1 => allTasks(),2 => calendarPage('week'),3 => PlannerTools(controller:c,t:t),4 => settings(),
      5 => calendarPage('month'),6 => diary('year'),7 => diary('habits'),8 => diary('moodDiary'),
      9 => records(EntryKind.goals),10 => records(EntryKind.finance),11 => diary('health'),12 => diary('meals'),
      13 => diary('grocery'),14 => diary('lists'),15 => records(EntryKind.memories),16 => diary('notes'),
      _ => today(),
    };
    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/brand/app-icon.png', width: 34, height: 34)),
          const SizedBox(width: 10),
          const Flexible(child: Text('Evolyra Life', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700))),
        ]),
        actions: [
          IconButton(tooltip:t('tasks'),onPressed:()=>setState(()=>page=1),icon:const Icon(Icons.checklist_rounded)),
          IconButton(tooltip:t('tools'),onPressed:()=>setState(()=>page=3),icon:const Icon(Icons.grid_view_rounded)),
          if (constraints.maxWidth>=1000) Padding(padding: const EdgeInsets.all(12), child: Center(child: Text(c.store.accountKey == null ? t('localMode') : widget.cloud == null ? t('offlineAccount') : t('cloudAccount'), style: Theme.of(context).textTheme.labelMedium))),
          if (constraints.maxWidth < 520)
            PopupMenuButton<Workspace>(
              tooltip: '${t('workspace')}: ${t(c.preferences.workspace.name)}',
              initialValue: c.preferences.workspace,
              icon: const Icon(Icons.workspaces_outline),
              onSelected: (workspace) { setState(() => projectFilter = ''); perform(() => c.updatePreferences(c.preferences.copyWith(workspace: workspace))); },
              itemBuilder: (_) => Workspace.values.map((w) => PopupMenuItem(value: w, child: Text(t(w.name)))).toList(),
            )
          else Padding(padding: const EdgeInsets.only(right: 8), child: DropdownButtonHideUnderline(child: DropdownButton<Workspace>(
            value: c.preferences.workspace,
            onChanged: (workspace) {
              if (workspace != null) { setState(() => projectFilter = ''); perform(() => c.updatePreferences(c.preferences.copyWith(workspace: workspace))); }
            },
            items: Workspace.values.map((w) => DropdownMenuItem(value: w, child: Text(t(w.name)))).toList(),
          ))),
        ],
      ),
      body: SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(7,4,7,7),child:wide
        ?Column(children:[rail(vertical:false),Expanded(child:paperBook(content))])
        :Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:paperBook(content)),const SizedBox(width:4),rail(vertical:true)]))),
      floatingActionButtonLocation:wide?FloatingActionButtonLocation.endFloat:FloatingActionButtonLocation.startFloat,
      floatingActionButton: page >= 2 ? null : FloatingActionButton.extended(
        onPressed: () => edit(), icon: const Icon(Icons.add), label: Text(t('newTask')),
      ),
    );
  });

  Widget today() {
    final tasks = c.todayTasks;
    final done = tasks.where((task) => task.done).length;
    final top = tasks.where((task) => task.priority == Priority.top).toList();
    final rest = tasks.where((task) => task.priority != Priority.top).toList();
    final now = DateTime.now();
    final reminders = dueReminders(c.tasks,now);
    final dueEntries=[...c.entries(EntryKind.habits),...c.entries(EntryKind.countdowns)]
      .where((e)=>e.alertMinute>=0 && e.alertMinute<=now.hour*60+now.minute && entryReminderOn(e,now,e.logs.toSet())).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 110), children: [
      Text(MaterialLocalizations.of(context).formatFullDate(DateTime.now()), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      Text(t('welcome'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 20),
      Card(
        color: const Color(0xff123d32),
        child: Padding(padding: const EdgeInsets.all(22), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('todayPlan'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: metric(t('completed'), '$done/${tasks.length}')),
            const SizedBox(width: 12),
            Expanded(child: metric(t('remaining'), '${tasks.length - done}')),
          ]),
          const SizedBox(height: 18),
          LinearProgressIndicator(value: tasks.isEmpty ? 0 : done / tasks.length, color: const Color(0xff81d5ae), backgroundColor: Colors.white24, borderRadius: BorderRadius.circular(8)),
        ])),
      ),
      const SizedBox(height: 12),
      FilledButton.tonalIcon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:Text(t('newTask'))),
      OutlinedButton.icon(onPressed: quickCapture, icon: const Icon(Icons.bolt_outlined), label: Text(t('quickCapture'))),
      const SizedBox(height: 20),
      if (reminders.isNotEmpty||dueEntries.isNotEmpty) ...[
        section(t('reminders')),
        ...dueEntries.map((entry)=>Card(child:ListTile(
          leading:Icon(entryIcon(entry.kind)),title:Text(entry.title),subtitle:Text(t(entry.kind.name)),
          onTap:()=>PlannerTools(controller:c,t:t).open(context,entry.kind)))),

        ...reminders.map((reminder) => Card(child: ListTile(leading: const Icon(Icons.notifications_active_outlined), title: Text(reminder.task.title), subtitle: Text('${reminder.task.day} · ${t('reminderDue')} ${reminder.count}/${reminder.total}'), onTap: () => edit(reminder.task)))),
        const SizedBox(height: 16),
      ],
      if (top.isNotEmpty)...[
        section(t('topPriorities')),
        ...top.map(taskTile),
        const SizedBox(height:20),
      ],
      if(rest.isNotEmpty)section(t('tasks')),
      if (tasks.isEmpty) emptyState(),
      ...rest.map(taskTile),
      for(final e in c.entries(EntryKind.lists).where((e)=>annualDate(e,now)))ListTile(leading:const Icon(Icons.cake_outlined),title:Text(e.title),subtitle:Text(t(e.category))),
      if(MediaQuery.sizeOf(context).width<760) DiaryPage(controller:c,section:'checkIn',inline:true,onNavigate:go),
      SponsorCard(t:t,enabled:c.preferences.sponsorsEnabled,dismiss:()=>perform(()=>c.updatePreferences(c.preferences.copyWith(sponsorsEnabled:false)))),
    ]);
  }

  Widget metric(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(value, style: const TextStyle(color: Color(0xffb9ecd0), fontSize: 30, fontWeight: FontWeight.w700)),
    Text(label, style: const TextStyle(color: Colors.white70)),
  ]);

  Widget section(String label) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(label, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)));

  Widget emptyState() => Card(child: Padding(padding: const EdgeInsets.all(28), child: Column(children: [
    const Icon(Icons.check_circle_outline, size: 36),
    const SizedBox(height: 10),
    Text(t('noTasks'), style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 6),
    Text(t('addFirst')),
  ])));

  Widget allTasks() {
    final now = DateTime.now();
    final today = dayKey(now);
    final seven = dayKey(DateTime(now.year, now.month, now.day + 6));
    final projects = c.entries(EntryKind.projects);
    final selectedProject = projects.any((p) => p.id == projectFilter) ? projectFilter : '';
    final tasks = c.tasks.where((task) {
      final matches = switch (filter) {
        1 => !task.done, 2 => task.done,
        3 => !task.done && task.day.compareTo(today) >= 0 && task.day.compareTo(seven) <= 0,
        4 => !task.done && task.day.compareTo(today) < 0,
        5 => !task.done && task.priority != Priority.normal,
        6 => !task.done && task.urgent && task.important,
        _ => true,
      };
      return matches && (selectedProject.isEmpty || task.projectId == selectedProject) &&
        ('${task.title} ${task.notes}').toLowerCase().contains(search.toLowerCase());
    }).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 110), children: [
      section(t('upcoming')),
      TextField(decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t('search')), onChanged: (value) => setState(() => search = value)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 5, children: List.generate(7, (i) => ChoiceChip(
        label: Text([t('filterAll'), t('filterOpen'), t('filterDone'), t('nextSeven'), t('overdue'), t('high'), t('doNow')][i]),
        selected: filter == i,
        onSelected: (_) => setState(() => filter = i),
      ))),
      if (projects.isNotEmpty) DropdownButtonFormField<String>(initialValue: selectedProject, isExpanded: true, decoration: InputDecoration(labelText: t('projects')), items: [DropdownMenuItem(value: '', child: Text(t('filterAll'))), ...projects.map((p) => DropdownMenuItem(value: p.id, child: Text(p.title, overflow: TextOverflow.ellipsis)))], onChanged: (v) => setState(() => projectFilter = v ?? '')),
      const SizedBox(height: 12),
      if (tasks.isEmpty) emptyState(),
      ...tasks.map(taskTile),
    ]);
  }

  Widget taskTile(PlannerTask task) => Card(child: ListTile(
    leading: Checkbox(value: task.done, onChanged: (value) => perform(() => c.toggleTask(task, value ?? false))),
    title: Text(task.title, style: TextStyle(decoration: task.done ? TextDecoration.lineThrough : null)),
    subtitle: Text('${task.day} · ${t(task.priority.name)}${task.recurrence == Recurrence.none ? '' : ' · ${t(task.recurrence.name)}'}${task.subtasks.isEmpty ? '' : ' · ${task.subtasks.where((s) => s.done).length}/${task.subtasks.length}'}', maxLines: 2, overflow: TextOverflow.ellipsis),
    onTap: () => edit(task),
    trailing: IconButton(tooltip: t('delete'), icon: const Icon(Icons.delete_outline), onPressed: () => askDelete(task)),
  ));

  Future<void> eraseLocal() => perform(()async{
    if(widget.sync?.busy==true||widget.sync?.automatic==true){
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('pauseSyncFirst'))));
      return;
    }
    final owner=c;
    final expected=await owner.store.readSnapshot();
    if(!mounted)return;
    var typed='';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
      title:Text(t('eraseLocal')),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.cloud?.identity.email??(owner.store.accountKey==null?t('localMode'):t('offlineAccount'))),
        Text('${t('backupCount')}: ${expected.tasks.length+expected.entries.length}'),
        const SizedBox(height:12),Text(t('eraseInfo')),
        TextField(autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'DELETE'),
          onChanged:(value)=>update(()=>typed=value)),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
        FilledButton(onPressed:typed=='DELETE'?()=>Navigator.pop(ctx,true):null,child:Text(t('eraseLocal')))],
    )));
    if(ok!=true||!mounted||!identical(c,owner)||widget.sync?.busy==true||widget.sync?.automatic==true)return;
    await owner.eraseLocalRecords(expected);
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('erased'))));
  });

  Widget settings() => ListView(padding: const EdgeInsets.all(20), children: [
    section(t('settings')),
    Card(child: Column(children: [
      ListTile(
        leading: const Icon(Icons.translate),
        title: Text(t('language')),
        trailing: DropdownButton<String>(
          value: c.preferences.language,
          items: const [
            DropdownMenuItem(value: 'en', child: Text('English')),
            DropdownMenuItem(value: 'gu', child: Text('ગુજરાતી')),
            DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
          ],
          onChanged: (value) { if (value != null) perform(() => c.updatePreferences(c.preferences.copyWith(language: value))); },
        ),
      ),
      const Divider(height: 1),
      ListTile(
        leading: const Icon(Icons.brightness_6_outlined),
        title: Text(t('theme')),
        trailing: DropdownButton<String>(
          value: c.preferences.theme,
          items: ['system', 'light', 'dark', 'paper', 'sage', 'rose', 'lavender', 'linen', 'night'].map((mode) => DropdownMenuItem(value: mode, child: Text(t(mode)))).toList(),
          onChanged: (value) { if (value != null) perform(() => c.updatePreferences(c.preferences.copyWith(theme: value))); },
        ),
      ),
    ])),
    const SizedBox(height:12),
    SwitchListTile(title:Text(t('mondayFirst')),value:c.preferences.mondayFirst,onChanged:(v)=>perform(()=>c.updatePreferences(c.preferences.copyWith(mondayFirst:v)))),
    section(t('diaryCover')),
    LayoutBuilder(builder:(context,box)=>Wrap(spacing:9,runSpacing:9,children:List.generate(8,(i)=>SizedBox(width:box.maxWidth>=640?(box.maxWidth-27)/4:(box.maxWidth-9)/2,
      child:Semantics(selected:c.preferences.cover==i,button:true,label:'${t('diaryCover')} ${i+1}',child:InkWell(onTap:()=>perform(()=>c.updatePreferences(c.preferences.copyWith(cover:i))),
        child:Container(height:115,decoration:BoxDecoration(color:diaryPalette[(i*2)%diaryPalette.length],borderRadius:BorderRadius.circular(12),border:Border.all(width:c.preferences.cover==i?4:1,color:const Color(0xff315e4a))),
          child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('EVOLYRA LIFE',style:TextStyle(color:Color(0xff173a30),fontWeight:FontWeight.w600,fontSize:11)),Text('${DateTime.now().year}',style:const TextStyle(color:Color(0xff173a30),fontSize:24,fontWeight:FontWeight.bold)),if(c.preferences.cover==i)const Icon(Icons.check_circle,color:Color(0xff173a30),size:18)]))))))))),
    const SizedBox(height: 20),
    if(widget.reminders!=null&&DeviceReminders.supported)Card(child:ListenableBuilder(listenable:widget.reminders!,builder:(context,_){
      final service=widget.reminders!;
      return SwitchListTile(title:Text(t('deviceReminders')),subtitle:Text('${t('deviceReminderInfo')}\n${service.failed?t('deviceReminderFailed'):'${t('deviceReminderScheduled')}: ${service.scheduled}'}'),
        value:c.preferences.deviceReminders,onChanged:(enabled)async{
          if(enabled&&!await service.requestPermission()){
            if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('deviceReminderDenied'))));
            return;
          }
          if(mounted)await perform(()=>c.updatePreferences(c.preferences.copyWith(deviceReminders:enabled)));
        });
    })),
    section(t('privacy')),
    Card(child:SwitchListTile(title:Text(t('sponsorSetting')),subtitle:Text(t('sponsorSettingInfo')),value:c.preferences.sponsorsEnabled,onChanged:(value)=>perform(()=>c.updatePreferences(c.preferences.copyWith(sponsorsEnabled:value))))),
    Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.lock_outline), const SizedBox(width: 10), Expanded(child: Text(c.store.accountKey == null ? t('localMode') : widget.cloud == null ? t('offlineAccount') : t('cloudAccount'), style: Theme.of(context).textTheme.titleMedium))]),
      const SizedBox(height: 12),
      Text(t('privacyInfo')),
      const SizedBox(height: 8),
      Text(t('syncInfo')),
    ]))),
    const SizedBox(height: 12),
    BackupPanel(controller: c, t: t),
    const SizedBox(height: 12),
    PersonalCloudPanel(controller: c, t: t, connection: widget.cloud, sync: widget.sync, onSwitch: widget.onSwitchVault),
    const SizedBox(height:12),
    OfflineVaultPanel(controller:c,t:t,connection:widget.cloud,onSwitchOffline:widget.onSwitchOffline,onLocal:widget.onSwitchVault==null?null:()=>widget.onSwitchVault!(null)),
    const SizedBox(height:20),
    OutlinedButton.icon(onPressed:eraseLocal,icon:const Icon(Icons.delete_outline),label:Text(t('eraseLocal'))),
  ]);
}

class TaskEditor extends StatefulWidget {
  const TaskEditor({super.key, required this.t, required this.workspace, this.task, this.draft, this.initialDate, this.minute, this.projects = const []});
  final Words t;
  final Workspace workspace;
  final PlannerTask? task, draft;
  final DateTime? initialDate;
  final int? minute;
  final List<PlannerEntry> projects;
  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  final keyForm = GlobalKey<FormState>();
  PlannerTask? get seed => widget.task ?? widget.draft;
  late final title = TextEditingController(text: seed?.title ?? '');
  late final notes = TextEditingController(text: seed?.notes ?? '');
  late DateTime date = DateTime.tryParse(seed?.day ?? '') ?? widget.initialDate ?? DateTime.now();
  late Priority priority = seed?.priority ?? Priority.normal;
  late int startMinutes = seed?.startMinutes ?? widget.minute ?? -1;
  late int durationMinutes = seed?.durationMinutes ?? 30;
  late Set<int> reminderOffsets = {...?seed?.reminderOffsets};
  late Recurrence recurrence = seed?.recurrence ?? Recurrence.none;
  late int monthlyDay = seed?.monthlyDay ?? 0;
  late List<ChecklistItem> subtasks = [...?seed?.subtasks];
  final checklistInput = TextEditingController();
  late bool urgent = seed?.urgent ?? false;
  late bool important = seed?.important ?? false;
  late String projectId = seed?.projectId ?? '';
  void addSubtask() {
    final value = checklistInput.text.trim();
    if (value.isEmpty) return;
    setState(() { subtasks.add(ChecklistItem(newId(), value, false)); checklistInput.clear(); });
  }
  Words get t => widget.t;

  @override
  void dispose() {
    title.dispose();
    notes.dispose();
    checklistInput.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t(widget.task == null ? 'newTask' : 'editTask')),
    content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(key: keyForm, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: title, autofocus: true, maxLength: 160, decoration: InputDecoration(labelText: t('title')), validator: (v) => (v?.trim().isEmpty ?? true) ? t('title') : null),
      TextFormField(controller: notes, maxLines: 3, maxLength: 2000, decoration: InputDecoration(labelText: t('notes'))),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text(MaterialLocalizations.of(context).formatMediumDate(date)),
        onPressed: () async {
          final chosen = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100));
          if (chosen != null && mounted) setState(() { date = chosen; monthlyDay = chosen.day; });
        },
      ),
      Row(children: [
        Expanded(child: OutlinedButton.icon(
          icon: const Icon(Icons.schedule),
          label: Text(startMinutes < 0 ? t('anytime') : MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: startMinutes ~/ 60, minute: startMinutes % 60))),
          onPressed: () async {
            final selected = await showTimePicker(context: context, initialTime: startMinutes < 0 ? TimeOfDay.now() : TimeOfDay(hour: startMinutes ~/ 60, minute: startMinutes % 60));
            if (selected != null && mounted) setState(() => startMinutes = selected.hour * 60 + selected.minute);
          },
        )),
        if (startMinutes >= 0) IconButton(onPressed: () => setState(() => startMinutes = -1), icon: const Icon(Icons.clear), tooltip: t('anytime')),
      ]),
      DropdownButtonFormField<int>(
        initialValue: durationMinutes, decoration: InputDecoration(labelText: t('duration')),
        items: ({5,10,15,20,30,45,60,90,120,180,durationMinutes}.toList()..sort()).map((v) => DropdownMenuItem(value: v, child: Text('$v ${t('minutes')}'))).toList(),
        onChanged: (v) { if (v != null) setState(() => durationMinutes = v); },
      ),
      if(startMinutes>=0)...[
        const SizedBox(height:12),
        Align(alignment:Alignment.centerLeft,child:Text(t('reminderSelect'))),
        Wrap(spacing:6,runSpacing:4,children:({0,5,10,15,30,60,120,1440,10080,...reminderOffsets}.toList()..sort()).map((v)=>FilterChip(
          label:Text(v==0?t('atStart'):'$v ${t('minutes')}'),selected:reminderOffsets.contains(v),
          onSelected:reminderOffsets.contains(v)||reminderOffsets.length<5?(selected)=>setState((){if(selected){reminderOffsets.add(v);}else{reminderOffsets.remove(v);}}):null,
        )).toList()),
        Align(alignment:Alignment.centerLeft,child:Text(t('foregroundReminderInfo'),style:Theme.of(context).textTheme.bodySmall)),
      ],
      DropdownButtonFormField<Recurrence>(
        initialValue: recurrence, decoration: InputDecoration(labelText: t('recurrence')),
        items: Recurrence.values.map((v) => DropdownMenuItem(value: v, child: Text(t(v.name)))).toList(),
        onChanged: (v) { if (v != null) setState(() { recurrence = v; if (v == Recurrence.monthly && monthlyDay == 0) monthlyDay = date.day; }); },
      ),
      DropdownButtonFormField<Priority>(
        initialValue: priority,
        decoration: InputDecoration(labelText: t('priority')),
        items: Priority.values.map((p) => DropdownMenuItem(value: p, child: Text(t(p.name)))).toList(),
        onChanged: (p) { if (p != null) setState(() => priority = p); },
      ),
      if (widget.projects.isNotEmpty) DropdownButtonFormField<String>(
        initialValue: widget.projects.any((project) => project.id == projectId) ? projectId : '',
        decoration: InputDecoration(labelText: t('projects')),
        items: [DropdownMenuItem(value: '', child: Text(t('none'))), ...widget.projects.map((project) => DropdownMenuItem(value: project.id, child: Text(project.title)))],
        onChanged: (v) => setState(() => projectId = v ?? ''),
      ),
      SwitchListTile(title: Text(t('urgent')), value: urgent, onChanged: (value) => setState(() => urgent = value)),
      SwitchListTile(title: Text(t('important')), value: important, onChanged: (value) => setState(() => important = value)),
      Row(children: [
        Expanded(child: TextField(controller: checklistInput, decoration: InputDecoration(labelText: t('subtasks')), onSubmitted: (_) => addSubtask())),
        IconButton(tooltip: t('add'), icon: const Icon(Icons.add), onPressed: addSubtask),
      ]),
      ...subtasks.asMap().entries.map((e) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Checkbox(value: e.value.done, onChanged: (v) => setState(() => subtasks[e.key] = e.value.copyWith(done: v ?? false))),
        title: Text(e.value.text),
        trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => subtasks.removeAt(e.key))),
      )),
    ])))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
      FilledButton(onPressed: () {
        if (!keyForm.currentState!.validate()) return;
        final task = seed ?? PlannerTask(id: newId(), workspace: widget.workspace, title: '', day: dayKey(date));
        final offsets=startMinutes<0?<int>[]:(reminderOffsets.toList()..sort());
        Navigator.pop(context, task.copyWith(title: title.text.trim(), notes: notes.text.trim(), day: dayKey(date), priority: priority, startMinutes: startMinutes, durationMinutes: durationMinutes, reminderMinutes: offsets.isEmpty?-1:offsets.first, additionalReminders: offsets.skip(1).toList(), recurrence: recurrence, monthlyDay: recurrence == Recurrence.monthly ? (monthlyDay == 0 ? date.day : monthlyDay) : 0, subtasks: subtasks, urgent: urgent, important: important, projectId: projectId));
      }, child: Text(t('save'))),
    ],
  );
}

class QuickCaptureDialog extends StatefulWidget {
  const QuickCaptureDialog({super.key,required this.t});
  final Words t;
  @override
  State<QuickCaptureDialog> createState()=>_QuickCaptureDialogState();
}
class _QuickCaptureDialogState extends State<QuickCaptureDialog> {
  final input=TextEditingController();
  @override
  void dispose(){input.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>AlertDialog(
    title:Text(widget.t('quickCapture')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(widget.t('quickInfo')),const SizedBox(height:10),
      TextField(controller:input,autofocus:true,maxLength:300,maxLines:2,decoration:const InputDecoration(hintText:'Pay bill every 5th at 10am'),onChanged:(_)=>setState((){})),
    ])),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(widget.t('cancel'))),
      FilledButton(onPressed:input.text.trim().isEmpty?null:()=>Navigator.pop(context,input.text),child:Text(widget.t('review')))],
  );
}
