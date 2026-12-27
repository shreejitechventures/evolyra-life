import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/controller.dart';
import '../core/entry.dart';
import '../core/models.dart';
import 'strings.dart';
import 'execution_tools.dart';
import 'notebook.dart';
import 'pdf_export.dart';
import 'automations_screen.dart';
import 'ai_planner.dart';
import 'day_architect.dart';

IconData entryIcon(EntryKind kind) => switch (kind) {
  EntryKind.goals => Icons.track_changes_rounded,
  EntryKind.vision => Icons.collections_outlined,
  EntryKind.habits => Icons.repeat_rounded,
  EntryKind.countdowns => Icons.hourglass_bottom,
  EntryKind.projects => Icons.view_kanban_outlined,
  EntryKind.notes => Icons.notes_outlined,
  EntryKind.journal => Icons.book_outlined,
  EntryKind.finance => Icons.account_balance_wallet_outlined,
  EntryKind.health => Icons.favorite_outline,
  EntryKind.learning => Icons.school_outlined,
  EntryKind.inbox => Icons.inbox_outlined,
  EntryKind.routines => Icons.checklist_rounded,
  EntryKind.clients => Icons.people_outline,
  EntryKind.focusHistory => Icons.timer_outlined,
  EntryKind.notebook => Icons.draw_outlined,
  EntryKind.automations => Icons.bolt_outlined,
  EntryKind.memories => Icons.photo_album_outlined,
  EntryKind.meals => Icons.restaurant_menu_outlined,
  EntryKind.grocery => Icons.shopping_basket_outlined,
  EntryKind.lists => Icons.checklist_outlined,
  EntryKind.diary => Icons.auto_stories_outlined,
};

class PlannerTools extends StatelessWidget {
  const PlannerTools({super.key, required this.controller, required this.t});
  final PlannerController controller;
  final Words t;
  void open(BuildContext context, EntryKind kind) {
    if (kind == EntryKind.notebook) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotebookScreen(controller: controller)));
    } else if (kind == EntryKind.automations) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AutomationsScreen(controller: controller)));
    } else {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryScreen(controller: controller, kind: kind)));
    }
  }
  @override
  Widget build(BuildContext context) {
    final groups = <String,List<EntryKind>>{
      'plan': [EntryKind.goals, EntryKind.vision, EntryKind.habits, EntryKind.countdowns],
      'life': [EntryKind.journal, EntryKind.finance, EntryKind.health, EntryKind.routines],
      'work': [EntryKind.projects, EntryKind.notes, EntryKind.notebook, EntryKind.learning, EntryKind.inbox, EntryKind.clients, EntryKind.automations],
    };
    return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 80), children: [
      Text(t('tools'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.tonalIcon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DayArchitectScreen(controller: controller))), icon: const Icon(Icons.auto_fix_high), label: Text(t('dayArchitect'))),
        FilledButton.tonalIcon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AiPlannerScreen(controller: controller))), icon: const Icon(Icons.auto_awesome_outlined), label: Text(t('aiAssistant'))),
        FilledButton.tonalIcon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PdfExportScreen(controller: controller))), icon: const Icon(Icons.picture_as_pdf_outlined), label: Text(t('pdfPlanner'))),
        FilledButton.tonalIcon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FocusScreen(controller: controller))), icon: const Icon(Icons.timer_outlined), label: Text(t('focus'))),
        FilledButton.tonalIcon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MatrixScreen(controller: controller))), icon: const Icon(Icons.grid_view), label: Text(t('matrix'))),
        FilledButton.tonalIcon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AnalyticsScreen(controller: controller))), icon: const Icon(Icons.analytics_outlined), label: Text(t('analytics'))),
      ]),
      for (final group in groups.entries) ...[
        const SizedBox(height: 20),
        Text(t(group.key), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, box) => Wrap(spacing: 10, runSpacing: 10,
          children: group.value.map((kind) => SizedBox(width: box.maxWidth >= 680 ? (box.maxWidth-20)/3 : (box.maxWidth-10)/2,
            child: Card(child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => open(context, kind),
            child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(entryIcon(kind), color: Theme.of(context).colorScheme.primary, size: 28),
              const SizedBox(height: 12),
              Text(t(kind.name), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              Text('${controller.entries(kind).length}', style: Theme.of(context).textTheme.labelLarge),
            ])),
          )))).toList(),
        )),
      ],
    ]);
  }
}

