// Legacy dart:html is isolated to the JS web target; the native build uses a stub.
import 'dart:async';
import 'dart:html' as html;
import 'oauth_client.dart';
import 'package:http/http.dart' as http;

/// Microsoft SPA PKCE flow. The same-origin callback is installed by the
/// platform bootstrap. The code is cleared from the callback URL immediately.
Future<String> authorizeWebMicrosoft(String clientId,AuthCancellation cancellation,http.Client client) async{
  final popup=html.window.open('about:blank','evolyra_microsoft_login','popup,width=520,height=680');
  final result=Completer<Uri>();
  StreamSubscription<html.MessageEvent>? subscription;
  try{
    final pkce=await PkceRequest.generate();
    cancellation.check();
    final current=Uri.base;
    final redirect=Uri(scheme:current.scheme,host:current.host,port:current.hasPort?current.port:null,path:current.path);
    if(redirect.scheme!='https'&&redirect.host!='localhost')throw const OAuthFailure('Microsoft sign-in requires HTTPS.');
    subscription=html.window.onMessage.listen((event){
      if(event.origin!=redirect.origin||event.data is! String||result.isCompleted)return;
      final text=event.data as String;
      if(!text.startsWith('evolyra-oauth:'))return;
      final uri=Uri.tryParse(text.substring('evolyra-oauth:'.length));
      if(uri==null||uri.origin!=redirect.origin||uri.path!=redirect.path||uri.queryParameters['state']!=pkce.state)return;
      result.complete(uri);
    });
    popup.location.href=pkce.microsoftAuthorization(clientId,redirect).toString();
    final response=await Future.any<Uri>([
      result.future,cancellation.whenCancelled.then<Uri>((_)=>throw const OAuthFailure('Authorization cancelled.')),
    ]).timeout(const Duration(minutes:4),onTimeout:()=>throw const OAuthFailure('Authorization timed out.'));
    final code=pkce.verifyCallback(response);
    cancellation.check();
    final token=await OAuthHttp(client).exchangeMicrosoft(clientId,redirect,pkce,code);
    cancellation.check();
    return token;
  }finally{await subscription?.cancel();popup.close();}
}
