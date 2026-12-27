import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'models.dart';
import 'snapshot.dart';

/// Deliberately limited iCalendar interchange. Imports do not expand rules or
/// guess time zones. Only summary and schedule are transferred; no private notes.
class CalendarExchange {
  static const maxBytes = 2 * 1024 * 1024;
  static const maxEvents = 1000;

  static String _escape(String value) => value.replaceAll(r'\', r'\\')
      .replaceAll('\r\n',r'\n').replaceAll('\r',r'\n').replaceAll('\n',r'\n')
      .replaceAll(',',r'\,').replaceAll(';',r'\;');

  static String _unescape(String value) => value.replaceAllMapped(
      RegExp(r'\\([nN,;\\])'), (match) => ['n','N'].contains(match[1]) ? '\n' : match[1]!);

  static String _fold(String line) {
    final pieces = <String>[];
    var current = StringBuffer();
    var bytes = 0;
    for (final rune in line.runes) {
      final character = String.fromCharCode(rune);
      final size = utf8.encode(character).length;
      if (bytes + size > 75) {
        pieces.add(current.toString());
        current = StringBuffer(' ');
        bytes = 1;
      }
      current.write(character);
      bytes += size;
    }
    pieces.add(current.toString());
    return pieces.join('\r\n');
  }

  static String _date(DateTime date) => dayKey(date).replaceAll('-','');
  static String _dateTime(DateTime date) =>
      '${_date(date)}T${date.hour.toString().padLeft(2,'0')}${date.minute.toString().padLeft(2,'0')}${date.second.toString().padLeft(2,'0')}';
  static Future<String> _hash(String value) async =>
      (await Sha256().hash(utf8.encode(value))).bytes.map((byte)=>byte.toRadixString(16).padLeft(2,'0')).join();
  static Future<String> uid(PlannerTask task) async =>
      '${await _hash('evolyra-calendar:${task.workspace.name}:${task.id}')}@evolyra.local';

  static Future<String> export(Iterable<PlannerTask> tasks,{DateTime? now}) async {
    final selected = tasks.where((t)=>!t.done).toList();
    if(selected.length > maxEvents) throw const FormatException('Too many events.');
    final lines = ['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//Evolyra Life//Calendar Exchange//EN','CALSCALE:GREGORIAN'];
    final stamp = '${_dateTime((now??DateTime.now()).toUtc())}Z';
    for(final task in selected){
      PlannerSnapshot.validateTask(task);
      final date = DateTime.parse(task.day);
      lines.addAll(['BEGIN:VEVENT','UID:${await uid(task)}','DTSTAMP:$stamp','SUMMARY:${_escape(task.title)}']);
      if(task.startMinutes<0){
        lines.addAll(['DTSTART;VALUE=DATE:${_date(date)}',
          'DTEND;VALUE=DATE:${_date(DateTime(date.year,date.month,date.day+1))}']);
      }else{
        // Use a UTC coordinate purely for wall-clock arithmetic. The emitted
        // times are floating local times, not UTC instants.
        final start=DateTime.utc(date.year,date.month,date.day,task.startMinutes~/60,task.startMinutes%60);
        final end=start.add(Duration(minutes:task.durationMinutes));
        lines.addAll(['DTSTART:${_dateTime(start)}','DTEND:${_dateTime(end)}']);
      }
      lines.add('END:VEVENT');
    }
    lines.add('END:VCALENDAR');
    final output='${lines.map(_fold).join('\r\n')}\r\n';
    if(utf8.encode(output).length>maxBytes)throw const FormatException('Calendar too large.');
    return output;
  }

  static DateTime _parseDate(String value,{required bool dateOnly,required bool utc}){
    final match=RegExp(dateOnly?r'^(\d{4})(\d{2})(\d{2})$':r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})Z?$').firstMatch(value);
    if(match==null)throw const FormatException('Invalid calendar date.');
    final y=int.parse(match[1]!),m=int.parse(match[2]!),d=int.parse(match[3]!);
    final h=dateOnly?0:int.parse(match[4]!),min=dateOnly?0:int.parse(match[5]!),s=dateOnly?0:int.parse(match[6]!);
    final parsed=DateTime.utc(y,m,d,h,min,s);
    if(parsed.year!=y||parsed.month!=m||parsed.day!=d||parsed.hour!=h||parsed.minute!=min||parsed.second!=s||y<2000||y>2100||s!=0)throw const FormatException('Unsupported calendar date.');
    return utc?parsed.toLocal():parsed;
  }

