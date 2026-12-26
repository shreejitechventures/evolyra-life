import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:evolyra_life/core/oauth_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main(){
  test('PKCE uses SHA256, state and app-folder-only scope',()async{
    final pkce=await PkceRequest.generate();
    expect(pkce.verifier.length,inInclusiveRange(43,128));
    final hash=await Sha256().hash(ascii.encode(pkce.verifier));
    expect(pkce.challenge,base64UrlEncode(hash.bytes).replaceAll('=',''));
    final url=pkce.googleAuthorization('test.apps.googleusercontent.com',Uri.parse('http://127.0.0.1:12345/callback'));
    expect(url.queryParameters['code_challenge_method'],'S256');
    expect(url.queryParameters['scope'],contains('drive.appdata'));
    expect(url.queryParameters, isNot(contains('client_secret')));
    expect(()=>pkce.verifyCallback(Uri.parse('http://localhost/callback?code=code&state=incorrect')),throwsA(isA<OAuthFailure>()));
    expect(pkce.verifyCallback(Uri.parse('http://localhost/callback?code=code&state=${pkce.state}')),'code');
  });
  test('Microsoft device code polls only official endpoints and requires app-folder access',()async{
    int polls=0;var clock=DateTime.utc(2027);
    final client=MockClient((req)async{
      expect(req.url.host,'login.microsoftonline.com');
      expect(req.bodyFields.containsKey('client_secret'),false);
      if(req.url.path.endsWith('/devicecode')){
        expect(req.bodyFields['scope'],'User.Read Files.ReadWrite.AppFolder');
        return http.Response(jsonEncode({'device_code':'mock-device-code','user_code':'F00-BAR','verification_uri':'https://microsoft.com/devicelogin','interval':5,'expires_in':900}),200);
      }
      expect(req.bodyFields['device_code'],'mock-device-code');
      if(polls++==0)return http.Response('{"error":"authorization_pending"}',400);
      return http.Response('{"access_token":"mock-token","token_type":"Bearer","scope":"User.Read Files.ReadWrite.AppFolder"}',200);
    });
    final api=OAuthHttp(client,now:()=>clock,delay:(d)async{clock=clock.add(d);});
    final challenge=await api.beginMicrosoft('public-client');
    expect(challenge.userCode,'F00-BAR');
    expect(await api.completeMicrosoft('public-client',challenge,AuthCancellation()),'mock-token');
    final cancel=AuthCancellation()..cancel();
    await expectLater(api.completeMicrosoft('public-client',challenge,cancel),throwsA(isA<OAuthFailure>()));
    client.close();
  });
  test('Invalid provider verification URL is rejected',()async{
    final client=MockClient((_)async=>http.Response('{"device_code":"x","user_code":"y","verification_uri":"https://not-microsoft.example/devicelogin","interval":5,"expires_in":300}',200));
    await expectLater(OAuthHttp(client).beginMicrosoft('public-client'),throwsA(isA<OAuthFailure>()));
    client.close();
  });
}