class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key, required this.controller, required this.kind, this.embedded = false});
  final PlannerController controller;
  final EntryKind kind;
  final bool embedded;
  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  PlannerController get c => widget.controller;
  EntryKind get kind => widget.kind;
  Words get t => Words(c.preferences.language);
  String search = '';
  bool board = false;
  Future<void> perform(Future<void> Function() action) async {
    try { await action(); } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('error'))));
    }
  }
  Future<void> edit([PlannerEntry? entry]) async {
    final result = await showDialog<PlannerEntry>(context: context, builder: (_) => EntryEditor(
      controller: c, kind: kind, entry: entry, t: t, workspace: c.preferences.workspace));
    if (result != null) await perform(() => c.saveEntry(result));
  }
  Future<void> remove(PlannerEntry entry) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(t('delete')), content: Text(entry.title),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('delete')))],
    ));
    if (confirmed == true) await perform(() => c.removeEntry(entry));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: c, builder: (context, _) {
    final all = c.entries(kind);
    final entries = all.where((entry) => ('${entry.title} ${entry.detail} ${entry.category}').toLowerCase().contains(search.toLowerCase())).toList();
    final list = ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      if(widget.embedded) Row(children:[Expanded(child:Text(t(kind.name),style:Theme.of(context).textTheme.headlineSmall)),FilledButton.tonalIcon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:Text(t('add')))]),
      const SizedBox(height: 10),
      TextField(decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t('searchRecords')), onChanged: (value) => setState(() => search = value)),
      const SizedBox(height: 16),
      if (kind == EntryKind.finance) financeSummary(all),
      if (entries.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
        Icon(entryIcon(kind), size: 36), const SizedBox(height: 12), Text(t('noRecords')), const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () => edit(), icon: const Icon(Icons.add), label: Text(t('add'))),
      ]))),
      if (kind == EntryKind.projects && board) projectBoard(entries) else ...entries.map(entryCard),
    ]);
    if(widget.embedded)return list;
    return Scaffold(
      appBar: AppBar(title: Text(t(kind.name)), actions: [
        if (kind == EntryKind.projects) IconButton(tooltip: t(board ? 'listView' : 'boardView'), icon: Icon(board ? Icons.list : Icons.view_kanban_outlined), onPressed: () => setState(() => board = !board)),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(), icon: const Icon(Icons.add), label: Text(t('add'))),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000),
        child: list))),
    );
  });

  Widget financeSummary(List<PlannerEntry> entries) {
    final totals = financeTotals(entries, month: dayKey(DateTime.now()).substring(0,7));
    if (totals.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: totals.entries.map((currency) {
      final values = currency.value;
      final income = values['income']!, expense = values['expense']!, budget = values['budget']!;
      return Card(color: Theme.of(context).colorScheme.secondaryContainer, child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${t('month')} · ${currency.key}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Text('${t('income')} ${income.toStringAsFixed(2)}   ·   ${t('expense')} ${expense.toStringAsFixed(2)}'),
        Text('${t('availableBalance')} ${(income-expense-values['savings']!).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        Text('${t('savings')} ${values['savings']!.toStringAsFixed(2)}'),
        if (budget > 0) ...[Text('${t('budget')} ${budget.toStringAsFixed(2)}'), LinearProgressIndicator(value: (expense/budget).clamp(0.0,1.0).toDouble())],
      ])));
    }).toList());
  }
  Widget projectBoard(List<PlannerEntry> entries) => LayoutBuilder(builder: (context, box) {
    final width = box.maxWidth > 720 ? (box.maxWidth-16)/3 : box.maxWidth;
    return Wrap(spacing: 8, runSpacing: 12, children: ['todo','doing','done'].map((state) =>
      SizedBox(width: width, child: DragTarget<PlannerEntry>(
        onAcceptWithDetails: (details) => perform(() => c.saveEntry(details.data.copyWith(state: state))),
        builder: (context, candidates, _) => Card(color: candidates.isEmpty ? null : Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t(state), style: Theme.of(context).textTheme.titleLarge),
            ...entries.where((e) => (e.state == 'active' ? 'todo' : e.state) == state).map((entry) => LongPressDraggable<PlannerEntry>(
              data: entry, feedback: Material(child: Padding(padding: const EdgeInsets.all(12), child: Text(entry.title))),
              child: entryCard(entry),
            )),
          ])),
        ),
      )),
    ).toList());
  });

  Future<void> exportNote(PlannerEntry entry) async {
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(t('exportNote')),content:Text(t('exportNoteInfo')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('exportNote')))]));
    if(accepted!=true||!mounted)return;
    await perform(()async{
      final contents=[entry.title,entry.day,'',entry.detail].join('\n');
      await FilePicker.platform.saveFile(fileName:'Evolyra-Life-Note-'+entry.day+'.txt',
        bytes:Uint8List.fromList(utf8.encode(contents)));
    });
  }

  Widget entryCard(PlannerEntry entry) {
    final today = DateTime.now();
    final shown = entry.detail.trim();
    final images = [EntryKind.vision,EntryKind.memories].contains(kind) && entry.attachment.isNotEmpty;
    Uint8List? image;
    if (images) { try { image = base64Decode(entry.attachment); } catch (_) {} }
    final linked = entry.relatedId.isEmpty ? <PlannerEntry>[] : c.entries(EntryKind.notes).where((n) => n.id == entry.relatedId).toList();
    return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(entryIcon(kind), color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: InkWell(onTap: () => edit(entry), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          Text('${entry.day}${entry.category.isEmpty ? '' : ' · ${t(entry.category)}'}'),
        ]))),
        PopupMenuButton<String>(onSelected: (choice) {
          if (choice == 'edit') edit(entry);
          if (choice == 'exportNote') exportNote(entry);
          if (choice == 'delete') remove(entry);
          if (choice == 'copy') Clipboard.setData(ClipboardData(text: '${entry.title}\n${entry.detail}'));
        }, itemBuilder: (context) => [
          PopupMenuItem(value: 'edit', child: Text(t('edit'))),
          if(kind==EntryKind.notes)PopupMenuItem(value:'exportNote',child:Text(t('exportNote'))),
          if (kind == EntryKind.notes || kind == EntryKind.journal || kind == EntryKind.memories || kind == EntryKind.inbox) PopupMenuItem(value: 'copy', child: Text(t('copy'))),
          PopupMenuItem(value: 'delete', child: Text(t('delete'))),
        ]),
      ]),
      if (image != null) ...[const SizedBox(height: 10), ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(image, height: 160, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, error, stack) => const Icon(Icons.broken_image_outlined)))],
      if (shown.isNotEmpty) ...[const SizedBox(height: 8), Text(entry.detail, maxLines: 6, overflow: TextOverflow.ellipsis)],
      if (kind == EntryKind.goals || kind == EntryKind.learning) ...[
        const SizedBox(height: 12), LinearProgressIndicator(value: entry.progress),
        Row(children: [Expanded(child: Text('${(entry.progress*100).round()}% · ${entry.value.toStringAsFixed(0)}/${entry.target.toStringAsFixed(0)} ${entry.unit}')), TextButton(onPressed: entry.target <= 0 || entry.value >= entry.target ? null : () => perform(() => c.saveEntry(entry.copyWith(value: (entry.value+1).clamp(0.0, entry.target).toDouble()))), child: const Text('+1'))]),
      ],
      if (kind == EntryKind.habits) ...[
        const SizedBox(height: 12),
        Row(children: [Expanded(child: Text('${habitStreak(entry,today)} ${t('streak')}')), FilterChip(label: Text(t('today')), selected: entry.logs.contains(dayKey(today)), onSelected: habitScheduled(entry,today) ? (_) => perform(() => c.logHabit(entry,today)) : null)]),
        Wrap(spacing: 4, runSpacing: 4, children: List.generate(28, (index) {
          final date = DateTime(today.year, today.month, today.day - (27-index));
          final logged = entry.logs.contains(dayKey(date));
          return Tooltip(message: dayKey(date), child: Semantics(label: dayKey(date), selected: logged, button: true, child: InkWell(
            onTap: habitScheduled(entry, date) ? () => perform(() => c.logHabit(entry,date)) : null,
            child: Container(height: 22, width: 22, decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: logged ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest)),
          )));
        })),
      ],
      if (kind == EntryKind.countdowns) Text('${daysBetween(today, DateTime.parse(entry.day))} ${t('daysRemaining')}', style: Theme.of(context).textTheme.headlineSmall),
      if (kind == EntryKind.projects) ...[
        Text('${c.tasks.where((task) => task.projectId == entry.id && task.done).length}/${c.tasks.where((task) => task.projectId == entry.id).length} ${t('tasks')}'),
        DropdownButton<String>(value: ['todo','doing','done'].contains(entry.state) ? entry.state : 'todo',
          items: ['todo','doing','done'].map((state) => DropdownMenuItem(value: state, child: Text(t(state)))).toList(),
          onChanged: (state) { if (state != null) perform(() => c.saveEntry(entry.copyWith(state: state))); }),
      ],
      if (kind == EntryKind.finance || kind == EntryKind.health) Text('${entry.value.toStringAsFixed(2)} ${entry.unit}', style: Theme.of(context).textTheme.titleLarge),
      if (kind == EntryKind.notes && linked.isNotEmpty) Text('${t('linkedNote')}: ${linked.first.title}'),
      if (kind == EntryKind.inbox) FilledButton.tonalIcon(onPressed: entry.state == 'done' ? null : () => perform(() => c.convertInbox(entry)), icon: const Icon(Icons.arrow_forward), label: Text(t(entry.state == 'done' ? 'done' : 'convertTask'))),
      if (kind == EntryKind.clients) DropdownButton<String>(value: ['active','waiting','done'].contains(entry.state) ? entry.state : 'active', items: ['active','waiting','done'].map((state) => DropdownMenuItem(value: state, child: Text(t(state)))).toList(), onChanged: (state) { if (state != null) perform(() => c.saveEntry(entry.copyWith(state: state))); }),
      ...entry.checklist.asMap().entries.map((item) => CheckboxListTile(
        contentPadding: EdgeInsets.zero, dense: true, controlAffinity: ListTileControlAffinity.leading,
        title: Text(item.value.text), value: item.value.done,
        onChanged: (value) {
          final updated = [...entry.checklist];
          updated[item.key] = item.value.copyWith(done: value ?? false);
          perform(() => c.saveEntry(entry.copyWith(checklist: updated)));
        },
      )),
      if (kind == EntryKind.routines && entry.checklist.isNotEmpty) TextButton(onPressed: () => perform(() => c.saveEntry(entry.copyWith(checklist: entry.checklist.map((item) => item.copyWith(done: false)).toList()))), child: Text(t('reset'))),
    ])));
  }
}

