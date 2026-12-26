import '../core/oauth_client.dart';
Future<void> prepareGoogle() async=>throw const OAuthFailure('Browser sign-in unavailable.');
Future<String> requestGoogle(List<String> scopes,AuthCancellation cancellation) async=>throw const OAuthFailure('Browser sign-in unavailable.');
