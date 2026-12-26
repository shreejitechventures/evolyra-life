import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'cloud_backup.dart';
import 'google_calendar.dart';

/// Public OAuth client registration. These IDs identify an application and
/// are not passwords or client secrets. Empty values disable the corresponding UI.
class OAuthConfiguration {
  static const googleWeb = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const googleIos = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const googleDesktop = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID');
  static const microsoft = String.fromEnvironment('MICROSOFT_CLIENT_ID');
  static bool validGoogle(String id) => RegExp(r'^[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$').hasMatch(id);
  static bool get validMicrosoft => RegExp(r'^[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}$').hasMatch(microsoft);
}

class OAuthFailure implements Exception {
  const OAuthFailure(this.message);
  final String message;
  @override String toString() => message;
}

class AuthCancellation {
  bool _cancelled = false;
  final Completer<void> _done = Completer<void>();
  bool get cancelled => _cancelled;
  Future<void> get whenCancelled => _done.future;
  void cancel() {
    if (!_cancelled) { _cancelled = true; _done.complete(); }
  }
  void check() { if (_cancelled) throw const OAuthFailure('Authorization cancelled.'); }
}

String _randomUrlSafe(int bytes) {
  final random = Random.secure();
  return base64UrlEncode(List<int>.generate(bytes, (_) => random.nextInt(256))).replaceAll('=', '');
}

class PkceRequest {
  PkceRequest._(this.verifier, this.challenge, this.state);
  final String verifier, challenge, state;
  static Future<PkceRequest> generate() async {
    final verifier = _randomUrlSafe(48);
    final hash = await Sha256().hash(ascii.encode(verifier));
    return PkceRequest._(verifier, base64UrlEncode(hash.bytes).replaceAll('=', ''), _randomUrlSafe(32));
  }
  Uri googleAuthorization(String clientId, Uri redirect,{bool calendar=false}) =>
      Uri.https('accounts.google.com','/o/oauth2/v2/auth',{
        'client_id':clientId,'redirect_uri':redirect.toString(),'response_type':'code',
        'scope':(calendar?GoogleCalendarClient.scopes:CloudBackupClient.googleScopes).join(' '),
        'state':state,'code_challenge':challenge,'code_challenge_method':'S256',
        'access_type':'online','prompt':'select_account',
      });
  Uri microsoftAuthorization(String clientId,Uri redirect) =>
      Uri.https('login.microsoftonline.com','/common/oauth2/v2.0/authorize',{
        'client_id':clientId,'redirect_uri':redirect.toString(),'response_type':'code','response_mode':'query',
        'scope':CloudBackupClient.microsoftScopes.join(' '),
        'state':state,'code_challenge':challenge,'code_challenge_method':'S256','prompt':'select_account',
      });
  String verifyCallback(Uri callback) {
    if (callback.queryParameters['state'] != state || callback.queryParameters.containsKey('error')) {
      throw const OAuthFailure('Authorization was refused or the response was invalid.');
    }
    final code=callback.queryParameters['code'];
    if(code==null||code.isEmpty||code.length>4096)throw const OAuthFailure('Missing authorization response.');
    return code;
  }
}

class DeviceAuthorization {
  DeviceAuthorization._(this._deviceCode,this.userCode,this.verificationUri,this.interval,this.expiresAt);
  final String _deviceCode, userCode;
  final Uri verificationUri;
  final Duration interval;
  final DateTime expiresAt;
}

/// No refresh token or client secret is requested or persisted. Every
/// connected session is explicitly initiated by the user.
class OAuthHttp {
  OAuthHttp(this.client,{DateTime Function()? now,Future<void> Function(Duration)? delay})
    : now=now??DateTime.now,delay=delay??Future<void>.delayed;
  final http.Client client;
  final DateTime Function() now;
  final Future<void> Function(Duration) delay;
  static const _microsoftHost='login.microsoftonline.com';

  Future<({int status,Map<String,dynamic> body})> _post(Uri endpoint,Map<String,String> fields) async {
    final request=http.Request('POST',endpoint)..followRedirects=false..bodyFields=fields;
    request.headers['Accept']='application/json';
    try{
      final response=await client.send(request).timeout(const Duration(seconds:30));
      final bytes=await response.stream.timeout(const Duration(seconds:30)).fold<List<int>>([], (buffer,chunk){
        if(buffer.length+chunk.length>128*1024)throw const OAuthFailure('Invalid provider response.');
        return buffer..addAll(chunk);
      });
      final parsed=jsonDecode(utf8.decode(bytes));
      if(parsed is! Map<String,dynamic>)throw const OAuthFailure('Invalid provider response.');
      return (status:response.statusCode,body:parsed);
    } on OAuthFailure {rethrow;}
    catch(_){throw const OAuthFailure('Authorization provider could not be reached.');}
  }

