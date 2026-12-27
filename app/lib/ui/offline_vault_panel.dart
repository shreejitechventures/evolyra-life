import 'package:flutter/material.dart';
import '../core/account_vault.dart';
import '../core/controller.dart';
import '../core/database.dart';
import 'backup_panel.dart';
import 'cloud_connect.dart';
import 'strings.dart';

class OfflineVaultPanel extends StatefulWidget {
  const OfflineVaultPanel({super.key,required this.controller,required this.t,this.connection,this.onSwitchOffline,this.onLocal});
  final PlannerController controller;
  final Words t;
  final CloudConnection? connection;
  final Future<void> Function(OfflineVault)? onSwitchOffline;
  final Future<void> Function()? onLocal;
  @override State<OfflineVaultPanel> createState()=>_OfflineVaultPanelState();
}

class _OfflineVaultPanelState extends State<OfflineVaultPanel>{
  bool busy=false;
  Words get t=>widget.t;
  void message(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> run(Future<void> Function(OfflineVaultRegistry) action) async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      final db=await openVaultRegistryDatabase();
      try{await action(OfflineVaultRegistry(db));}finally{await db.close();}
    }catch(_){message(t('offlineAccessError'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<String?> password(bool confirm)=>showDialog<String>(context:context,barrierDismissible:false,builder:(_)=>BackupPassphraseDialog(t:t,confirm:confirm));
  Future<void> enable()=>run((registry)async{
    final connection=widget.connection;
    if(connection==null)return;
    var input='';
    final label=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
        title:Text(t('offlineEnable')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(t('offlineLimits')),Text(t('offlineLabelInfo')),
          TextField(onChanged:(value)=>input=value,maxLength:80,decoration:InputDecoration(labelText:t('offlineLabel'))),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,input.trim()),child:Text(t('proceed')))]));
    if(label==null||label.isEmpty||!mounted)return;
    final passphrase=await password(true);
    if(passphrase==null||!mounted||!identical(connection,widget.connection))return;
    await registry.enable(connection.identity,label,passphrase);
    message(t('offlineEnabled'));
  });
  Future<void> unlock()=>run((registry)async{
    final choices=await registry.choices();
    if(!mounted)return;
    if(choices.isEmpty){message(t('offlineNoAccess'));return;}
    final choice=await showDialog<OfflineVaultChoice>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(t('offlineOpen')),content:SizedBox(width:420,height:300,child:ListView(children:choices.map((choice)=>ListTile(
        leading:const Icon(Icons.lock_outline),title:Text(choice.label),onTap:()=>Navigator.pop(ctx,choice))).toList())),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('cancel')))]));
    if(choice==null||!mounted)return;
    final passphrase=await password(false);
    if(passphrase==null||!mounted)return;
    final vault=await registry.unlock(choice,passphrase);
    if(mounted)await widget.onSwitchOffline?.call(vault);
  });
  Future<void> disable()=>run((registry)async{
    final connection=widget.connection;
    if(connection==null)return;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(t('offlineDisable')),content:Text(t('offlineDisableInfo')),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('offlineDisable')))]));
    if(yes!=true||!mounted||!identical(connection,widget.connection))return;
    await registry.disable(connection.identity);
    message(t('offlineDisabled'));
  });
  @override Widget build(BuildContext context){
    if(widget.onSwitchOffline==null)return const SizedBox.shrink();
    final online=widget.connection!=null;
    final account=widget.controller.store.accountKey!=null;
    return Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(t('offlineAccess'),style:Theme.of(context).textTheme.titleMedium),
      const SizedBox(height:8),Text(account&&!online?t('offlineActiveInfo'):t('offlineInfo')),
      const SizedBox(height:12),Wrap(spacing:8,runSpacing:8,children:[
        if(online)...[
          OutlinedButton.icon(onPressed:busy?null:enable,icon:const Icon(Icons.lock_person_outlined),label:Text(t('offlineEnable'))),
          TextButton(onPressed:busy?null:disable,child:Text(t('offlineDisable'))),
        ]else if(!account)OutlinedButton.icon(onPressed:busy?null:unlock,icon:const Icon(Icons.lock_open_outlined),label:Text(t('offlineOpen')))
        else TextButton(onPressed:busy||widget.onLocal==null?null:()=>run((_)async{await widget.onLocal?.call();}),child:Text(t('offlineReturnLocal'))),
      ]),
      if(busy)const Padding(padding:EdgeInsets.only(top:8),child:LinearProgressIndicator()),
    ])));
  }
}
