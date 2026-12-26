# Encrypted backup container — implementation contract

Evolyra Life must encrypt a portable planner snapshot before transmitting it to any user-selected cloud. The cryptographic component is independent of transport, implemented in `app/lib/core/backup_cipher.dart` using the Dart cryptography package (not a custom cipher).

Version 1 container:
- AES-256-GCM authenticated encryption.
- PBKDF2-HMAC-SHA256, 600,000 iterations, random 16-byte salt, 256-bit key.
- Unique random 12-byte GCM nonce and 16-byte authentication tag.
- Fixed authenticated associated data identifying the format, version and algorithms.
- JSON envelope includes only parameters, salt, nonce, ciphertext and tag. No user identity, plaintext records or password.
- Backup import rejects invalid versions/parameters, malformed sizes, wrong passwords and authentication failures; content validation and transactional restore happen separately before changing any planner records.
- Input passphrase minimum 12 characters. Strong longer passphrases are recommended; the app does not store a recovery key. Password-derived backups can be attacked offline if a weak password is chosen. OS-protected local storage and provider sign-in require separate platform verification.

Snapshot/restore integration and direct Google Drive or OneDrive OAuth are subsequent work. This component does not collect data and makes no network requests.

References:
- https://pub.dev/documentation/cryptography/latest/
- https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html
