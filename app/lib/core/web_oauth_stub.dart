import 'oauth_client.dart';
import 'package:http/http.dart' as http;
Future<String> authorizeWebMicrosoft(String clientId,AuthCancellation cancellation,http.Client client) async => throw const OAuthFailure('Browser authorization unavailable.');
