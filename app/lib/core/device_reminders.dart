import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart' as fln;
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'controller.dart';
import 'reminders.dart';
import 'entry.dart';

/// No task titles, account identifiers or navigation payloads are given to
/// the OS. Serialize rescheduling to prevent an older vault overwriting a new one.
class DeviceReminders extends ChangeNotifier {
  final _plugin=fln.FlutterLocalNotificationsPlugin();
  PlannerController? _controller;
  Future<void> _queue=Future<void>.value();
  Future<void>? _ready;
  bool _closed=false;
  String? _signature;
  int _generation=0;
  int scheduled=0;
  bool failed=false;
  Timer? _timer;
  static bool get supported=>!kIsWeb&&[TargetPlatform.android,TargetPlatform.iOS,TargetPlatform.windows].contains(defaultTargetPlatform);
  Future<void> _initialize() async {
    zones.initializeTimeZones();
    final ok=await _plugin.initialize(const fln.InitializationSettings(
      android:fln.AndroidInitializationSettings('evolyra_reminder'),
      iOS:fln.DarwinInitializationSettings(requestAlertPermission:false,requestBadgePermission:false,requestSoundPermission:false),
      windows:fln.WindowsInitializationSettings(appName:'Evolyra Life',appUserModelId:'ShreejiTechVentures.EvolyraLife.Planner',guid:'41f6f0e8-c3a9-4b2c-b7b0-9a53b932da62'),
    ));
    if(ok==false)throw StateError('Notification initialization failed.');
  }

  Future<bool> requestPermission() async {
    if(!supported||_closed)return false;
    try {
      await (_ready??=_initialize());
      if(defaultTargetPlatform==TargetPlatform.android){
        return await _plugin.resolvePlatformSpecificImplementation<fln.AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission()??false;
      }
      if(defaultTargetPlatform==TargetPlatform.iOS){
        return await _plugin.resolvePlatformSpecificImplementation<fln.IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert:true,badge:false,sound:true)??false;
      }
      return true;
    } catch(_){_ready=null;return false;}
  }

  void _onChange()=>unawaited(refresh());
  void bind(PlannerController controller){
    if(!supported||identical(controller,_controller)||_closed)return;
    _controller?.removeListener(_onChange);
    _controller=controller;
    controller.addListener(_onChange);
    _timer??=Timer.periodic(const Duration(minutes:15),(_)=>_onChange());
    _signature=null;
    _onChange();
  }

  Future<void> refresh(){
    final c=_controller;
    if(!supported||_closed||c==null)return Future<void>.value();
    final enabled=c.preferences.deviceReminders;
    final lang=c.preferences.language;
    final times=enabled?upcomingReminderTimes(c.tasks,DateTime.now(),entries:[...c.entries(EntryKind.habits),...c.entries(EntryKind.countdowns)]):<DateTime>[];
    final signature=[c.store.accountKey,c.preferences.workspace,enabled,lang,...times].join('|');
    if(_signature==signature)return _queue;
    _signature=signature;
    final generation=++_generation;
    _queue=_queue.then((_)async{
      if(generation!=_generation||_closed)return;
      try{
        await (_ready??=_initialize());
        await _plugin.cancelAll();
        scheduled=0;
        final body=switch(lang){
          'gu'=>'તમારા પ્લાનરમાં રિમાઇન્ડર છે.',
          'hi'=>'आपके प्लानर में एक रिमाइंडर है।',
          _=>'You have a planner reminder.',
        };
        for(final at in times){
          if(generation!=_generation||_closed)break;
          if(!at.isAfter(DateTime.now()))continue;
          await _plugin.zonedSchedule(21000+scheduled,'Evolyra Life',body,tz.TZDateTime.from(at,tz.UTC),
            const fln.NotificationDetails(
              android:fln.AndroidNotificationDetails('evolyra_reminders','Planner reminders',
                channelDescription:'General alerts for scheduled tasks',visibility:fln.NotificationVisibility.private),
              iOS:fln.DarwinNotificationDetails(presentAlert:true,presentBadge:false,presentSound:true)),
            androidScheduleMode:fln.AndroidScheduleMode.inexactAllowWhileIdle);
          scheduled++;
        }
        failed=false;
      }catch(_){
        failed=true;
        _signature=null;
        _ready=null;
        try{await _plugin.cancelAll();}catch(_){}
        scheduled=0;
      }
      if(!_closed)notifyListeners();
    });
    return _queue;
  }
  @override void dispose(){
    _closed=true;
    _generation++;
    _timer?.cancel();
    _controller?.removeListener(_onChange);
    super.dispose();
  }
}
