import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/diary.dart';
import '../core/entry.dart';
import '../core/models.dart';
import 'strings.dart';
import 'calendar_exchange_screen.dart';
import 'cloud_connect.dart';
import 'google_calendar_screen.dart';

typedef AddScheduled = Future<void> Function(DateTime day, int minute);

class PlannerCalendar extends StatefulWidget {
  const PlannerCalendar({super.key, required this.controller, required this.t, required this.add, required this.edit, required this.move,this.cloud,this.initialMode='week',this.initialDay});
  final PlannerController controller;
  final Words t;
  final AddScheduled add;
  final CloudConnection? cloud;
  final String initialMode;
  final DateTime? initialDay;
  final Future<void> Function(PlannerTask task) edit;
  final Future<void> Function(PlannerTask task, DateTime day, int minute) move;

  @override
  State<PlannerCalendar> createState() => _PlannerCalendarState();
}

class _PlannerCalendarState extends State<PlannerCalendar> {
  late DateTime day = widget.initialDay??DateTime.now();
  late String mode = widget.initialMode;
  Words get t => widget.t;
  DateTime offset(DateTime d, int delta) => DateTime(d.year, d.month, d.day + delta);
  List<PlannerTask> tasks(DateTime d) => widget.controller.tasks.where((task) => task.day == dayKey(d)).toList();
  List<PlannerEntry> anniversaries(DateTime d)=>widget.controller.entries(EntryKind.lists).where((e)=>annualDate(e,d)).toList();
  void shift(int direction) => setState(() {
    day = switch (mode) {
      'year' => DateTime(day.year + direction, day.month, 1),
      'month' => DateTime(day.year, day.month + direction, 1),
      'week' => offset(day, 7 * direction),
      'threeDays' => offset(day, 3 * direction),
      _ => offset(day, direction),
    };
  });
  String time(PlannerTask task) => task.startMinutes < 0 ? t('anytime') :
      MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: task.startMinutes ~/ 60, minute: task.startMinutes % 60));
  Widget taskCard(PlannerTask task) => LongPressDraggable<PlannerTask>(
    data: task,
    feedback: Material(elevation: 4, borderRadius: BorderRadius.circular(12), child: Padding(padding: const EdgeInsets.all(12), child: ConstrainedBox(constraints:const BoxConstraints(maxWidth:220),child:Text(task.title,maxLines:2,overflow:TextOverflow.ellipsis)))),
    child: Card(child:InkWell(
      onTap:()=>widget.edit(task),
      borderRadius:BorderRadius.circular(12),
      child:Padding(padding:const EdgeInsets.all(8),child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(task.title,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(decoration:task.done?TextDecoration.lineThrough:null)),
          const SizedBox(height:4),
          Text(time(task),style:Theme.of(context).textTheme.labelSmall),
        ])),
    )),
  );

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), children: [
      Row(children: [Expanded(child: Text(t('calendar'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold))), FilledButton.tonalIcon(onPressed: () => setState(() => day = DateTime.now()), icon: const Icon(Icons.today), label: Text(t('today')))]),
      if(widget.cloud?.authorizeCalendar!=null)Align(alignment:Alignment.centerLeft,child:TextButton.icon(
        onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>GoogleCalendarScreen(controller:widget.controller,connection:widget.cloud!))),
        icon:const Icon(Icons.cloud_sync_outlined),label:Text(t('gcalTitle')))),
      Align(alignment:Alignment.centerLeft,child:TextButton.icon(
        onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CalendarExchangeScreen(controller:widget.controller,day:day))),
        icon:const Icon(Icons.swap_horiz),label:Text(t('icsExchange')))),
      const SizedBox(height: 12),
      Wrap(spacing: 6, children: ['day','threeDays','week','month','year','timeline'].map((v) => ChoiceChip(label: Text(t(v)), selected: mode == v, onSelected: (_) => setState(() => mode = v))).toList()),
      const SizedBox(height: 10),
      Row(children: [
        IconButton(onPressed: () => shift(-1), icon: const Icon(Icons.chevron_left), tooltip: t('previous')),
        Expanded(child: Text(mode == 'year' ? '${day.year}' : mode == 'month' ? local.formatMonthYear(day) : local.formatFullDate(day), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
        IconButton(onPressed: () => shift(1), icon: const Icon(Icons.chevron_right), tooltip: t('next')),
      ]),
      const SizedBox(height: 12),
      if (mode == 'week') week(),
      if (mode == 'threeDays') week(count: 3),
      if (mode == 'month') month(),
      if (mode == 'year') year(),
      if (mode == 'day') daily(),
      if (mode == 'timeline') ...widget.controller.tasks.where((x) => x.day.compareTo(dayKey(day)) >= 0).take(100).map((task) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(task.day), taskCard(task)])),
      if (mode == 'month' || mode == 'week' || mode == 'threeDays') ...[
        const SizedBox(height: 20),
        Text(local.formatFullDate(day), style: Theme.of(context).textTheme.titleLarge),
        ...anniversaries(day).map((e)=>ListTile(leading:const Icon(Icons.cake_outlined),title:Text(e.title),subtitle:Text(t(e.category)))),
        ...tasks(day).map(taskCard),
        if (tasks(day).isEmpty) Text(t('noTasks')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () => widget.add(day, -1), icon: const Icon(Icons.add), label: Text(t('newTask'))),
      ],
    ]);
  }

  Widget week({int count = 7}) {
    final monday = count == 7 ? offset(day, widget.controller.preferences.mondayFirst?1-day.weekday:-(day.weekday%7)) : day;
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 760 ? count : 2;
      final width = (box.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(spacing: 8, runSpacing: 8, children: List.generate(count, (index) {
        final date = offset(monday, index);
        final selected = dayKey(date) == dayKey(day);
        return SizedBox(width: width, child: DragTarget<PlannerTask>(
          onAcceptWithDetails: (details) => widget.move(details.data, date, details.data.startMinutes),
          builder: (context, candidates, _) => Card(
            color: selected || candidates.isNotEmpty ? Theme.of(context).colorScheme.secondaryContainer : null,
            child: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextButton(onPressed: () => setState(() => day = date), child: Column(children: [Text(MaterialLocalizations.of(context).formatShortDate(date)), Text('${tasks(date).length}')])),
              ...tasks(date).take(4).map(taskCard),
              if (tasks(date).length > 4) Text('+${tasks(date).length - 4}'),
              IconButton(onPressed: () => widget.add(date, -1), icon: const Icon(Icons.add), tooltip: t('newTask')),
            ])),
          ),
        ));
      }));
    });
  }

  Widget month() {
    final first = DateTime(day.year, day.month, 1);
    final start = offset(first, widget.controller.preferences.mondayFirst?1-first.weekday:-(first.weekday%7));
    return GridView.count(
      crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4, crossAxisSpacing: 4, mainAxisExtent: 60,
      children: List.generate(42, (index) {
        final date = offset(start, index);
        final selected = dayKey(date) == dayKey(day);
        return DragTarget<PlannerTask>(
          onAcceptWithDetails: (details) => widget.move(details.data, date, details.data.startMinutes),
          builder: (context, candidates, _) => Material(
            color: selected || candidates.isNotEmpty ? Theme.of(context).colorScheme.secondaryContainer : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(onTap: () => setState(() => day = date), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${date.day}', style: TextStyle(fontWeight: selected ? FontWeight.bold : FontWeight.normal, color: date.month == day.month ? null : Theme.of(context).colorScheme.outline)),
              if (tasks(date).isNotEmpty||anniversaries(date).isNotEmpty) Text('${tasks(date).length+anniversaries(date).length}', style: const TextStyle(fontSize: 11)),
            ])),
          ),
        );
      }),
    );
  }

  Widget year() => GridView.count(
    crossAxisCount: MediaQuery.sizeOf(context).width<480?2:3, mainAxisExtent:110, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
    children: List.generate(12, (index) {
      final month = DateTime(day.year, index + 1, 1);
      final prefix = dayKey(month).substring(0, 7);
      final count = widget.controller.tasks.where((t) => t.day.startsWith(prefix)).length;
      return Card(child: InkWell(onTap: () => setState(() { day = month; mode = 'month'; }), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(MaterialLocalizations.of(context).formatMonthYear(month), maxLines:2, overflow:TextOverflow.ellipsis,textAlign: TextAlign.center), Text('$count')]))));
    }),
  );

  Widget daily() {
    final all = tasks(day);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ...all.where((task) => task.startMinutes < 0).map(taskCard),
      ...List.generate(24, (hour) => DragTarget<PlannerTask>(
        onAcceptWithDetails: (d) => widget.move(d.data, day, hour * 60),
        builder: (context, candidates, _) => Card(
          color: candidates.isNotEmpty ? Theme.of(context).colorScheme.secondaryContainer : null,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.all(12), child: Text(MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: hour, minute: 0)))),
            Expanded(child: Column(children: all.where((task) => task.startMinutes >= 0 && task.startMinutes ~/ 60 == hour).map(taskCard).toList())),
            IconButton(onPressed: () => widget.add(day, hour * 60), icon: const Icon(Icons.add), tooltip: t('newTask')),
          ]),
        ),
      )),
    ]);
  }
}
