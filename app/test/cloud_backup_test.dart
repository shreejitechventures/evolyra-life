import 'dart:convert';
import 'package:evolyra_life/core/account_vault.dart';
import 'package:evolyra_life/core/backup_cipher.dart';
import 'package:evolyra_life/core/cloud_backup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late String envelope;
  setUpAll(() async {
    envelope = await BackupCipher.encrypt({'secret':'TEST PRIVATE TASK'},'unique cloud test password');
  });

  test('Google transport only uses appdata and uploads encrypted bytes', () async {
    final seen = <http.Request>[];
    String? name;
    final client = MockClient((req) async {
      seen.add(req);
      expect(req.headers['Authorization'], 'Bearer mock-token');
      final uri = req.url;
      if (uri.host == 'openidconnect.googleapis.com') {
        return http.Response('{"sub":"g-user","email":"a@example.test","email_verified":true}',200);
      }
      expect(uri.host,'www.googleapis.com');
      if (req.method == 'POST') {
        expect(uri.path,'/upload/drive/v3/files');
        expect(uri.queryParameters['uploadType'],'multipart');
        expect(req.body,contains('appDataFolder'));
        expect(req.body,contains(envelope));
        expect(req.body,isNot(contains('TEST PRIVATE TASK')));
        name = RegExp(r'"name":"([^"]+)"').firstMatch(req.body)!.group(1);
        return http.Response(jsonEncode({'id':'one','name':name}),200);
      }
      if (uri.queryParameters['spaces'] == 'appDataFolder') {
        return http.Response(jsonEncode({'files':[{'id':'one','name':name},{'id':'other','name':'not-a-backup.txt'}]}),200);
      }
      if (req.method == 'GET' && uri.queryParameters['alt'] == 'media') return http.Response(envelope,200);
      if (req.method == 'DELETE') return http.Response('',204);
      return http.Response('',400);
    });
    final cloud = await CloudBackupClient.open(client:client,provider:CloudProvider.googleDrive,accessToken:'mock-token');
    final key = cloud.identity.vaultKey;
    await expectLater(cloud.upload('googleDrive:wrong-user',envelope),throwsA(isA<CloudBackupError>()));
    await expectLater(cloud.upload(key,'{"title":"plaintext"}'),throwsA(isA<CloudBackupError>()));
    expect(seen.length,1);
    await cloud.upload(key,envelope);
    final files=await cloud.list(key);
    expect(files.length,1);
    expect(await cloud.download(key,files.single),envelope);
    await cloud.delete(key,files.single);
    cloud.disconnect();
    await expectLater(cloud.list(key),throwsA(isA<CloudBackupError>()));
    client.close();
  });

  test('OneDrive app folder and download link never receive the wrong authorization', () async {
    String? name;
    final client = MockClient((req) async {
      if (req.url.host == 'files.example.sharepoint.com') {
        expect(req.headers.containsKey('Authorization'),false);
        return http.Response(envelope,200);
      }
      expect(req.url.host,'graph.microsoft.com');
      expect(req.headers['Authorization'],'Bearer graph-token');
      if (req.url.path == '/v1.0/me') return http.Response('{"id":"m-user","mail":"b@example.test"}',200);
      if (req.url.path.endsWith('/special/approot')) return http.Response('{"id":"appfolder","folder":{}}',200);
      if (req.method == 'PUT') {
        expect(req.url.path,startsWith('/v1.0/me/drive/items/appfolder:/evolyra-'));
        name = req.url.path.split(':/')[1].split(':/')[0];
        expect(req.body,envelope);
        return http.Response(jsonEncode({'id':'cloudfile','name':name}),201);
      }
      if (req.url.path.endsWith('/children')) return http.Response(jsonEncode({'value':[{'id':'cloudfile','name':name,'file':{}}]}),200);
      if (req.url.path.endsWith('/cloudfile')) return http.Response(jsonEncode({'id':'cloudfile','@microsoft.graph.downloadUrl':'https://files.example.sharepoint.com/backup?temporary=private'}),200);
      return http.Response('',400);
    });
    final cloud=await CloudBackupClient.open(client:client,provider:CloudProvider.oneDrive,accessToken:'graph-token');
    final key=cloud.identity.vaultKey;
    await cloud.upload(key,envelope);
    expect(await cloud.download(key,(await cloud.list(key)).single),envelope);
    client.close();
  });

  test('local account storage keys are separate and independent of email changes', () async {
    const a=CloudIdentity(CloudProvider.googleDrive,'user-a','a@example.test');
    const b=CloudIdentity(CloudProvider.googleDrive,'user-b','a@example.test');
    const c=CloudIdentity(CloudProvider.oneDrive,'user-a','a@example.test');
    final k=await accountStorageKey(a);
    expect(k.length,64);
    expect(k,await accountStorageKey(const CloudIdentity(CloudProvider.googleDrive,'user-a','new@example.test')));
    expect(k,isNot(await accountStorageKey(b)));
    expect(k,isNot(await accountStorageKey(c)));
  });
}
