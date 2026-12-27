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

## Portable planner snapshot (schema 3)
- The settings interface exports all tasks and planner records in all local workspaces, encrypted before any file picker writes bytes. No identity, passphrase, access token or developer-held key is embedded.
- Import validates schema, dates, record sizes, IDs, workspace and top-priority limits before a transactional add-only import. Existing record IDs with identical content are skipped; existing IDs with different content or invalid merged data abort the import. Neither overwrite nor deletion is implicit.
- Preferences remain device-local. Schema 2 contains task and planner entries including vision attachments, goals, journal, habits, projects, finance and focus records. Schema 1 task-only snapshots are accepted for backward compatibility.
- Transfer the .evolyra file manually using the user's chosen folder or personal Drive/OneDrive, then import on the destination installation. This is not automatic synchronization.
- Local database storage is not encrypted by this container. Use OS device protection. Loss of the passphrase means the encrypted file cannot be recovered through Evolyra.
- Direct Google Drive or OneDrive OAuth, per-account authorization, conflict-aware continuous sync and provider end-to-end acceptance remain subsequent work. The portable backup does not collect data and makes no network requests.

References:
- https://pub.dev/documentation/cryptography/latest/
- https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html

Schema 3 adds up to four optional distinct `additionalReminders` minute offsets alongside the original `reminderMinutes` for a total of five. Schema 1 and 2 imports remain supported; older builds may reject schema 3 and must be updated before sharing backups. Notification preferences are device-local and excluded from snapshots.
Habit and countdown records may include an optional alertMinute field in the range 0–1439. Without this field the alert is disabled.
