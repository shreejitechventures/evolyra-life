import 'oauth_client.dart';
import 'package:http/http.dart' as http;
Future<String> authorizeDesktopGoogle(String clientId,Future<bool> Function(Uri) launch,AuthCancellation cancellation,http.Client client,{bool calendar=false}) async => throw const OAuthFailure('Desktop authorization is not available on this platform.');
