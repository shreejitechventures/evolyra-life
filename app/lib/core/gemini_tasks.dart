import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'snapshot.dart';

class AiRequestError implements Exception {
  const AiRequestError(this.message);
  final String message;
  @override String toString()=>message;
}

/// No service account, developer key, history, uploaded file or planner DB is
/// used. The caller explicitly sends only the reviewed prompt and current date
/// to the user's own Gemini API project.
class GeminiTaskAssistant {
  GeminiTaskAssistant(this.client,this._key){
    if(_key.isEmpty||_key.length>256||_key.contains(RegExp(r'\s')))throw const AiRequestError('Enter a valid user API key.');
  }
  final http.Client client;
  final String _key;
  static const _host='generativelanguage.googleapis.com';
  static final _model=RegExp(r'^models/gemini-[A-Za-z0-9._-]{1,100}$');

  Future<Map<String,dynamic>> _request(String method,String path,{Map<String,String>? query,Map<String,Object?>? data}) async{
    final request=http.Request(method,Uri.https(_host,path,query))..followRedirects=false;
    request.headers.addAll({'x-goog-api-key':_key,'Accept':'application/json'});
    if(data!=null){request.headers['Content-Type']='application/json';request.body=jsonEncode(data);}
    try{
      final response=await client.send(request).timeout(const Duration(seconds:75));
      if(response.statusCode!=200){
        await response.stream.listen((_){}).cancel();
        throw AiRequestError('Provider request failed (${response.statusCode}). Check key, quota or model.');
      }
      final bytes=await response.stream.timeout(const Duration(seconds:75)).fold<List<int>>([], (buffer,chunk){
        if(buffer.length+chunk.length>1024*1024)throw const AiRequestError('Provider response too large.');
        return buffer..addAll(chunk);
      });
      final decoded=jsonDecode(utf8.decode(bytes));
      if(decoded is! Map<String,dynamic>)throw const AiRequestError('Unexpected provider response.');
      return decoded;
    }on AiRequestError{rethrow;}catch(_){throw const AiRequestError('Unable to contact the selected provider.');}
  }

  Future<List<String>> listModels() async{
    final models=<String>{};
    String? next;
    for(var page=0;page<5;page++){
      final payload=await _request('GET','/v1beta/models',query:{'pageSize':'100',if(next!=null)'pageToken':next});
      for(final item in (payload['models'] as List? ?? const [])){
        if(item is Map&&item['name'] is String&&_model.hasMatch(item['name'] as String)&&
           item['supportedGenerationMethods'] is List&&(item['supportedGenerationMethods'] as List).contains('generateContent')){
          models.add(item['name'] as String);
        }
      }
      next=payload['nextPageToken'] as String?;
      if(next==null||next.isEmpty)break;
    }
    return models.toList()..sort();
  }

  Future<List<PlannerTask>> suggest(String model,String prompt,DateTime today,Workspace workspace)async{
    if(!_model.hasMatch(model)||prompt.trim().isEmpty||prompt.length>4000)throw const AiRequestError('Select a model and enter a prompt of up to 4000 characters.');
    final result=await _request('POST','/v1beta/$model:generateContent',data:{
      'systemInstruction':{'parts':[{'text':'You are a task planning helper, not an autonomous agent. Suggest at most 10 tasks, based only on the text provided. Today is ${dayKey(today)}. Return a JSON object with "tasks", an array of objects with title (1-160 characters), date (YYYY-MM-DD), startMinutes (-1 if no time, otherwise 0-1439), durationMinutes (5-180), and priority ("normal" or "high"). Never include other actions, code, commands, financial, medical, or legal advice. If no actionable tasks, return {"tasks":[]}. The user must review each proposed task.'}]},
      'contents':[{'role':'user','parts':[{'text':prompt}]}],
      'generationConfig':{'candidateCount':1,'maxOutputTokens':2048,'responseMimeType':'application/json'},
    });
    try{
      final candidates=result['candidates'];
      if(candidates is! List||candidates.isEmpty)throw const FormatException('No suggestions.');
      final candidate=candidates.first as Map;
      if(candidate['finishReason']!=null&&candidate['finishReason']!='STOP')throw const FormatException('Incomplete suggestions.');
      final content=candidate['content'] as Map;
      final parts=content['parts'] as List;
      final text=parts.whereType<Map>().where((part)=>part['thought']!=true&&part['text'] is String).map((part)=>part['text'] as String).join();
      final json=jsonDecode(text);
      if(json is! Map||json['tasks'] is! List||(json['tasks'] as List).length>10)throw const FormatException('Invalid suggestion.');
      final tasks=<PlannerTask>[];
      for(final raw in json['tasks'] as List){
        if(raw is! Map||raw.keys.any((key)=>!['title','date','startMinutes','durationMinutes','priority'].contains(key))||
           raw['title'] is! String||raw['date'] is! String||raw['startMinutes'] is! int||raw['durationMinutes'] is! int||
           !['normal','high'].contains(raw['priority'])||(raw['durationMinutes'] as int)<5||(raw['durationMinutes'] as int)>180)throw const FormatException('Invalid task.');
        final task=PlannerTask(id:newId(),workspace:workspace,title:(raw['title'] as String).trim(),day:raw['date'] as String,
          startMinutes:raw['startMinutes'] as int,durationMinutes:raw['durationMinutes'] as int,priority:raw['priority']=='high'?Priority.high:Priority.normal);
        PlannerSnapshot.validateTask(task);
        tasks.add(task);
      }
      return tasks;
    }catch(_){throw const AiRequestError('The model did not return complete, valid task suggestions. Nothing was saved.');}
  }
}
