import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/controller.dart';
import '../core/entry.dart';
import '../core/models.dart';
import 'strings.dart';

String durationText(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final minutes = safe ~/ 60;
  return '${minutes.toString().padLeft(2,'0')}:${(safe%60).toString().padLeft(2,'0')}';
}

int remainingFocus(PlannerEntry entry, DateTime now) {
  if (entry.state == 'paused') return entry.target.round();
  final end = DateTime.tryParse(entry.detail);
  if (end == null) return 0;
  return (end.difference(now).inMilliseconds / 1000).ceil().clamp(0, entry.value.round()).toInt();
}

class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key, required this.controller});
  final PlannerController controller;
  @override
  State<FocusScreen> createState() => _FocusScreenState();
}
class _FocusScreenState extends State<FocusScreen> {
  PlannerController get c => widget.controller;
  Words get t => Words(c.preferences.language);
  final customMinutes = TextEditingController(text: '25');
  String linkedTask = '';
  String mode = 'focus';
  late final Timer ticker;
  bool busy = false;
  PlannerEntry? get active {
    final matching = c.entries(EntryKind.focusHistory).where((e) => e.state == 'running' || e.state == 'paused').toList();
    return matching.isEmpty ? null : matching.first;
  }

  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final running = active;
      if (running != null && running.state == 'running' && remainingFocus(running, DateTime.now()) == 0 && !busy) {
        change(() => c.saveEntry(running.copyWith(state: 'done', target: 0, detail: '')));
      }
      setState(() {});
    });
  }
  @override
  void dispose() { ticker.cancel(); customMinutes.dispose(); super.dispose(); }

  Future<void> change(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try { await action(); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('error')))); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> start() async {
    final minutes = int.tryParse(customMinutes.text);
    if (minutes == null || minutes < 1 || minutes > 180) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('invalidNumber')))); return;
    }
    final selected = c.tasks.where((task) => task.id == linkedTask).toList();
    final title = mode == 'focus' && selected.isNotEmpty ? selected.first.title : t(mode);
    final seconds = minutes * 60;
    await change(() => c.saveEntry(PlannerEntry(id: newId(), workspace: c.preferences.workspace, kind: EntryKind.focusHistory, title: title, day: dayKey(DateTime.now()), category: mode, state: 'running', value: seconds.toDouble(), target: seconds.toDouble(), detail: DateTime.now().add(Duration(seconds: seconds)).toUtc().toIso8601String(), relatedId: linkedTask)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: c, builder: (context, _) {
    final current = active;
    final remaining = current == null ? (int.tryParse(customMinutes.text) ?? 25)*60 : remainingFocus(current, DateTime.now());
    final total = current?.value ?? remaining.toDouble();
    final history = c.entries(EntryKind.focusHistory).where((entry) => entry.state == 'done').toList();
    return Scaffold(appBar: AppBar(title: Text(t('focus'))), body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: ListView(padding: const EdgeInsets.all(20), children: [
      Card(color: Theme.of(context).colorScheme.secondaryContainer, child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
        Text(current?.title ?? t(mode), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        SizedBox(width: 172, height: 172, child: Stack(alignment: Alignment.center, children: [
          SizedBox.expand(child: CircularProgressIndicator(value: total <= 0 ? 0 : (remaining/total).clamp(0.0,1.0).toDouble(), strokeWidth: 10, backgroundColor: Theme.of(context).colorScheme.surface)),
          Text(durationText(remaining), style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w700)),
        ])),
        const SizedBox(height: 20),
        if (current == null) ...[
          Wrap(spacing: 8, children: ['focus','shortBreak','longBreak'].map((type) => ChoiceChip(label: Text(t(type)), selected: mode == type, onSelected: (_) => setState(() { mode = type; customMinutes.text = type == 'focus' ? '25' : type == 'shortBreak' ? '5' : '15'; }))).toList()),
          SizedBox(width: 160, child: TextField(controller: customMinutes, keyboardType: TextInputType.number, inputFormatters: [FilteringDigitsFormatter()], onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: t('minutes')))),
          if (mode == 'focus') DropdownButton<String>(
            value: c.tasks.any((task) => task.id == linkedTask && !task.done) ? linkedTask : '',
            items: [DropdownMenuItem(value: '', child: Text(t('none'))), ...c.tasks.where((task) => !task.done).map((task) => DropdownMenuItem(value: task.id, child: Text(task.title, overflow: TextOverflow.ellipsis)))],
            onChanged: (value) => setState(() => linkedTask = value ?? ''),
            isExpanded: true,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: busy ? null : start, icon: const Icon(Icons.play_arrow), label: Text(t('start'))),
        ] else ...[
          FilledButton.icon(onPressed: busy ? null : () => change(() => c.saveEntry(current.state == 'paused'
            ? current.copyWith(state: 'running', detail: DateTime.now().add(Duration(seconds: remaining)).toUtc().toIso8601String())
            : current.copyWith(state: 'paused', target: remaining.toDouble(), detail: ''))),
            icon: Icon(current.state == 'paused' ? Icons.play_arrow : Icons.pause), label: Text(t(current.state == 'paused' ? 'resume' : 'pause'))),
          TextButton(onPressed: busy ? null : () async {
            final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: Text(t('cancel')), content: Text(current.title), actions: [
              TextButton(onPressed: () => Navigator.pop(context,false), child: Text(t('resume'))),
              FilledButton(onPressed: () => Navigator.pop(context,true), child: Text(t('cancel'))),
            ]));
            if (ok == true) await change(() => c.saveEntry(current.copyWith(state: 'cancelled', target: remaining.toDouble(), detail: '')));
          }, child: Text(t('cancel'))),
        ],
      ]))),
      const SizedBox(height: 18), Text(t('focusHistory'), style: Theme.of(context).textTheme.titleLarge),
      ...history.map((entry) => Card(child: ListTile(leading: const Icon(Icons.check_circle_outline), title: Text(entry.title), subtitle: Text('${entry.day} · ${t(entry.category)}'), trailing: Text('${(entry.value/60).round()} ${t('minutes')}')))),
    ]))));
  });
}

class FilteringDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      RegExp(r'^\d{0,3}$').hasMatch(newValue.text) ? newValue : oldValue;
}

class MatrixScreen extends StatelessWidget {
  const MatrixScreen({super.key, required this.controller});
  final PlannerController controller;
  int quadrant(PlannerTask task) => task.important ? (task.urgent ? 0 : 1) : (task.urgent ? 2 : 3);
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: controller, builder: (context, _) {
    final t = Words(controller.preferences.language);
    final labels = ['doNow','schedule','delegate','drop'];
    Future<void> move(PlannerTask task, int q) async {
      try { await controller.saveTask(task.copyWith(important: q < 2, urgent: q == 0 || q == 2)); }
      catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('error')))); }
    }
    return Scaffold(appBar: AppBar(title: Text(t('matrix'))), body: LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth >= 700 ? (box.maxWidth-48)/2 : box.maxWidth-32;
      return SingleChildScrollView(padding: const EdgeInsets.all(16), child: Wrap(spacing: 16, runSpacing: 12, children: List.generate(4, (q) {
        final tasks = controller.tasks.where((task) => !task.done && quadrant(task) == q).toList();
        return SizedBox(width: width, child: DragTarget<PlannerTask>(onAcceptWithDetails: (details) => move(details.data,q),
          builder: (context, candidates, _) => Card(color: candidates.isNotEmpty ? Theme.of(context).colorScheme.secondaryContainer : null, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t(labels[q]), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (tasks.isEmpty) Text(t('noTasks')),
            ...tasks.map((task) => LongPressDraggable<PlannerTask>(data: task,
              feedback: Material(child: Padding(padding: const EdgeInsets.all(12), child: Text(task.title))),
              child: ListTile(contentPadding: EdgeInsets.zero, title: Text(task.title), subtitle: Text(task.day),
                trailing: PopupMenuButton<int>(tooltip: t('move'), onSelected: (value) => move(task,value),
                  itemBuilder: (_) => List.generate(4, (i) => PopupMenuItem(value: i, child: Text(t(labels[i]))))),
              ),
            )),
          ]))),
        ));
      })));
    }));
  });
}

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key, required this.controller});
  final PlannerController controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: controller, builder: (context, _) {
    final t = Words(controller.preferences.language);
    final now = DateTime.now();
    final tasks = controller.tasks;
    final history = controller.entries(EntryKind.focusHistory).where((entry) => entry.state == 'done' && entry.category == 'focus').toList();
    final goals = controller.entries(EntryKind.goals);
    final habits = controller.entries(EntryKind.habits);
    final completed = tasks.where((task) => task.done).length;
    final sevenDays = List.generate(7, (i) => DateTime(now.year, now.month, now.day - 6 + i));
    final minutes = sevenDays.map((date) => history.where((entry) => entry.day == dayKey(date)).fold<double>(0,(sum,entry) => sum + entry.value/60)).toList();
    final maxMinutes = minutes.fold<double>(1, (a,b) => a > b ? a : b);
    return Scaffold(appBar: AppBar(title: Text(t('analytics'))), body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: ListView(padding: const EdgeInsets.all(20), children: [
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('completed'), style: Theme.of(context).textTheme.titleLarge),
        Text('$completed/${tasks.length}', style: Theme.of(context).textTheme.headlineMedium),
        LinearProgressIndicator(value: tasks.isEmpty ? 0 : completed/tasks.length),
      ]))),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('focusWeek'), style: Theme.of(context).textTheme.titleLarge),
        Text('${minutes.fold<double>(0,(a,b) => a+b).round()} ${t('minutes')}'),
        const SizedBox(height: 10),
        ...List.generate(7, (i) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
          SizedBox(width: 90, child: Text(MaterialLocalizations.of(context).formatShortDate(sevenDays[i]))),
          Expanded(child: LinearProgressIndicator(value: minutes[i]/maxMinutes)),
          SizedBox(width: 42, child: Text('${minutes[i].round()}', textAlign: TextAlign.end)),
        ]))),
      ]))),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('goals'), style: Theme.of(context).textTheme.titleLarge),
        ...goals.map((goal) => Padding(padding: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(goal.title), LinearProgressIndicator(value: goal.progress)]))),
        if (goals.isEmpty) Text(t('noRecords')),
      ]))),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('habits'), style: Theme.of(context).textTheme.titleLarge),
        ...habits.map((habit) => ListTile(contentPadding: EdgeInsets.zero, title: Text(habit.title), trailing: Text('${habitStreak(habit,now)} ${t('streak')}'))),
        if (habits.isEmpty) Text(t('noRecords')),
      ]))),
    ]))));
  });
}
