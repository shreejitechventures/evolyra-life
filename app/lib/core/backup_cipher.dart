import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// Portable encrypted container. No cloud SDK, network calls or developer-held key.
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BackupCipher {
  static const format = 'evolyra-life-backup';
  static const version = 1;
  static const iterations = 600000;
  static const maxPayloadBytes = 16 * 1024 * 1024;
  static const _maxEnvelopeLength = 24 * 1024 * 1024;
  static final _cipher = AesGcm.with256bits();
  static final _kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);
  static final _aad = utf8.encode('$format|$version|AES-256-GCM|PBKDF2-HMAC-SHA256|$iterations');

  static void _checkPassphrase(String passphrase) {
    if (passphrase.length < 12 || passphrase.length > 1024) {
      throw const BackupException('Use a passphrase of 12–1024 characters.');
    }
  }

  static List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }

  static Future<String> encrypt(Map<String, Object?> payload, String passphrase) async {
    _checkPassphrase(passphrase);
    final bytes = utf8.encode(jsonEncode(payload));
    if (bytes.length > maxPayloadBytes) throw const BackupException('Backup exceeds the supported size.');
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final key = await _kdf.deriveKeyFromPassword(password: passphrase, nonce: salt);
    final box = await _cipher.encrypt(bytes, secretKey: key, nonce: nonce, aad: _aad);
    return jsonEncode({
      'format': format, 'version': version, 'cipher': 'AES-256-GCM',
      'kdf': 'PBKDF2-HMAC-SHA256', 'iterations': iterations,
      'salt': base64Encode(salt), 'nonce': base64Encode(box.nonce),
      'ciphertext': base64Encode(box.cipherText), 'mac': base64Encode(box.mac.bytes),
    });
  }

  static List<int> _decode(Map<String, Object?> envelope, String field, {int? length}) {
    final value = envelope[field];
    if (value is! String) throw const BackupException('Malformed backup.');
    final bytes = base64Decode(value);
    if (length != null && bytes.length != length) throw const BackupException('Malformed backup.');
    return bytes;
  }

  static Future<Map<String, Object?>> decrypt(String encrypted, String passphrase) async {
    _checkPassphrase(passphrase);
    if (encrypted.length > _maxEnvelopeLength) throw const BackupException('Backup exceeds the supported size.');
    try {
      final parsed = jsonDecode(encrypted);
      if (parsed is! Map) throw const BackupException('Malformed backup.');
      final envelope = Map<String,Object?>.from(parsed);
      if (envelope['format'] != format || envelope['version'] != version ||
          envelope['cipher'] != 'AES-256-GCM' || envelope['kdf'] != 'PBKDF2-HMAC-SHA256' ||
          envelope['iterations'] != iterations) {
        throw const BackupException('Unsupported or invalid backup format.');
      }
      final salt = _decode(envelope, 'salt', length: 16);
      final nonce = _decode(envelope, 'nonce', length: 12);
      final mac = _decode(envelope, 'mac', length: 16);
      final ciphertext = _decode(envelope, 'ciphertext');
      if (ciphertext.isEmpty || ciphertext.length > maxPayloadBytes) throw const BackupException('Malformed backup.');
      final key = await _kdf.deriveKeyFromPassword(password: passphrase, nonce: salt);
      final bytes = await _cipher.decrypt(SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)), secretKey: key, aad: _aad);
      final payload = jsonDecode(utf8.decode(bytes));
      if (payload is! Map) throw const BackupException('Invalid backup contents.');
      return Map<String,Object?>.from(payload);
    } on BackupException {
      rethrow;
    } catch (_) {
      // Do not expose plaintext, the passphrase, provider details, or auth-oracle errors.
      throw const BackupException('Unable to unlock backup. Check the passphrase and file.');
    }
  }
}
