import 'dart:math';
import 'models.dart';

/// Conservative English phrase parser. Unknown text stays in the title;
/// no task is saved until the editor is reviewed and confirmed.
PlannerTask parseQuickCapture(String input, DateTime now, Workspace workspace) {
  var title=input.trim();
  if(title.isEmpty||title.length>300)throw const FormatException('Enter a task.');
  final today=DateTime(now.year,now.month,now.day);
  var date=today, explicitDate=false;
  var recurrence=Recurrence.none;
  var monthlyDay=0, start=-1, duration=30;
  var priority=Priority.normal;
  bool urgent=false, important=false;
  RegExp pattern(String text)=>RegExp(text,caseSensitive:false);
  void cut(Match match) {title=(title.substring(0,match.start)+' '+title.substring(match.end)).trim();}
  final numeric=pattern(r'\b(20\d{2}|2100)-\d{2}-\d{2}\b').firstMatch(title);
  if(numeric!=null){
    final raw=numeric.group(0)!;
    final parsed=DateTime.tryParse(raw);
    if(parsed!=null&&dayKey(parsed)==raw){date=parsed;explicitDate=true;cut(numeric);}
  }
  if(!explicitDate){
    final relative=pattern(r'\b(today|tomorrow)\b').firstMatch(title);
    if(relative!=null){date=DateTime(today.year,today.month,today.day+(relative.group(0)!.toLowerCase()=='tomorrow'?1:0));explicitDate=true;cut(relative);}
  }
  if(!explicitDate){
    final weekdays=['monday','tuesday','wednesday','thursday','friday','saturday','sunday'];
    final next=pattern(r'\bnext\s+(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b').firstMatch(title);
    if(next!=null){
      final target=weekdays.indexOf(next.group(1)!.toLowerCase())+1;
      var diff=(target-today.weekday+7)%7;
      if(diff==0)diff=7;
      date=DateTime(today.year,today.month,today.day+diff);explicitDate=true;cut(next);
    }
  }
  final monthly=pattern(r'\bevery\s+(\d{1,2})(?:st|nd|rd|th)\b').firstMatch(title);
  if(monthly!=null){
    final n=int.parse(monthly.group(1)!);
    if(n>=1&&n<=31&&!explicitDate){
      monthlyDay=n;recurrence=Recurrence.monthly;
      DateTime inMonth(int year,int month)=>DateTime(year,month,min(n,DateTime(year,month+1,0).day));
      date=inMonth(today.year,today.month);
      if(date.isBefore(today))date=inMonth(today.year,today.month+1);
      cut(monthly);
    }
  }
  if(recurrence==Recurrence.none){
    final repeat=pattern(r'\b(every\s+(?:day|weekday|week|month)|daily|weekly|monthly|weekdays)\b').firstMatch(title);
    if(repeat!=null){
      recurrence=switch(repeat.group(0)!.toLowerCase().replaceAll(RegExp(r'\s+'),' ')){
        'every day'||'daily'=>Recurrence.daily,
        'every weekday'||'weekdays'=>Recurrence.weekdays,
        'every week'||'weekly'=>Recurrence.weekly,
        _=>Recurrence.monthly,
      };
      if(recurrence==Recurrence.monthly)monthlyDay=date.day;
      if(recurrence==Recurrence.weekdays&&!explicitDate){
        while(date.weekday>DateTime.friday){date=DateTime(date.year,date.month,date.day+1);}
      }
      cut(repeat);
    }
  }
  final clock=pattern(r'\bat\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b').firstMatch(title);
  if(clock!=null){
    final h=int.parse(clock.group(1)!),m=int.tryParse(clock.group(2)??'')??0;
    final period=clock.group(3)?.toLowerCase();
    if(m<=59&&((period==null&&h<=23)||(period!=null&&h>=1&&h<=12))){
      start=(period==null?h:h%12+(period=='pm'?12:0))*60+m;
      cut(clock);
    }
  }
  final length=pattern(r'\bfor\s+(\d{1,3})\s*(?:min(?:utes?)?|m)\b').firstMatch(title);
  if(length!=null){final n=int.parse(length.group(1)!);if(n>=5&&n<=180){duration=n;cut(length);}}
  final top=pattern(r'(?:^|\s)!top\b').firstMatch(title);
  if(top!=null){priority=Priority.top;cut(top);}
  final high=pattern(r'(?:^|\s)!high\b').firstMatch(title);
  if(high!=null){if(priority==Priority.normal)priority=Priority.high;cut(high);}
  final urgentTag=pattern(r'(?:^|\s)!urgent\b').firstMatch(title);if(urgentTag!=null){urgent=true;cut(urgentTag);}
  final importantTag=pattern(r'(?:^|\s)!important\b').firstMatch(title);if(importantTag!=null){important=true;cut(importantTag);}
  title=title.replaceAll(RegExp(r'\s+'),' ').trim();
  if(title.isEmpty||title.length>160)throw const FormatException('Enter a task title of up to 160 characters.');
  return PlannerTask(id:newId(),workspace:workspace,title:title,day:dayKey(date),startMinutes:start,durationMinutes:duration,
    recurrence:recurrence,monthlyDay:monthlyDay,priority:priority,urgent:urgent,important:important);
}
