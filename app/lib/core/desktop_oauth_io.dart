import 'dart:async';
import 'dart:io';
import 'oauth_client.dart';
import 'package:http/http.dart' as http;

/// Installed desktop app OAuth: use a loopback-only ephemeral HTTP listener
/// and PKCE. No client secret or external callback server.
Future<String> authorizeDesktopGoogle(String clientId,Future<bool> Function(Uri) launch,AuthCancellation cancellation,http.Client client,{bool calendar=false}) async{
  if(!OAuthConfiguration.validGoogle(clientId))throw const OAuthFailure('Google desktop client ID not configured.');
  final pkce=await PkceRequest.generate();
  cancellation.check();
  final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
  final redirect=Uri.http('127.0.0.1:${server.port}','/callback');
  final result=Completer<String>();
  final subscription=server.listen((request) async{
    final response=request.response;
    response.headers.set('Cache-Control','no-store');
    response.headers.contentType=ContentType.text;
    try{
      if(request.method!='GET'||request.uri.path!='/callback'||request.uri.queryParameters['state']!=pkce.state){
        response.statusCode=400;
        response.write('Invalid authorization response.');
        return;
      }
      final code=pkce.verifyCallback(request.uri);
      response.write('Authorization received. Return to Evolyra Life.');
      await response.close();
      if(!result.isCompleted)result.complete(code);
    }on OAuthFailure catch(error){
      response.statusCode=400;response.write('Authorization was not completed.');
      if(!result.isCompleted)result.completeError(error);
    }catch(_){
      if(!result.isCompleted)result.completeError(const OAuthFailure('Invalid authorization response.'));
    }finally{await response.close();}
  },onError:(_){if(!result.isCompleted)result.completeError(const OAuthFailure('Unable to receive authorization.'));});
  try{
    final auth=pkce.googleAuthorization(clientId,redirect,calendar:calendar);
    if(!await launch(auth))throw const OAuthFailure('Unable to open the system browser.');
    final code=await Future.any<String>([
      result.future,
      cancellation.whenCancelled.then<String>((_)=>throw const OAuthFailure('Authorization cancelled.')),
    ]).timeout(const Duration(minutes:4),onTimeout:()=>throw const OAuthFailure('Authorization timed out.'));
    cancellation.check();
    final token=await OAuthHttp(client).exchangeGoogle(clientId,redirect,pkce,code,calendar:calendar);
    cancellation.check();
    return token;
  }finally{await subscription.cancel();await server.close(force:true);}
}