  static Future<CalendarImport> parse(String text,Workspace workspace,List<PlannerTask> existing) async {
    if(utf8.encode(text).length>maxBytes||text.contains('\u0000'))throw const FormatException('Calendar too large or invalid.');
    final lines=text.replaceAll('\r\n','\n').replaceAll('\r','\n').replaceAll(RegExp(r'\n[ \t]'),'').split('\n');
    if(lines.isEmpty||lines.first.replaceFirst('\uFEFF','').trim().toUpperCase()!='BEGIN:VCALENDAR'||lines.lastWhere((line)=>line.trim().isNotEmpty,orElse:()=> '').trim().toUpperCase()!='END:VCALENDAR')throw const FormatException('Not an iCalendar file.');
    final existingIds=existing.map((t)=>t.id).toSet();
    final knownUids=<String>{};
    for(final task in existing){if(task.workspace==workspace)knownUids.add(await uid(task));}
    final candidates=<PlannerTask>[];
    var skipped=0,duplicates=0,count=0,depth=0;
    Map<String,(String,String)>? fields;
    var invalid=false;
    for(final line in lines){
      final marker=line.toUpperCase();
      if(marker=='BEGIN:VEVENT'){
        if(fields!=null)throw const FormatException('Nested event.');
        if(++count>maxEvents)throw const FormatException('Too many events.');
        fields={};invalid=false;depth=0;continue;
      }
      if(marker=='END:VEVENT'){
        final event=fields;
        if(event==null||depth!=0)throw const FormatException('Unbalanced event.');
        fields=null;
        try{
          if(invalid||event.keys.any((k)=>['RRULE','RDATE','EXDATE','RECURRENCE-ID','DURATION'].contains(k))||
              event['STATUS']?.$2.toUpperCase()=='CANCELLED')throw const FormatException('Unsupported event.');
          final rawUid=event['UID']?.$2;
          final summary=event['SUMMARY']?.$2;
          final start=event['DTSTART'];
          if(rawUid==null||rawUid.isEmpty||rawUid.length>512||summary==null||start==null)throw const FormatException('Incomplete event.');
          final title=_unescape(summary).trim();
          final isDate=start.$1==';VALUE=DATE';
          final utc=start.$2.endsWith('Z');
          if(!isDate&&start.$1!=''&&start.$1!=';VALUE=DATE-TIME')throw const FormatException('Unsupported time zone.');
          final date=_parseDate(start.$2,dateOnly:isDate,utc:utc);
          final end=event['DTEND'];
          var duration=30;
          if(end!=null){
            if(isDate?end.$1!=';VALUE=DATE':(end.$1!=''&&end.$1!=';VALUE=DATE-TIME')||end.$2.endsWith('Z')!=utc)throw const FormatException('Unsupported end.');
            final finish=_parseDate(end.$2,dateOnly:isDate,utc:utc);
            duration=finish.difference(date).inMinutes;
            if(duration<1||duration>1440||isDate&&duration!=1440)throw const FormatException('Unsupported duration.');
          }
          final id='ics-${await _hash('${workspace.name}:$rawUid')}';
          final task=PlannerTask(id:id,workspace:workspace,title:title,day:dayKey(date),startMinutes:isDate?-1:date.hour*60+date.minute,durationMinutes:isDate?30:duration);
          PlannerSnapshot.validateTask(task);
          if(existingIds.contains(id)||knownUids.contains(rawUid)){duplicates++;continue;}
          candidates.add(task);existingIds.add(id);knownUids.add(rawUid);
        }on FormatException{skipped++;}
        continue;
      }
      if(fields==null)continue;
      if(marker.startsWith('BEGIN:')){depth++;continue;}
      if(marker.startsWith('END:')){if(--depth<0)throw const FormatException('Unbalanced component.');continue;}
      if(depth>0)continue; // Ignore alarms, attachments and extensions.
      final colon=line.indexOf(':');
      if(colon<1){if(line.trim().isNotEmpty)invalid=true;continue;}
      final name=line.substring(0,colon).toUpperCase();
      final semi=name.indexOf(';');
      final key=semi<0?name:name.substring(0,semi);
      if(!['UID','SUMMARY','DTSTART','DTEND','RRULE','RDATE','EXDATE','RECURRENCE-ID','DURATION','STATUS'].contains(key))continue;
      if(fields.containsKey(key)){invalid=true;continue;}
      fields[key]=(semi<0?'':name.substring(semi),line.substring(colon+1));
    }
    if(fields!=null)throw const FormatException('Incomplete event.');
    return CalendarImport(List.unmodifiable(candidates),skipped,duplicates);
  }
}

class CalendarImport {
  const CalendarImport(this.tasks,this.skipped,this.duplicates);
  final List<PlannerTask> tasks;
  final int skipped,duplicates;
}
