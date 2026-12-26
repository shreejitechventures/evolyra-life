import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'backup_cipher.dart';

enum CloudProvider { googleDrive, oneDrive }

class CloudBackupError implements Exception {
  const CloudBackupError(this.message);
  final String message;
  @override
  String toString() => message;
}

class CloudIdentity {
  const CloudIdentity(this.provider, this.subject, this.email);
  final CloudProvider provider;
  final String subject, email;
  String get vaultKey => '${provider.name}:$subject';
}

class CloudBackupFile {
  const CloudBackupFile._(this.id,this.name,this.vaultKey);
  final String id, name, vaultKey;
}

/// Direct, least-privilege transport for encrypted backup files. Does NOT initiate
/// OAuth, store tokens or run continuously. The caller must bind the verified
/// vault identity and obtain explicit consent before each transfer.
class CloudBackupClient {
  CloudBackupClient._(this._http,this.identity,this._token);
  final http.Client _http;
  final CloudIdentity identity;
  String? _token;
  final Map<String,CloudBackupFile> _listed = {};
  static const int maxCloudBytes = 5 * 1024 * 1024;
  static const googleScopes = ['openid','email','https://www.googleapis.com/auth/drive.appdata'];
  static const microsoftScopes = ['User.Read','Files.ReadWrite.AppFolder'];
  static final _fileId = RegExp(r'^[A-Za-z0-9_!.-]{1,240}$');
  static final _filename = RegExp(r'^evolyra-(?:[0-9]+-[a-f0-9]{32}|sync-[a-f0-9]{32}-(?:root|[a-f0-9]{32}(?:_[a-f0-9]{32}){0,3}))\.evolyra$');
  static bool isSyncFile(CloudBackupFile file) => file.name.startsWith('evolyra-sync-');

  static Future<CloudBackupClient> open({
    required http.Client client, required CloudProvider provider, required String accessToken,
  }) async {
    if (accessToken.isEmpty || accessToken.contains(RegExp(r'\s'))) {
      throw const CloudBackupError('No valid authorization.');
    }
    final uri = provider == CloudProvider.googleDrive
      ? Uri.https('openidconnect.googleapis.com','/v1/userinfo')
      : Uri.https('graph.microsoft.com','/v1.0/me',{r'$select':'id,mail,userPrincipalName'});
    final info = await _request(client,'GET',uri,token:accessToken);
    final map = _json(info);
    final id = provider == CloudProvider.googleDrive ? map['sub'] : map['id'];
    final email = provider == CloudProvider.googleDrive ? map['email'] : (map['mail'] ?? map['userPrincipalName']);
    if (id is! String || id.isEmpty || email is! String || email.isEmpty ||
        (provider == CloudProvider.googleDrive && map['email_verified'] != true)) {
      throw const CloudBackupError('Unable to verify the selected account.');
    }
    return CloudBackupClient._(client,CloudIdentity(provider,id,email),accessToken);
  }

  void close() { disconnect(); _http.close(); }

  void disconnect() {
    _token = null;
    _listed.clear();
  }

  void _requireVault(String vaultKey) {
    if (_token == null || vaultKey != identity.vaultKey) {
      throw const CloudBackupError('The selected account does not match the local vault.');
    }
  }