class EntryEditor extends StatefulWidget {
  const EntryEditor({super.key, required this.controller, required this.kind, required this.workspace, required this.t, this.entry});
  final PlannerController controller;
  final EntryKind kind;
  final Workspace workspace;
  final Words t;
  final PlannerEntry? entry;
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  final form = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.entry?.title ?? '');
  late final detail = TextEditingController(text: widget.entry?.detail ?? '');
  late final value = TextEditingController(text: (widget.entry?.value ?? 0).toString());
  late final target = TextEditingController(text: (widget.entry?.target ?? 10).toString());
  late final unit = TextEditingController(text: widget.entry?.unit ?? (kind == EntryKind.finance ? 'INR' : ''));
  final checklist = TextEditingController();
  late List<ChecklistItem> items = [...?widget.entry?.checklist];
  late DateTime date = DateTime.tryParse(widget.entry?.day ?? '') ?? DateTime.now();
  late String category = widget.entry?.category.isNotEmpty == true ? widget.entry!.category : (categories.isEmpty ? '' : categories.first);
  late String image = widget.entry?.attachment ?? '';
  late int alertMinute = widget.entry?.alertMinute ?? -1;
  late String relatedId = widget.entry?.relatedId ?? '';
  EntryKind get kind => widget.kind;
  Words get t => widget.t;
  bool get quantity => [EntryKind.goals,EntryKind.learning,EntryKind.finance,EntryKind.health].contains(kind);
  bool get hasTarget => kind == EntryKind.goals || kind == EntryKind.learning;
  bool get hasChecklist => [EntryKind.goals,EntryKind.routines,EntryKind.projects,EntryKind.learning].contains(kind);
  List<String> get categories => switch (kind) {
    EntryKind.goals => ['year','quarter','month','week','financial'],
    EntryKind.habits => ['daily','weekdays','weekly'],
    EntryKind.journal => ['great','good','neutral','difficult'],
    EntryKind.finance => ['income','expense','budget','savings'],
    EntryKind.health => ['sleep','steps','water','activity','mood'],
    EntryKind.learning => ['course','reading','study'],
    EntryKind.routines => ['morning','evening','custom'],
    _ => [],
  };

  @override
  void dispose() {
    title.dispose(); detail.dispose(); value.dispose(); target.dispose(); unit.dispose(); checklist.dispose();
    super.dispose();
  }
  String? numeric(String? text) {
    final v = double.tryParse(text ?? '');
    return v == null || !v.isFinite || v < 0 ? t('invalidNumber') : null;
  }
  void addItem() {
    if (checklist.text.trim().isNotEmpty) setState(() { items.add(ChecklistItem(newId(),checklist.text.trim(),false)); checklist.clear(); });
  }
  Future<void> pickImage() async {
    try {
      final selected = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
      if (selected == null || selected.files.isEmpty || !mounted) return;
      final file = selected.files.single;
      if (file.size > 20000000 || file.bytes == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('imageLimit')))); return;
      }
      final buffer=await ui.ImmutableBuffer.fromUint8List(file.bytes!);
      late final Uint8List jpeg;
      try {
        final descriptor=await ui.ImageDescriptor.encoded(buffer);
        try {
          final scale=math.min(1.0,1100/math.max(descriptor.width,descriptor.height));
          final codec=await descriptor.instantiateCodec(targetWidth: math.max(1,(descriptor.width*scale).round()),targetHeight: math.max(1,(descriptor.height*scale).round()));
          try {
            final frame=await codec.getNextFrame();
            try {
              final raw=await frame.image.toByteData(format:ui.ImageByteFormat.png);
              if(raw==null)throw const FormatException('Unsupported photo');
              final decoded=img.decodePng(raw.buffer.asUint8List(raw.offsetInBytes,raw.lengthInBytes));
              if(decoded==null)throw const FormatException('Unsupported photo');
              jpeg=img.encodeJpg(decoded,quality:78);
            } finally {frame.image.dispose();}
          } finally {codec.dispose();}
        } finally {descriptor.dispose();}
      } finally {buffer.dispose();}
      if(!mounted)return;
      if(jpeg.length>2000000)throw const FormatException('Photo too large');
      setState(() => image = base64Encode(jpeg));
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('error')))); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t(kind.name)),
    content: SizedBox(width: 480, child: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: title, maxLength: 160, autofocus: true, decoration: InputDecoration(labelText: t('title')), validator: (v) => v?.trim().isEmpty != false ? t('title') : null),
      TextFormField(controller: detail, maxLength: 4000, maxLines: 4, decoration: InputDecoration(labelText: t(kind == EntryKind.memories ? 'memoryStory' : kind == EntryKind.journal ? 'gratitude' : 'notes'))),
      OutlinedButton.icon(icon: const Icon(Icons.calendar_today), label: Text(MaterialLocalizations.of(context).formatMediumDate(date)), onPressed: () async {
        final chosen = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100));
        if (chosen != null && mounted) setState(() => date = chosen);
      }),
      if(kind==EntryKind.habits||kind==EntryKind.countdowns)Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[
        OutlinedButton.icon(icon:const Icon(Icons.notifications_none),label:Text(alertMinute<0?t('reminders'):TimeOfDay(hour:alertMinute~/60,minute:alertMinute%60).format(context)),onPressed:()async{
          final chosen=await showTimePicker(context:context,initialTime:alertMinute<0?const TimeOfDay(hour:9,minute:0):TimeOfDay(hour:alertMinute~/60,minute:alertMinute%60));
          if(chosen!=null&&mounted)setState(()=>alertMinute=chosen.hour*60+chosen.minute);
        }),
        if(alertMinute>=0)IconButton(tooltip:t('delete'),icon:const Icon(Icons.close),onPressed:()=>setState(()=>alertMinute=-1)),
      ]),
      if (categories.isNotEmpty) DropdownButtonFormField<String>(initialValue: categories.contains(category) ? category : categories.first, decoration: InputDecoration(labelText: t('category')), items: categories.map((c) => DropdownMenuItem(value: c, child: Text(t(c)))).toList(), onChanged: (v) { if (v != null) setState(() => category = v); }),
      if (quantity) TextFormField(controller: value, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: t('value')), validator: numeric),
      if (hasTarget) TextFormField(controller: target, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: t('target')), validator: numeric),
      if (kind == EntryKind.finance || kind == EntryKind.health || kind==EntryKind.goals) TextFormField(controller: unit, maxLength: 12, decoration: InputDecoration(labelText: t(kind == EntryKind.finance ? 'currency' : 'unit')), validator: (v) => kind!=EntryKind.goals&&v?.trim().isEmpty != false ? t('unit') : null),
      if (kind == EntryKind.notes) DropdownButtonFormField<String>(initialValue: widget.controller.entries(EntryKind.notes).any((e) => e.id == relatedId && e.id != widget.entry?.id) ? relatedId : '', decoration: InputDecoration(labelText: t('linkedNote')), items: [DropdownMenuItem(value: '', child: Text(t('none'))), ...widget.controller.entries(EntryKind.notes).where((n) => n.id != widget.entry?.id).map((n) => DropdownMenuItem(value: n.id, child: Text(n.title, overflow: TextOverflow.ellipsis)))], onChanged: (v) => setState(() => relatedId = v ?? '')),
      if ([EntryKind.vision,EntryKind.memories].contains(kind)&&image.isNotEmpty) ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.memory(base64Decode(image),height:120,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,error,stack)=>const Icon(Icons.broken_image_outlined))),
      if ([EntryKind.vision,EntryKind.memories].contains(kind)) Row(children: [Expanded(child: OutlinedButton.icon(onPressed: pickImage, icon: const Icon(Icons.image_outlined), label: Text(t('chooseImage')))), if (image.isNotEmpty) IconButton(onPressed: () => setState(() => image = ''), icon: const Icon(Icons.close))]),
      if (hasChecklist) ...[
        Row(children: [Expanded(child: TextField(controller: checklist, decoration: InputDecoration(labelText: t('checklist')), onSubmitted: (_) => addItem())), IconButton(onPressed: addItem, icon: const Icon(Icons.add))]),
        ...items.asMap().entries.map((e) => ListTile(title: Text(e.value.text), leading: Checkbox(value: e.value.done, onChanged: (v) => setState(() => items[e.key] = e.value.copyWith(done: v ?? false))), trailing: IconButton(onPressed: () => setState(() => items.removeAt(e.key)), icon: const Icon(Icons.close)))),
      ],
    ])))),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))), FilledButton(onPressed: () {
      if (!form.currentState!.validate()) return;
      if(kind==EntryKind.memories&&image.isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('chooseImage'))));return;}
      final original = widget.entry ?? PlannerEntry(id: newId(), workspace: widget.workspace, kind: kind, title: '', day: dayKey(date), state: kind == EntryKind.projects ? 'todo' : 'active');
      Navigator.pop(context, original.copyWith(title: title.text.trim(), detail: detail.text.trim(), day: dayKey(date), category: category, value: quantity ? double.parse(value.text) : 0, target: hasTarget ? double.parse(target.text) : 0, unit: unit.text.trim().toUpperCase(), checklist: items, relatedId: relatedId, attachment: image, alertMinute:alertMinute));
    }, child: Text(t('save')))],
  );
}
