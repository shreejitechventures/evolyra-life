import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:sembast/sembast.dart';
import 'cloud_backup.dart';
import 'database.dart';

/// Local account namespaces never contain plaintext email addresses.
Future<String> accountStorageKey(CloudIdentity identity) async {
  final hash = await Sha256().hash(utf8.encode('evolyra-life-v1:${identity.vaultKey}'));
  return hash.bytes.map((v) => v.toRadixString(16).padLeft(2,'0')).join();
}

/// Opening an account vault never copies local-only records. Transfer by
/// the ordinary encrypted export/import flow after explicit user approval.
Future<Database> openAccountVault(CloudIdentity identity) async =>
    openLocalDatabase(accountStorageKey: await accountStorageKey(identity));