  static Map<String,dynamic> _json(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map<String,dynamic>) return decoded;
    } catch (_) {}
    throw const CloudBackupError('Invalid cloud provider response.');
  }

  static Future<Uint8List> _request(http.Client client,String method,Uri uri,{
    String? token, Map<String,String> headers = const {}, List<int>? body, int maxBytes = maxCloudBytes,
  }) async {
    if (uri.scheme != 'https' || uri.userInfo.isNotEmpty) throw const CloudBackupError('Insecure endpoint rejected.');
    final request = http.Request(method,uri)..followRedirects = false;
    request.headers.addAll(headers);
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.bodyBytes = body;
    try {
      final response = await client.send(request).timeout(const Duration(seconds:30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.stream.listen((_) {}).cancel();
        throw CloudBackupError('Cloud request failed (${response.statusCode}).');
      }
      if ((response.contentLength ?? 0) > maxBytes) {
        await response.stream.listen((_) {}).cancel();
        throw const CloudBackupError('Cloud file exceeds the supported size.');
      }
      final builder = BytesBuilder(copy:false);
      await for (final part in response.stream.timeout(const Duration(seconds:30))) {
        if (builder.length + part.length > maxBytes) throw const CloudBackupError('Cloud file exceeds the supported size.');
        builder.add(part);
      }
      return builder.takeBytes();
    } on CloudBackupError { rethrow; }
    catch (_) { throw const CloudBackupError('Cloud connection failed. Retry or stay offline.'); }
  }

  bool get _google => identity.provider == CloudProvider.googleDrive;
  Future<Uint8List> _api(String method,Uri uri,{Map<String,String> headers = const {},List<int>? body}) async {
    final token = _token;
    if (token == null) throw const CloudBackupError('Account disconnected.');
    final host = _google ? 'www.googleapis.com' : 'graph.microsoft.com';
    if (uri.host != host || uri.scheme != 'https' || uri.port != 443) throw const CloudBackupError('Unexpected provider endpoint.');
    return _request(_http,method,uri,token:token,headers:headers,body:body);
  }
  static void _checkEnvelope(String encoded) {
    final bytes = utf8.encode(encoded);
    if (bytes.length > maxCloudBytes) throw const CloudBackupError('Cloud backups currently support up to 5 MB. Use file export for larger backups.');
    final map = _json(bytes);
    if (map['format'] != BackupCipher.format || map['version'] != BackupCipher.version ||
        map['cipher'] != 'AES-256-GCM' || map['kdf'] != 'PBKDF2-HMAC-SHA256' ||
        map['iterations'] != BackupCipher.iterations ||
        !['salt','nonce','ciphertext','mac'].every((key) => map[key] is String) ||
        map.keys.any((key) => !['format','version','cipher','kdf','iterations','salt','nonce','ciphertext','mac'].contains(key))) {
      throw const CloudBackupError('Only encrypted Evolyra backup containers are allowed.');
    }
    try {
      if (base64Decode(map['salt'] as String).length != 16 ||
          base64Decode(map['nonce'] as String).length != 12 ||
          base64Decode(map['mac'] as String).length != 16 ||
          base64Decode(map['ciphertext'] as String).isEmpty) {
        throw const FormatException('Invalid encrypted container.');
      }
    } catch (_) {
      throw const CloudBackupError('Only encrypted Evolyra backup containers are allowed.');
    }
  }
  static String _randomHex() {
    final random=Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
  }

  Future<String> _oneFolder() async {
    final map = _json(await _api('GET',Uri.https('graph.microsoft.com','/v1.0/me/drive/special/approot',{r'$select':'id,folder'})));
    final id = map['id'];
    if (id is! String || !_fileId.hasMatch(id) || map['folder'] is! Map) throw const CloudBackupError('App folder unavailable.');
    return id;
  }

  Future<List<CloudBackupFile>> list(String vaultKey) async {
    _requireVault(vaultKey);
    final results = <CloudBackupFile>[];
    String? page;
    final folder = _google ? null : await _oneFolder();
    for (var i=0;i<100;i++) {
      final Uri uri;
      if (_google) {
        uri = Uri.https('www.googleapis.com','/drive/v3/files',{
          'spaces':'appDataFolder','q':"trashed = false and name contains 'evolyra-'",
          'fields':'nextPageToken,files(id,name)','pageSize':'100',
          if (page != null) 'pageToken':page,
        });
      } else {
        uri = page == null
          ? Uri.https('graph.microsoft.com','/v1.0/me/drive/items/$folder/children',{r'$select':'id,name,file',r'$top':'100'})
          : Uri.parse(page);
        if (!uri.path.startsWith('/v1.0/me/drive/') && !uri.path.startsWith('/v1.0/drives/')) {
          throw const CloudBackupError('Unexpected pagination endpoint.');
        }
      }
      final data = _json(await _api('GET',uri));
      final items = data[_google ? 'files' : 'value'];
      if (items is! List) throw const CloudBackupError('Invalid backup list.');
      for (final item in items) {
        if (item is! Map || item['id'] is! String || !_fileId.hasMatch(item['id'] as String) || item['name'] is! String ||
            (!_google && item['file'] is! Map) || !_filename.hasMatch(item['name'] as String)) continue;
        results.add(CloudBackupFile._(item['id'] as String,item['name'] as String,identity.vaultKey));
      }
      final next = data[_google ? 'nextPageToken' : '@odata.nextLink'];
      if (next is! String || next.isEmpty) {
        _requireVault(vaultKey);
        _listed..clear()..addEntries(results.map((file) => MapEntry(file.id,file)));
        return List.unmodifiable(results..sort((a,b) => b.name.compareTo(a.name)));
      }
      page = next;
    }
    throw const CloudBackupError('Too many cloud backup pages.');
  }

  Future<CloudBackupFile> upload(String vaultKey,String encryptedEnvelope) async {
    _requireVault(vaultKey);
    _checkEnvelope(encryptedEnvelope);
    final name = 'evolyra-${DateTime.now().millisecondsSinceEpoch}-${_randomHex()}.evolyra';
    return _uploadNamed(vaultKey,encryptedEnvelope,name);
  }

  Future<CloudBackupFile> uploadRevision(String vaultKey,String encryptedEnvelope,String revision,List<String> parents) async{
    _requireVault(vaultKey);
    _checkEnvelope(encryptedEnvelope);
    final ids=parents.toSet().toList()..sort();
    if(ids.length!=parents.length||ids.length>4||ids.contains(revision))throw const CloudBackupError('Invalid revision metadata.');
    final name='evolyra-sync-$revision-${ids.isEmpty?'root':ids.join('_')}.evolyra';
    if(!_filename.hasMatch(name)||!name.startsWith('evolyra-sync-'))throw const CloudBackupError('Invalid revision name.');
    return _uploadNamed(vaultKey,encryptedEnvelope,name);
  }

  Future<CloudBackupFile> _uploadNamed(String vaultKey,String encryptedEnvelope,String name) async{
    Map<String,dynamic> data;
    if (_google) {
      final boundary = 'evolyra_${_randomHex()}';
      final metadata = jsonEncode({'name':name,'parents':['appDataFolder'],'mimeType':'application/octet-stream'});
      final body = utf8.encode('--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$metadata\r\n--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n$encryptedEnvelope\r\n--$boundary--\r\n');
      data = _json(await _api('POST',Uri.https('www.googleapis.com','/upload/drive/v3/files',{'uploadType':'multipart','fields':'id,name'}),headers:{'Content-Type':'multipart/related; boundary=$boundary'},body:body));
    } else {
      final folder = await _oneFolder();
      data = _json(await _api('PUT',Uri.https('graph.microsoft.com','/v1.0/me/drive/items/$folder:/$name:/content'),
        headers:{'Content-Type':'application/octet-stream'},body:utf8.encode(encryptedEnvelope)));
    }
    final id = data['id'];
    if (id is! String || !_fileId.hasMatch(id) || data['name'] != name) throw const CloudBackupError('Cloud upload could not be confirmed.');
    _requireVault(vaultKey);
    final file = CloudBackupFile._(id,name,vaultKey);
    _listed[id] = file;
    return file;
  }

  void _requireFile(String vaultKey,CloudBackupFile file) {
    _requireVault(vaultKey);
    if (file.vaultKey != vaultKey || !identical(_listed[file.id],file)) {
      throw const CloudBackupError('Choose a backup from the current account list.');
    }
  }

  Future<String> download(String vaultKey,CloudBackupFile file) async {
    _requireFile(vaultKey,file);
    final List<int> bytes;
    if (_google) {
      bytes = await _api('GET',Uri.https('www.googleapis.com','/drive/v3/files/${file.id}',{'alt':'media'}));
    } else {
      final data = _json(await _api('GET',Uri.https('graph.microsoft.com','/v1.0/me/drive/items/${file.id}',{r'$select':'id,@microsoft.graph.downloadUrl'})));
      final value = data['@microsoft.graph.downloadUrl'];
      if (value is! String || data['id'] != file.id) throw const CloudBackupError('Download link unavailable.');
      final uri = Uri.parse(value);
      final host = uri.host.toLowerCase();
      if (!['sharepoint.com','1drv.com','onedrive.com','storage.live.com','sharepoint-df.com'].any((suffix) => host == suffix || host.endsWith('.$suffix')) ||
          uri.port != 443) throw const CloudBackupError('Unexpected download host.');
      // Preauthorized Microsoft download URL: never attach the OAuth bearer.
      bytes = await _request(_http,'GET',uri);
    }
    _requireVault(vaultKey);
    final encoded = utf8.decode(bytes);
    _checkEnvelope(encoded);
    return encoded;
  }

  Future<void> delete(String vaultKey,CloudBackupFile file) async {
    _requireFile(vaultKey,file);
    if (isSyncFile(file)) throw const CloudBackupError('Sync history cannot be deleted individually.');
    final uri = _google
      ? Uri.https('www.googleapis.com','/drive/v3/files/${file.id}')
      : Uri.https('graph.microsoft.com','/v1.0/me/drive/items/${file.id}');
    await _api('DELETE',uri);
    _listed.remove(file.id);
  }
}
