import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/models.dart';
import 'strings.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.controller});
  final PlannerController controller;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int page = 0;
  int filter = 0;
  PlannerController get c => widget.controller;
  Words get t => Words(c.preferences.language);

  Future<void> perform(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is StateError ? e.message.toString() : t('error'))));
    }
  }

  Future<void> edit([PlannerTask? task]) async {
    final result = await showDialog<PlannerTask>(
      context: context,
      builder: (_) => TaskEditor(t: t, task: task, workspace: c.preferences.workspace),
    );
    if (result != null) await perform(() => c.saveTask(result));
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
    final names = [t('today'), t('tasks'), t('settings')];
    const icons = [Icons.wb_sunny_outlined, Icons.checklist_rounded, Icons.settings_outlined];
    final content = switch (page) {
      0 => today(),
      1 => allTasks(),
      _ => settings(),
    };
    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/brand/app-icon.png', width: 34, height: 34)),
          const SizedBox(width: 10),
          const Text('Evolyra Life', style: TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: [
          if (wide) Padding(padding: const EdgeInsets.all(12), child: Center(child: Text(t('localMode'), style: Theme.of(context).textTheme.labelMedium))),
          Padding(padding: const EdgeInsets.only(right: 8), child: DropdownButtonHideUnderline(child: DropdownButton<Workspace>(
            value: c.preferences.workspace,
            onChanged: (workspace) {
              if (workspace != null) perform(() => c.updatePreferences(c.preferences.copyWith(workspace: workspace)));
            },
            items: Workspace.values.map((w) => DropdownMenuItem(value: w, child: Text(t(w.name)))).toList(),
          ))),
        ],
      ),
      body: SafeArea(child: Row(children: [
        if (wide) NavigationRail(
          extended: constraints.maxWidth >= 1120,
          selectedIndex: page,
          onDestinationSelected: (value) => setState(() => page = value),
          destinations: List.generate(names.length, (i) => NavigationRailDestination(icon: Icon(icons[i]), label: Text(names[i]))),
        ),
        if (wide) const VerticalDivider(width: 1),
        Expanded(child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: content,
        ))),
      ])),
      bottomNavigationBar: wide ? null : NavigationBar(
        selectedIndex: page,
        onDestinationSelected: (value) => setState(() => page = value),
        destinations: List.generate(names.length, (i) => NavigationDestination(icon: Icon(icons[i]), label: names[i])),
      ),
      floatingActionButton: page == 2 ? null : FloatingActionButton.extended(
        onPressed: () => edit(), icon: const Icon(Icons.add), label: Text(t('newTask')),
      ),
    );
  });

  Widget today() {
    final tasks = c.todayTasks;
    final done = tasks.where((task) => task.done).length;
    final top = tasks.where((task) => task.priority == Priority.top).toList();
    final rest = tasks.where((task) => task.priority != Priority.top).toList();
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
      const SizedBox(height: 20),
      section(t('topPriorities')),
      if (top.isEmpty) Text(t('addFirst'), style: Theme.of(context).textTheme.bodyMedium),
      ...top.map(taskTile),
      const SizedBox(height: 20),
      section(t('todayPlan')),
      if (rest.isEmpty && top.isEmpty) emptyState(),
      ...rest.map(taskTile),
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
    final tasks = c.tasks.where((task) => filter == 0 || (filter == 1 && !task.done) || (filter == 2 && task.done)).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 110), children: [
      section(t('upcoming')),
      Wrap(spacing: 8, children: List.generate(3, (i) => ChoiceChip(
        label: Text([t('filterAll'), t('filterOpen'), t('filterDone')][i]),
        selected: filter == i,
        onSelected: (_) => setState(() => filter = i),
      ))),
      const SizedBox(height: 12),
      if (tasks.isEmpty) emptyState(),
      ...tasks.map(taskTile),
    ]);
  }

  Widget taskTile(PlannerTask task) => Card(child: ListTile(
    leading: Checkbox(value: task.done, onChanged: (value) => perform(() => c.saveTask(task.copyWith(done: value ?? false)))),
    title: Text(task.title, style: TextStyle(decoration: task.done ? TextDecoration.lineThrough : null)),
    subtitle: Text('${task.day} · ${t(task.priority.name)}', maxLines: 1, overflow: TextOverflow.ellipsis),
    onTap: () => edit(task),
    trailing: IconButton(tooltip: t('delete'), icon: const Icon(Icons.delete_outline), onPressed: () => askDelete(task)),
  ));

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
          items: ['system', 'light', 'dark'].map((mode) => DropdownMenuItem(value: mode, child: Text(t(mode)))).toList(),
          onChanged: (value) { if (value != null) perform(() => c.updatePreferences(c.preferences.copyWith(theme: value))); },
        ),
      ),
    ])),
    const SizedBox(height: 20),
    section(t('privacy')),
    Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.lock_outline), const SizedBox(width: 10), Expanded(child: Text(t('localMode'), style: Theme.of(context).textTheme.titleMedium))]),
      const SizedBox(height: 12),
      Text(t('privacyInfo')),
      const SizedBox(height: 8),
      Text(t('syncInfo')),
    ]))),
  ]);
}

class TaskEditor extends StatefulWidget {
  const TaskEditor({super.key, required this.t, required this.workspace, this.task});
  final Words t;
  final Workspace workspace;
  final PlannerTask? task;
  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  final keyForm = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.task?.title ?? '');
  late final notes = TextEditingController(text: widget.task?.notes ?? '');
  late DateTime date = DateTime.tryParse(widget.task?.day ?? '') ?? DateTime.now();
  late Priority priority = widget.task?.priority ?? Priority.normal;
  Words get t => widget.t;

  @override
  void dispose() {
    title.dispose();
    notes.dispose();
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
          if (chosen != null && mounted) setState(() => date = chosen);
        },
      ),
      DropdownButtonFormField<Priority>(
        initialValue: priority,
        decoration: InputDecoration(labelText: t('priority')),
        items: Priority.values.map((p) => DropdownMenuItem(value: p, child: Text(t(p.name)))).toList(),
        onChanged: (p) { if (p != null) setState(() => priority = p); },
      ),
    ])))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
      FilledButton(onPressed: () {
        if (!keyForm.currentState!.validate()) return;
        final task = widget.task ?? PlannerTask(id: newId(), workspace: widget.workspace, title: '', day: dayKey(date));
        Navigator.pop(context, task.copyWith(title: title.text.trim(), notes: notes.text.trim(), day: dayKey(date), priority: priority));
      }, child: Text(t('save'))),
    ],
  );
}
