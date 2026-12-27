import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../core/cloud_backup.dart';
import '../core/google_calendar.dart';
import '../core/oauth_client.dart';
import '../core/desktop_oauth_stub.dart'
  if (dart.library.io) '../core/desktop_oauth_io.dart' as desktop;
import '../core/web_oauth_stub.dart'
  if (dart.library.html) '../core/web_oauth.dart' as web;
import 'google_button_stub.dart'
  if (dart.library.html) 'google_button_web.dart' as google_button;
import 'strings.dart';

class CloudConnection {
  CloudConnection(this.transport,{this.providerSignOut,this.authorizeCalendar});
  final CloudBackupClient transport;
  final Future<void> Function()? providerSignOut;
  final Future<String> Function(AuthCancellation)? authorizeCalendar;
  CloudIdentity get identity=>transport.identity;
  Future<void> disconnect() async {
    transport.close();
    try { await providerSignOut?.call(); } catch (_) { /* Local session is already cleared. */ }
  }
}

class CloudConnectScreen extends StatefulWidget {
  const CloudConnectScreen({super.key,required this.t});
  final Words t;
  @override State<CloudConnectScreen> createState()=>_CloudConnectScreenState();
}

class _CloudConnectScreenState extends State<CloudConnectScreen>{
  static Future<void>? _googleInitialization;
  bool busy=false, googleReady=false;
  GoogleSignInUserData? googleUser;
  DeviceAuthorization? challenge;
  AuthCancellation? cancellation;
  Words get t=>widget.t;
  bool get desktopPlatform=>!kIsWeb&&defaultTargetPlatform==TargetPlatform.windows;
  bool get sdkPlatform=>kIsWeb||defaultTargetPlatform==TargetPlatform.android||defaultTargetPlatform==TargetPlatform.iOS;
  bool get googleConfigured=>desktopPlatform
    ? OAuthConfiguration.validGoogle(OAuthConfiguration.googleDesktop)
    : sdkPlatform&&(defaultTargetPlatform==TargetPlatform.iOS&&!kIsWeb
      ? OAuthConfiguration.validGoogle(OAuthConfiguration.googleIos)
      : OAuthConfiguration.validGoogle(OAuthConfiguration.googleWeb));

  @override void dispose(){
    cancellation?.cancel();
    super.dispose();
  }

