import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/controller.dart';
import 'core/database.dart';
import 'ui/home.dart';
import 'ui/cloud_connect.dart';
import 'core/account_vault.dart';
import 'core/sync_engine.dart';
import 'core/device_reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap());
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> with WidgetsBindingObserver {
  final reminders=DeviceReminders();
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);}
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed)unawaited(reminders.refresh());
  }
  late Future<PlannerController> future = open();
  PlannerController? active;
  CloudConnection? cloud;
  SyncSession? sync;
  bool switching=false;

  Future<void> switchVault(CloudConnection? next) => switchTo(next:next);
  Future<void> switchOfflineVault(OfflineVault vault)=>switchTo(offline:vault);

  Future<void> switchTo({CloudConnection? next,OfflineVault? offline}) async {
    if(switching)throw StateError('Vault switch already in progress.');
    switching=true;
    PlannerController? created;
    try{
      final key=offline?.key??(next==null?null:await accountStorageKey(next.identity));
      final previous=active;
      if(previous==null||previous.store.accountKey!=key)created=await openKey(key);
      if(!mounted){if(created!=null){await created.store.close();created.dispose();}await next?.disconnect();return;}
      final oldCloud=cloud,oldSync=sync;
      await oldSync?.close();
      await oldCloud?.disconnect();
      if(!mounted){if(created!=null){await created.store.close();created.dispose();}await next?.disconnect();return;}
      final newController=created??previous!;
      final newSync=next==null?null:SyncSession(SyncEngine(newController,next.transport));
      reminders.bind(newController);
      setState((){active=newController;cloud=next;sync=newSync;});
      created=null;
      if(previous!=null&&!identical(previous,newController))WidgetsBinding.instance.addPostFrameCallback((_)async{await previous.store.close();previous.dispose();});
    }catch(_){
      if(created!=null){await created.store.close();created.dispose();}
      await next?.disconnect();
      rethrow;
    }finally{switching=false;}
  }

  Future<PlannerController> open()=>openKey(null);
  Future<PlannerController> openKey(String? key) async {
    final controller=PlannerController(PlannerStore(await openLocalDatabase(accountStorageKey:key),accountKey:key));
    try {
      await controller.load();
      return controller;
    } catch (_) {
      await controller.store.close();
      controller.dispose();
      rethrow;
    }
  }

  @override
  void dispose(){
    WidgetsBinding.instance.removeObserver(this);
    reminders.dispose();
    final c=active,s=sync,connection=cloud;
    unawaited(()async{await s?.close();await connection?.disconnect();if(c!=null){await c.store.close();c.dispose();}}());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PlannerController>(
    future: future,
    builder: (context, snapshot) {
      if(snapshot.hasData){
        if(active==null){active=snapshot.data!;reminders.bind(active!);}
        return EvolyraApp(key:ValueKey(active!.store.accountKey??'local'),controller:active!,cloud:cloud,sync:sync,onSwitchVault:switchVault,onSwitchOffline:switchOfflineVault,reminders:reminders);
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xff123d32), useMaterial3: true),
        home: Scaffold(body: Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/brand/app-icon.png', width: 88, height: 88),
            const SizedBox(height: 20),
            const Text('Evolyra Life', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            if (snapshot.hasError) ...[
              const Text('Could not open your local planner. Your data was not reset.'),
              FilledButton(onPressed: () => setState(() => future = open()), child: const Text('Retry')),
            ] else const CircularProgressIndicator(),
          ],
        ))),
      );
    },
  );
}

class EvolyraApp extends StatelessWidget {
  const EvolyraApp({super.key, required this.controller,this.cloud,this.sync,this.onSwitchVault,this.onSwitchOffline,this.reminders});
  final PlannerController controller;
  final CloudConnection? cloud;
  final SyncSession? sync;
  final Future<void> Function(CloudConnection?)? onSwitchVault;
  final Future<void> Function(OfflineVault)? onSwitchOffline;
  final DeviceReminders? reminders;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final mode = controller.preferences.theme;
      final seed=switch(mode){'rose'=>const Color(0xffad6b7a),'lavender'=>const Color(0xff8470a5),'linen'||'paper'=>const Color(0xff815532),_=>const Color(0xff123d32)};
      final paper=switch(mode){'rose'=>const Color(0xfffff5f4),'lavender'=>const Color(0xfffaf6ff),'linen'||'paper'=>const Color(0xfffff9ee),_=>const Color(0xfffffcf3)};
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Evolyra Life',
        locale: Locale(controller.preferences.language),
        supportedLocales: const [Locale('en'), Locale('gu'), Locale('hi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        themeMode: mode == 'dark'||mode=='night' ? ThemeMode.dark : mode=='system'?ThemeMode.system:ThemeMode.light,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor:seed,surface:paper),
          fontFamilyFallback:const ['NotoSansGujarati','NotoSansDevanagari'],
          scaffoldBackgroundColor:const Color(0xffe7ede3),
          useMaterial3: true,
          visualDensity: VisualDensity.standard,
        ),
        darkTheme: ThemeData(fontFamilyFallback:const ['NotoSansGujarati','NotoSansDevanagari'],colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff81d5ae), brightness: Brightness.dark), useMaterial3: true),
        home: Home(controller: controller,cloud:cloud,sync:sync,onSwitchVault:onSwitchVault,onSwitchOffline:onSwitchOffline,reminders:reminders),
      );
    },
  );
}
