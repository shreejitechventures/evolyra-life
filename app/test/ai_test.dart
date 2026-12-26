import 'dart:convert';
import 'package:evolyra_life/core/gemini_tasks.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main(){
  test('Gemini key stays in header, response is validated and only reviewed drafts returned',()async{
    var invalid=false;
    final client=MockClient((req)async{
      expect(req.url.host,'generativelanguage.googleapis.com');
      expect(req.url.toString(),isNot(contains('user-key')));
      expect(req.headers['x-goog-api-key'],'user-key');
      if(req.method=='GET')return http.Response('{"models":[{"name":"models/gemini-test","supportedGenerationMethods":["generateContent"]},{"name":"models/non-gemini-test","supportedGenerationMethods":["generateContent"]}]}',200);
      expect(req.body,contains('Plan a reading session'));
      final task={'title':'Read','date':invalid?'2027-02-31':'2027-01-02','startMinutes':600,'durationMinutes':30,'priority':'normal'};
      return http.Response(jsonEncode({'candidates':[{'finishReason':'STOP','content':{'parts':[{'text':jsonEncode({'tasks':[task]})}]}}]}),200);
    });
    final ai=GeminiTaskAssistant(client,'user-key');
    expect(await ai.listModels(),['models/gemini-test']);
    final tasks=await ai.suggest('models/gemini-test','Plan a reading session',DateTime(2027),Workspace.student);
    expect(tasks.single.title,'Read');expect(tasks.single.workspace,Workspace.student);
    invalid=true;
    await expectLater(ai.suggest('models/gemini-test','Plan a reading session',DateTime(2027),Workspace.student),throwsA(isA<AiRequestError>()));
    client.close();
  });
}
