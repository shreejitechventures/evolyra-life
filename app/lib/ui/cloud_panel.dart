import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/cloud_backup.dart';
import '../core/controller.dart';
import '../core/sync_engine.dart';
import '../core/sync_merge.dart';
import 'backup_panel.dart';
import 'cloud_connect.dart';
import 'strings.dart';

class PersonalCloudPanel extends StatefulWidget{
  const PersonalCloudPanel({super.key,required this.controller,required this.t,this.connection,this.sync,this.onSwitch});
  final PlannerController controller;
  final Words t;
  final CloudConnection? connection;
  final SyncSession? sync;
  final Future<void> Function(CloudConnection?)? onSwitch;
  @override State<PersonalCloudPanel> createState()=>_PersonalCloudPanelState();
}
class _PersonalCloudPanelState extends State<PersonalCloudPanel>{
  bool manualBusy=false;
  Words get t=>widget.t;
  CloudBackupClient get cloud=>widget.connection!.transport;
  String get key=>cloud.identity.vaultKey;
  SyncSession get session=>widget.sync!;
  void notice(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> run(Future<void> Function() action)async{
    if(manualBusy)return;
    setState(()=>manualBusy=true);
    try{await action();}
    on SyncConflictError{notice(t('cloudConflict'));}
    catch(_){notice(t('cloudError'));}
    finally{if(mounted)setState(()=>manualBusy=false);}
  }
  Future<String?> phrase(bool confirm)=>showDialog<String>(context:context,barrierDismissible:false,builder:(_)=>BackupPassphraseDialog(t:t,confirm:confirm));
  Future<bool> confirm(String title,String message)async=>(await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
    title:Text(title),content:Text(message),actions:[
      TextButton(onPressed:()=>Navigator.pop(dialog,false),child:Text(t('cancel'))),
      FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:Text(title)),
    ])))??false;

  Future<void> connect()=>run(()async{
    final selected=await Navigator.of(context).push<CloudConnection>(MaterialPageRoute(builder:(_)=>CloudConnectScreen(t:t)));
    if(selected==null)return;
    if(!mounted){await selected.disconnect();return;}
    try{await widget.onSwitch?.call(selected);}
    catch(_){await selected.disconnect();rethrow;}
  });
  Future<void> disconnect()=>run(()async{
    if(!await confirm(t('cloudDisconnect'),t('cloudDisconnectInfo')))return;
    await widget.onSwitch?.call(null);
  });

  String describe(Map<String,Object?>? record){
    if(record==null)return t('cloudDeleted');
    final reduced=Map<String,Object?>.from(record)..remove('id')..remove('attachment')..remove('updatedAt')..remove('seriesId');
    final text=reduced.entries.where((e)=>e.value!=null&&e.value!=''&&e.value!=false).map((e)=>'${e.key}: ${e.value is String ? e.value : jsonEncode(e.value)}').join('\n');
    return text.length>1500?'${text.substring(0,1500)}…':text;
  }
  Future<MergeChoice?> resolve(SyncConflict conflict)async{
    if(!mounted)return null;
    final decision=await showDialog<MergeChoice>(context:context,barrierDismissible:false,builder:(dialog)=>AlertDialog(
      title:Text(t('cloudConflict')),
      content:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        Text(t('cloudConflictInfo')),const SizedBox(height:12),Text(t('cloudVersionA'),style:Theme.of(context).textTheme.titleMedium),
        SelectableText(describe(conflict.local)),const SizedBox(height:12),const Divider(),Text(t('cloudVersionB'),style:Theme.of(context).textTheme.titleMedium),
        SelectableText(describe(conflict.incoming)),
        if(conflict.local?['attachment']!=conflict.incoming?['attachment'])Text(t('cloudAttachmentConflict')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:Text(t('cancel'))),
        OutlinedButton(onPressed:()=>Navigator.pop(dialog,MergeChoice.keepLocal),child:Text(t('cloudKeepA'))),
        FilledButton(onPressed:()=>Navigator.pop(dialog,MergeChoice.keepIncoming),child:Text(t('cloudKeepB')))],
    ));
    return decision;
  }
  Future<void> synchronize(bool auto)=>run(()async{
    final password=await phrase(true);if(password==null||!mounted)return;
    await session.run(password,resolve:resolve);
    if(auto&&mounted)session.startAutomatic(password);
    notice(t('cloudSyncSuccess'));
  });
  Future<void> upload()=>run(()async{
    final password=await phrase(true);if(password==null||!mounted)return;
    final encrypted=await widget.controller.exportEncrypted(password);
    if(!mounted)return;
    await cloud.upload(key,encrypted);
    notice(t('cloudUploadSuccess'));
  });
  Future<void> backups()=>run(()async{
    final files=(await cloud.list(key)).where((f)=>!CloudBackupClient.isSyncFile(f)).toList();
    if(!mounted)return;
    final selected=await showDialog<CloudBackupFile>(context:context,builder:(dialog)=>AlertDialog(
      title:Text(t('cloudBackups')),content:SizedBox(width:480,height:320,child:files.isEmpty?Center(child:Text(t('cloudNoBackups'))):
        ListView(children:files.map((file)=>ListTile(leading:const Icon(Icons.cloud_download_outlined),title:Text(file.name),
          onTap:()=>Navigator.pop(dialog,file))).toList())),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:Text(t('cancel')))],
    ));
    if(selected==null||!mounted)return;
    final action=await showDialog<String>(context:context,builder:(dialog)=>AlertDialog(title:Text(selected.name),actions:[
      TextButton(onPressed:()=>Navigator.pop(dialog),child:Text(t('cancel'))),
      OutlinedButton(onPressed:()=>Navigator.pop(dialog,'delete'),child:Text(t('delete'))),
      FilledButton(onPressed:()=>Navigator.pop(dialog,'restore'),child:Text(t('importBackup'))),
    ]));
    if(!mounted)return;
    if(action=='delete'){
      if(await confirm(t('delete'),t('cloudDeleteInfo'))){await cloud.delete(key,selected);notice(t('cloudDeletedBackup'));}
    }else if(action=='restore'){
      final password=await phrase(false);if(password==null||!mounted)return;
      final snapshot=await widget.controller.unlockBackup(await cloud.download(key,selected),password);
      if(!mounted)return;
      if(await confirm(t('importBackup'),'${t('backupCount')}: ${snapshot.tasks.length+snapshot.entries.length}\n\n${t('backupImportInfo')}')){
        session.stopAutomatic();
        final added=await widget.controller.importBackup(snapshot);
        notice('${t('backupImported')}: $added');
      }
    }
  });

  @override Widget build(BuildContext context){
    if(widget.onSwitch==null)return const SizedBox.shrink();
    if(widget.connection==null||widget.sync==null)return Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(t('cloudConnect'),style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:8),Text(t('cloudConsent')),
      const SizedBox(height:12),FilledButton.icon(onPressed:manualBusy?null:connect,icon:const Icon(Icons.cloud_outlined),label:Text(t('cloudConnect'))),
      if(manualBusy)const Padding(padding:EdgeInsets.only(top:8),child:LinearProgressIndicator()),
    ])));
    return ListenableBuilder(listenable:session,builder:(context,_){
      final busy=session.busy||manualBusy;
      return Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(cloud.identity.provider==CloudProvider.googleDrive?'Google Drive':'Microsoft OneDrive',style:Theme.of(context).textTheme.titleMedium),
        Text(cloud.identity.email),const SizedBox(height:8),Text(t('cloudVaultInfo')),const SizedBox(height:8),
        Text(session.needsReview?t('cloudReviewNeeded'):session.lastSuccess==null?t('cloudNotSynced'):'${t('cloudLastSync')}: ${session.lastSuccess!.toLocal().toString().substring(0,16)}'),
        SwitchListTile(contentPadding:EdgeInsets.zero,value:session.automatic,onChanged:busy?null:(enabled){if(enabled){synchronize(true);}else{session.stopAutomatic();}},title:Text(t('cloudAutoSync')),subtitle:Text(t('cloudAutoInfo'))),
        Wrap(spacing:8,runSpacing:8,children:[
          FilledButton.icon(onPressed:busy?null:()=>synchronize(false),icon:const Icon(Icons.sync),label:Text(t('cloudSyncNow'))),
          OutlinedButton.icon(onPressed:busy?null:upload,icon:const Icon(Icons.cloud_upload_outlined),label:Text(t('cloudUpload'))),
          OutlinedButton.icon(onPressed:busy?null:backups,icon:const Icon(Icons.cloud_download_outlined),label:Text(t('cloudBackups'))),
          TextButton(onPressed:busy?null:disconnect,child:Text(t('cloudDisconnect'))),
        ]),
        if(busy)const Padding(padding:EdgeInsets.only(top:12),child:LinearProgressIndicator()),
      ])));
    });
  }
}
