import 'dart:convert';
import 'package:evolyra_life/core/backup_cipher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('encrypted backup round-trips and rejects wrong passwords and tampering', () async {
    const passphrase = 'correct-lantern-journey-2027';
    final payload = <String,Object?>{'schema': 1, 'tasks': [{'title':'Private task'}], 'notes':'Only mine'};
    final first = await BackupCipher.encrypt(payload,passphrase);
    final second = await BackupCipher.encrypt(payload,passphrase);
    expect(first, isNot(contains('Private task')));
    expect(first, isNot(second));
    expect(await BackupCipher.decrypt(first,passphrase), equals(payload));
    await expectLater(BackupCipher.decrypt(first,'incorrect-lantern-journey-2027'), throwsA(isA<BackupException>()));
    final envelope = jsonDecode(first) as Map<String,dynamic>;
    final bytes = base64Decode(envelope['ciphertext'] as String);
    bytes[0] ^= 1;
    envelope['ciphertext'] = base64Encode(bytes);
    await expectLater(BackupCipher.decrypt(jsonEncode(envelope),passphrase), throwsA(isA<BackupException>()));
    envelope['iterations'] = 1;
    await expectLater(BackupCipher.decrypt(jsonEncode(envelope),passphrase), throwsA(isA<BackupException>()));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('malformed, unrecognized and weak password inputs rejected', () async {
    await expectLater(BackupCipher.encrypt({'value':'x'},'weak'), throwsA(isA<BackupException>()));
    await expectLater(BackupCipher.decrypt('{"format":"not-evolyra"}','some-long-passphrase'), throwsA(isA<BackupException>()));
  });
}
