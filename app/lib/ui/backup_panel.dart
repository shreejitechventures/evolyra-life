import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/controller.dart';
import '../core/backup_cipher.dart';
import 'strings.dart';

class BackupPanel extends StatefulWidget {
  const BackupPanel({super.key, required this.controller, required this.t});
  final PlannerController controller;
  final Words t;
  @override
  State<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends State<BackupPanel> {
  bool busy = false;
  Words get t => widget.t;
  void notice(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<String?> password(bool confirm) => showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => BackupPassphraseDialog(t: t, confirm: confirm),
  );

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } on BackupException {
      notice(t('backupUnlockError'));
    } on FormatException {
      notice(t('backupConflict'));
    } catch (_) {
      notice(t('backupError'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> exportFile() => run(() async {
    final phrase = await password(true);
    if (phrase == null || !mounted) return;
    final encrypted = await widget.controller.exportEncrypted(phrase);
    if (!mounted) return;
    final filename = 'evolyra-life-${DateTime.now().millisecondsSinceEpoch}.evolyra';
    final result = await FilePicker.platform.saveFile(
      dialogTitle: t('exportBackup'), fileName: filename,
      bytes: Uint8List.fromList(utf8.encode(encrypted)),
    );
    if (result != null || kIsWeb) notice(t('backupSaveVerify'));
  });

  Future<void> restore() => run(() async {
    const maxBytes = 24 * 1024 * 1024;
    final selection = await FilePicker.platform.pickFiles(
      allowMultiple: false, type: FileType.any, withData: false, withReadStream: true,
    );
    if (selection == null || !mounted) return;
    final file = selection.files.single;
    if (file.size > maxBytes) throw const BackupException('File exceeds limit.');
    final builder = BytesBuilder(copy: false);
    final stream = file.readStream;
    if (stream != null) {
      await for (final chunk in stream) {
        if (builder.length + chunk.length > maxBytes) throw const BackupException('File exceeds limit.');
        builder.add(chunk);
      }
    } else if (file.bytes != null) {
      builder.add(file.bytes!);
    } else {
      throw const BackupException('Unable to read the selected file.');
    }
    if (!mounted) return;
    final phrase = await password(false);
    if (phrase == null || !mounted) return;
    final snapshot = await widget.controller.unlockBackup(utf8.decode(builder.takeBytes()), phrase);
    if (!mounted) return;
    final accepted = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(t('importBackup')),
      content: Text('${t('backupCount')}: ${snapshot.tasks.length + snapshot.entries.length}\n\n${t('backupImportInfo')}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(t('importBackup'))),
      ],
    ));
    if (accepted != true || !mounted) return;
    final added = await widget.controller.importBackup(snapshot);
    notice('${t('backupImported')}: $added');
  });

  @override
  Widget build(BuildContext context) => Card(child: Padding(
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t('encryptedBackups'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Text(t('backupInfo')),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(onPressed: busy ? null : exportFile, icon: const Icon(Icons.download_outlined), label: Text(t('exportBackup'))),
        OutlinedButton.icon(onPressed: busy ? null : restore, icon: const Icon(Icons.upload_file), label: Text(t('importBackup'))),
      ]),
      if (busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
    ]),
  ));
}

class BackupPassphraseDialog extends StatefulWidget {
  const BackupPassphraseDialog({required this.t, required this.confirm});
  final Words t;
  final bool confirm;
  @override
  State<BackupPassphraseDialog> createState() => BackupPassphraseDialogState();
}

class BackupPassphraseDialogState extends State<BackupPassphraseDialog> {
  final first = TextEditingController();
  final second = TextEditingController();
  final keyForm = GlobalKey<FormState>();
  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return AlertDialog(
      title: Text(t('backupPassword')),
      content: SingleChildScrollView(child: Form(key: keyForm, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(t('backupPasswordInfo')),
        const SizedBox(height: 12),
        TextFormField(controller: first, obscureText: true, autocorrect: false, enableSuggestions: false,
          decoration: InputDecoration(labelText: t('backupPassword')), maxLength: 1024,
          validator: (v) => (v?.length ?? 0) < 12 ? t('backupPasswordInfo') : null),
        if (widget.confirm) TextFormField(controller: second, obscureText: true, autocorrect: false, enableSuggestions: false,
          decoration: InputDecoration(labelText: t('backupConfirm')), validator: (v) => v != first.text ? t('backupMismatch') : null),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
        FilledButton(onPressed: () { if (keyForm.currentState!.validate()) Navigator.pop(context, first.text); }, child: Text(t('backupContinue'))),
      ],
    );
  }
}
