import 'package:evolyra_life/core/account_vault.dart';
import 'package:evolyra_life/core/cloud_backup.dart';
import 'package:evolyra_life/core/backup_cipher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main(){
  test('opt-in shortcuts isolate accounts, reject wrong passphrase and never store emails or tokens',()async{
    final db=await newDatabaseFactoryMemory().openDatabase('offline-access');
    try{
      final registry=OfflineVaultRegistry(db);
      const a=CloudIdentity(CloudProvider.googleDrive,'account-a','private-a@example.com');
      const b=CloudIdentity(CloudProvider.oneDrive,'account-b','private-b@example.com');
      expect(await registry.choices(),isEmpty);
      await registry.enable(a,'Personal device','my private passphrase A');
      await registry.enable(b,'Second vault','my private passphrase B');
      final choices=await registry.choices();
      expect(choices.length,2);
      final one=choices.singleWhere((c)=>c.label=='Personal device');
      final two=choices.singleWhere((c)=>c.label=='Second vault');
      expect(one.key,isNot(two.key));
      expect((await registry.unlock(one,'my private passphrase A')).key,await accountStorageKey(a));
      await expectLater(registry.unlock(one,'my private passphrase B'),throwsA(isA<BackupException>()));
      final raw=(await stringMapStoreFactory.store('offline_access').find(db)).map((r)=>r.value.toString()).join();
      expect(raw,isNot(contains('private-a@example.com')));
      expect(raw,isNot(contains('private-b@example.com')));
      expect(raw,isNot(contains('my private passphrase')));
      await registry.disable(a);
      expect((await registry.choices()).single.key,two.key);
      await expectLater(registry.unlock(one,'my private passphrase A'),throwsFormatException);
    }finally{await db.close();}
  });
}