  void notice(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
  Future<bool> launch(Uri uri)=>launchUrl(uri,mode:LaunchMode.externalApplication);
  Future<void> _run(Future<void> Function(AuthCancellation) action) async {
    if(busy)return;
    final cancel=AuthCancellation();cancellation=cancel;
    setState(()=>busy=true);
    try{await action(cancel);}
    on OAuthFailure {notice(t('cloudAuthError'));}
    on CloudBackupError {notice(t('cloudAuthError'));}
    catch(_){notice(t('cloudAuthError'));}
    finally{if(mounted)setState((){busy=false;challenge=null;});cancellation=null;}
  }

  Future<void> _finish(String token, CloudProvider provider,http.Client client,AuthCancellation cancel,{GoogleSignInUserData? expected}) async{
    final transport=await CloudBackupClient.open(client:client,provider:provider,accessToken:token);
    if(expected!=null&&transport.identity.subject!=expected.id){
      transport.close();throw const OAuthFailure('The provider returned a different account.');
    }
    cancel.check();
    if(!mounted){transport.close();return;}
    final agreed=await showDialog<bool>(context:context,barrierDismissible:false,builder:(dialog)=>AlertDialog(
      title:Text(t('cloudConfirmAccount')),
      content:Text('${transport.identity.email}\n\n${t('cloudVaultInfo')}'),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog,false),child:Text(t('cancel'))),FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:Text(t('cloudOpenVault')))],
    ));
    if(agreed!=true||!mounted||cancel.cancelled){
      transport.close();
      if(expected!=null){try{await GoogleSignInPlatform.instance.signOut(const SignOutParams());}catch(_){}}
      return;
    }
    Future<String> calendarAuthorization(AuthCancellation c) async{
      if(kIsWeb)return google_button.requestGoogle(GoogleCalendarClient.scopes,c);
      if(expected!=null){
        final token=await _nativeToken(expected,GoogleCalendarClient.scopes);
        c.check();return token;
      }
      final authClient=http.Client();
      try{return await desktop.authorizeDesktopGoogle(OAuthConfiguration.googleDesktop,
        (uri)=>launchUrl(uri,mode:LaunchMode.externalApplication),c,authClient,calendar:true);}
      finally{authClient.close();}
    }
    Navigator.pop(context,CloudConnection(transport,providerSignOut:expected==null?null:()=>GoogleSignInPlatform.instance.signOut(const SignOutParams()),
      authorizeCalendar:provider==CloudProvider.googleDrive?calendarAuthorization:null));
  }

  static Future<String> _nativeToken(GoogleSignInUserData user,List<String> scopes) async {
    final response=await GoogleSignInPlatform.instance.clientAuthorizationTokensForScopes(
      ClientAuthorizationTokensForScopesParameters(request:AuthorizationRequestDetails(
        scopes:scopes,userId:user.id,email:user.email,promptIfUnauthorized:true)));
    if(response==null)throw const OAuthFailure('Authorization declined.');
    return response.accessToken;
  }
  Future<void> startGoogle() async {
    if(kIsWeb){
      await _run((cancel)async{
        if(!googleReady){
          await google_button.prepareGoogle();
          cancel.check();
          if(mounted)setState(()=>googleReady=true);
          return;
        }
        final token=await google_button.requestGoogle(CloudBackupClient.googleScopes,cancel);
        cancel.check();
        final client=http.Client();
        try{await _finish(token,CloudProvider.googleDrive,client,cancel);}
        catch(_){client.close();rethrow;}
      });
      return;
    }
    if(desktopPlatform){
      await _run((cancel)async{
        final client=http.Client();bool transferred=false;
        try{
          final token=await desktop.authorizeDesktopGoogle(OAuthConfiguration.googleDesktop,launch,cancel,client);
          await _finish(token,CloudProvider.googleDrive,client,cancel);
          transferred=true;
        }finally{if(!transferred)client.close();}
      });
      return;
    }
    await _run((cancel)async{
      final sdk=GoogleSignInPlatform.instance;
      _googleInitialization??=sdk.init(InitParameters(
        clientId:defaultTargetPlatform==TargetPlatform.iOS?OAuthConfiguration.googleIos:null,
        serverClientId:defaultTargetPlatform==TargetPlatform.android?OAuthConfiguration.googleWeb:null,
      ));
      try{await _googleInitialization;}catch(_){_googleInitialization=null;rethrow;}
      cancel.check();
      final auth=await sdk.authenticate(const AuthenticateParameters(scopeHint:CloudBackupClient.googleScopes));
      if(mounted&&!cancel.cancelled)setState(()=>googleUser=auth.user);
    });
  }
  Future<void> authorizeGoogle() async {
    final account=googleUser;
    if(account==null)return;
    await _run((cancel)async{
      final client=http.Client();bool transferred=false;
      try{
        final token=await _nativeToken(account,CloudBackupClient.googleScopes);
        cancel.check();
        await _finish(token,CloudProvider.googleDrive,client,cancel,expected:account);
        transferred=true;
      }finally{if(!transferred)client.close();}
    });
  }
  Future<void> startMicrosoft() async {
    await _run((cancel)async{
      final client=http.Client();bool transferred=false;
      try{
        final String token;
        if(kIsWeb){
          token=await web.authorizeWebMicrosoft(OAuthConfiguration.microsoft,cancel,client);
        }else{
          final api=OAuthHttp(client);
          final request=await api.beginMicrosoft(OAuthConfiguration.microsoft);
          cancel.check();
          if(mounted)setState(()=>challenge=request);
          token=await api.completeMicrosoft(OAuthConfiguration.microsoft,request,cancel);
        }
        cancel.check();
        await _finish(token,CloudProvider.oneDrive,client,cancel);
        transferred=true;
      }finally{if(!transferred)client.close();}
    });
  }

  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(t('cloudConnect'))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text(t('cloudConsent'),style:Theme.of(context).textTheme.bodyLarge),const SizedBox(height:16),
      Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Google Drive',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),
        if(!googleConfigured)Text(t('cloudNotConfigured'))
        else if(googleUser!=null)...[
          Text(googleUser!.email),const SizedBox(height:8),
          FilledButton(onPressed:busy?null:authorizeGoogle,child:Text(t('cloudGrant'))),
          TextButton(onPressed:busy?null:()async{try{await GoogleSignInPlatform.instance.signOut(const SignOutParams());if(mounted)setState(()=>googleUser=null);}catch(_){notice(t('cloudAuthError'));}},child:Text(t('cloudChangeAccount')))
        ]else if(kIsWeb&&googleReady)FilledButton(onPressed:busy?null:startGoogle,child:Text(t('cloudGrant')))
        else FilledButton.icon(onPressed:busy?null:startGoogle,icon:const Icon(Icons.login),label:Text(t('cloudSignIn'))),
      ]))),
      const SizedBox(height:12),
      Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Microsoft OneDrive',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),
        if(!OAuthConfiguration.validMicrosoft)Text(t('cloudNotConfigured'))
        else if(challenge!=null)...[
          Text(t('cloudDeviceCodeInfo')),const SizedBox(height:8),
          SelectableText(challenge!.userCode,style:Theme.of(context).textTheme.headlineMedium),
          Wrap(spacing:8,children:[
            OutlinedButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:challenge!.userCode)),icon:const Icon(Icons.copy),label:Text(t('copy'))),
            FilledButton(onPressed:()async{if(!await launch(challenge!.verificationUri))notice(t('cloudAuthError'));},child:Text(t('cloudOpenBrowser'))),
          ]),
        ]else FilledButton.icon(onPressed:busy?null:startMicrosoft,icon:const Icon(Icons.login),label:Text(t('cloudSignIn'))),
      ]))),
      if(busy)...[const SizedBox(height:12),const LinearProgressIndicator(),const SizedBox(height:8),Text(t('cloudWaiting')),
        TextButton(onPressed:()=>cancellation?.cancel(),child:Text(t('cancel')))],
    ]))));
}
