import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:sembast/sembast.dart';
import 'cloud_backup.dart';
import 'database.dart';
import 'backup_cipher.dart';

/// Local account namespaces never contain plaintext email addresses.
Future<String> accountStorageKey(CloudIdentity identity) async {
  final hash = await Sha256().hash(utf8.encode('evolyra-life-v1:${identity.vaultKey}'));
  return hash.bytes.map((v) => v.toRadixString(16).padLeft(2,'0')).join();
}

/// Opening an account vault never copies local-only records. Transfer by
/// the ordinary encrypted export/import flow after explicit user approval.
Future<Database> openAccountVault(CloudIdentity identity) async =>
    openLocalDatabase(accountStorageKey: await accountStorageKey(identity));


/// Opt-in access shortcut. The passphrase protects the shortcut in the app,
/// NOT the underlying OS/browser-local database. No OAuth token is stored.
class OfflineVault {
  const OfflineVault._(this.key,this.label);
  final String key,label;
}

class OfflineVaultChoice {
  const OfflineVaultChoice(this.key,this.label);
  final String key,label;
}

class OfflineVaultRegistry{
  OfflineVaultRegistry(this.db);
  final Database db;
  final _records=stringMapStoreFactory.store('offline_access');
  static bool _validKey(String key)=>RegExp(r'^[a-f0-9]{64}$').hasMatch(key);

  Future<void> enable(CloudIdentity verifiedIdentity,String label,String passphrase) async {
    final key=await accountStorageKey(verifiedIdentity);
    label=label.trim();
    if(label.isEmpty||label.length>80||!_validKey(key))throw const FormatException('Invalid offline vault label.');
    final envelope=await BackupCipher.encrypt({'kind':'local-vault-access-v1','key':key,'label':label},passphrase);
    await _records.record(key).put(db,{'label':label,'sealed':envelope});
  }
  Future<List<OfflineVaultChoice>> choices() async {
    final records=await _records.find(db);
    return records.where((r)=>_validKey(r.key)&&r.value['label'] is String&&r.value['sealed'] is String)
      .map((r)=>OfflineVaultChoice(r.key,r.value['label'] as String)).toList();
  }
  Future<OfflineVault> unlock(OfflineVaultChoice choice,String passphrase) async{
    if(!_validKey(choice.key))throw const FormatException('Invalid vault key.');
    final record=await _records.record(choice.key).get(db);
    if(record==null||record['label']!=choice.label||record['sealed'] is! String)throw const FormatException('Offline access was changed.');
    final raw=await BackupCipher.decrypt(record['sealed'] as String,passphrase);
    if(raw['kind']!='local-vault-access-v1'||raw['key']!=choice.key||raw['label']!=choice.label)throw const FormatException('Invalid access record.');
    return OfflineVault._(choice.key,choice.label);
  }
  /// Removing a shortcut does not erase any planner or cloud backup.
  Future<void> disable(CloudIdentity verifiedIdentity)async{
    await _records.record(await accountStorageKey(verifiedIdentity)).delete(db);
  }
}
