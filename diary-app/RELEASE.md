# Evolyra Life 1.1.0 RC — Personal cloud and Windows signing

This release candidate retains the 15 approved planner sections and 8 covers. The stable public release remains 1.0.0 until the owner configures and verifies the live integrations.

## Personal cloud
- Personal Microsoft/OneDrive OAuth: web authorization code + PKCE, Windows and Android device-code sign-in using official Microsoft login. A separate encrypted local vault matching the account email must be created or unlocked.
- Only the provider's personal app folder (Files.ReadWrite.AppFolder) and profile (User.Read) are requested, with no company-operated diary-data server. No provider OAuth secret is embedded.
- Cloud passphrase is separate from local vault password; AES-GCM, PBKDF2-SHA256 (600,000 iterations), identity and revision-bound authentication. Encrypted snapshots include memories/photos, handwriting, goals and every planner record.
- Automatic reconciliation once per minute while unlocked, connected and not being edited. Tokens and cloud passphrase are not persisted. Reconnect after closing/locking. Concurrent edits yield distinct append-only revisions and explicit conflict choices; history is retained. Export a separate backup before resolving conflicts.
- The cloud folder and account email belong to the user; records are not emailed. The current implementation supports personal Microsoft accounts; Google and Apple cloud connections are not enabled. Actual sync is disabled until the publisher registers and supplies its public Microsoft client ID. No live provider or physical-device test is represented by the mocked automated tests.
- Cloud revision limit: 12 MB plaintext per revision. Oversize diaries can still use encrypted manual backup. No automatic deletion of revision history. Cloud capacity is limited by the user's provider quota.

## Windows signing
The signing workflow supports an organization-controlled Windows Authenticode signing certificate accessible in the Windows certificate store, signs launcher, setup and uninstaller and verifies the trusted publisher and timestamp. Without a configured trusted certificate the download is explicitly unsigned, not a production-signed installer.

Android production APK/AAB continues to require owner-managed signing secrets. The release is a **pre-release** until genuine credentials, physical device tests and provider/store verification are complete.

Setup instructions: [docs/CLOUD_AND_WINDOWS_SIGNING.md](https://github.com/shreejitechventures/evolyra-life/blob/main/docs/CLOUD_AND_WINDOWS_SIGNING.md).
