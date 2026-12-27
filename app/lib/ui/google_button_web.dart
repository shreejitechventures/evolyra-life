import 'dart:async';
import 'dart:html' as html;
import 'dart:js_interop';
import '../core/oauth_client.dart';

// Importing this file causes no browser fetch. Only a deliberate Google
// sign-in selection inserts the Identity Services script.
@JS('google.accounts.oauth2.initTokenClient')
external _TokenClient _initialize(JSObject options);
extension type _TokenClient(JSObject _) implements JSObject {
  external void requestAccessToken();
}
extension type _Response(JSObject _) implements JSObject {
  @JS('access_token')
  external JSString? get token;
  external JSString? get scope;
}
bool _ready=false;
Future<void> prepareGoogle() async {
  if(_ready)return;
  if(Uri.base.scheme!='https'&&Uri.base.host!='localhost')throw const OAuthFailure('Secure origin required.');
  final script=html.ScriptElement()..src='https://accounts.google.com/gsi/client'..async=true;
  final done=Completer<void>();
  final success=script.onLoad.listen((_){if(!done.isCompleted)done.complete();});
  final failure=script.onError.listen((_){if(!done.isCompleted)done.completeError(const OAuthFailure('Could not load Google sign-in.'));});
  try{
    html.document.head!.append(script);
    await done.future.timeout(const Duration(seconds:25));
    _ready=true;
  }finally{
    await success.cancel();await failure.cancel();
    if(!_ready)script.remove();
  }
}

Future<String> requestGoogle(List<String> scopes,AuthCancellation cancellation) async {
  if(!_ready)throw const OAuthFailure('Select Google sign-in first.');
  cancellation.check();
  final result=Completer<String>();
  void fail(){
    if(!result.isCompleted)result.completeError(const OAuthFailure('Google authorization unavailable.'));
  }
  final options=<String,Object>{
    'client_id':OAuthConfiguration.googleWeb,'scope':scopes.join(' '),
    'include_granted_scopes':false,'prompt':'select_account',
  }.jsify()! as JSObject;
  final tokenOptions=_Options(options);
  tokenOptions.callback=((_Response response){
    if(result.isCompleted||cancellation.cancelled)return;
    final token=response.token?.toDart,granted=response.scope?.toDart.split(' ')??<String>[];
    if(token==null||token.isEmpty||!granted.contains(scopes.last)){fail();return;}
    result.complete(token);
  }).toJS;
  tokenOptions.errorCallback=((JSAny? _) {fail();}).toJS;
  _initialize(options).requestAccessToken();
  return Future.any([result.future,cancellation.whenCancelled.then<String>((_)=>throw const OAuthFailure('Cancelled.'))])
      .timeout(const Duration(minutes:4));
}

extension type _Options(JSObject _) implements JSObject {
  external set callback(JSFunction value);
  @JS('error_callback')
  external set errorCallback(JSFunction value);
}