  String _accessToken(Map<String,dynamic> body,String requiredScope){
    final token=body['access_token'], kind=body['token_type'], scopes=body['scope'];
    if(token is! String||token.isEmpty||token.length>16384||kind is! String||kind.toLowerCase()!='bearer'||scopes is! String||
      !scopes.toLowerCase().split(RegExp(r'\s+')).any((s)=>s==requiredScope.toLowerCase()||s=='https://graph.microsoft.com/${requiredScope.toLowerCase()}')){
      throw const OAuthFailure('The required personal app-folder permission was not granted.');
    }
    return token;
  }

  Future<String> exchangeGoogle(String clientId,Uri redirect,PkceRequest pkce,String code,{bool calendar=false}) async{
    final response=await _post(Uri.https('oauth2.googleapis.com','/token'),{
      'client_id':clientId,'redirect_uri':redirect.toString(),'grant_type':'authorization_code',
      'code':code,'code_verifier':pkce.verifier,
    });
    if(response.status!=200)throw const OAuthFailure('Google authorization could not be completed. Check the authorized desktop client configuration.');
    return _accessToken(response.body,calendar?GoogleCalendarClient.scope:'https://www.googleapis.com/auth/drive.appdata');
  }

  Future<String> exchangeMicrosoft(String clientId,Uri redirect,PkceRequest pkce,String code) async{
    final response=await _post(Uri.https(_microsoftHost,'/common/oauth2/v2.0/token'),{
      'client_id':clientId,'redirect_uri':redirect.toString(),'grant_type':'authorization_code',
      'code':code,'code_verifier':pkce.verifier,'scope':CloudBackupClient.microsoftScopes.join(' '),
    });
    if(response.status!=200)throw const OAuthFailure('Microsoft authorization could not be completed. Check the registered SPA redirect URI.');
    return _accessToken(response.body,'Files.ReadWrite.AppFolder');
  }

  Future<DeviceAuthorization> beginMicrosoft(String clientId) async{
    final response=await _post(Uri.https(_microsoftHost,'/common/oauth2/v2.0/devicecode'),{
      'client_id':clientId,'scope':CloudBackupClient.microsoftScopes.join(' '),
    });
    final body=response.body,code=body['device_code'],user=body['user_code'],uriText=body['verification_uri'],interval=body['interval'],expires=body['expires_in'];
    if(response.status!=200||code is! String||code.isEmpty||code.length>4096||user is! String||user.isEmpty||user.length>32||
      uriText is! String||interval is! int||expires is! int||interval<1||interval>60||expires<1||expires>1800){
      throw const OAuthFailure('Microsoft device authorization is unavailable. Check the public-client registration.');
    }
    final uri=Uri.tryParse(uriText);
    if(uri==null||uri.scheme!='https'||uri.userInfo.isNotEmpty||uri.port!=443||
       !((['www.microsoft.com','microsoft.com'].contains(uri.host)&&uri.path=='/devicelogin')||(uri.host=='aka.ms'&&uri.path=='/devicelogin'))){
      throw const OAuthFailure('Unexpected Microsoft verification address.');
    }
    return DeviceAuthorization._(code,user,uri,Duration(seconds:interval),now().add(Duration(seconds:expires)));
  }

  Future<String> completeMicrosoft(String clientId,DeviceAuthorization challenge,AuthCancellation cancellation) async{
    var interval=challenge.interval;
    while(now().isBefore(challenge.expiresAt)){
      cancellation.check();
      await Future.any([delay(interval),cancellation.whenCancelled]);
      cancellation.check();
      if(!now().isBefore(challenge.expiresAt)) break;
      final response=await _post(Uri.https(_microsoftHost,'/common/oauth2/v2.0/token'),{
        'client_id':clientId,'grant_type':'urn:ietf:params:oauth:grant-type:device_code','device_code':challenge._deviceCode,
      });
      cancellation.check();
      if(response.status==200)return _accessToken(response.body,'Files.ReadWrite.AppFolder');
      switch(response.body['error']){
        case 'authorization_pending':continue;
        case 'slow_down':interval+=const Duration(seconds:5);continue;
        case 'authorization_declined':throw const OAuthFailure('Authorization declined.');
        case 'expired_token':throw const OAuthFailure('Authorization expired.');
        default:throw const OAuthFailure('Microsoft authorization could not be completed.');
      }
    }
    throw const OAuthFailure('Authorization expired. Start again.');
  }
}
