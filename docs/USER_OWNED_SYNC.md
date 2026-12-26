# User-owned backup and synchronization — required architecture

## Hard rule

No Shreeji Tech Ventures server, Supabase project, developer-owned account database, or developer-owned storage bucket receives or stores personal planner records. Local-only mode is complete without an email or signup. Email identifies a user-selected external cloud account, not a company record. Planner content is not sent to an advertising network or analytics service. No telemetry is collected by Evolyra Life by default.

## Cloud account choices

- Google account: Drive application-specific data folder with narrowly scoped `https://www.googleapis.com/auth/drive.appdata`. Data lives inside the user's Google Drive, not Gmail message storage. Users must also have a portable backup path since uninstall/deletion can remove app data.
- Microsoft account: OneDrive dedicated app folder with delegated `Files.ReadWrite.AppFolder`; never request full-drive access.
- Any other email: encrypted portable backup file that the user can independently attach to their own email, save to their own storage, or move between devices. Do not solicit email passwords or use email as an automatic datastore.

Cloud access is directly between each client and the selected provider using platform-supported OAuth (PKCE where relevant), least privilege, secure token handling and explicit consent. Do not use developer service accounts or embed client secrets. Configure platform-specific OAuth client IDs before live testing. Provider-associated storage limits and provider policies apply.

## Backup and sync protocol

1. Generate a random backup encryption key locally or derive an authenticated-encryption key from a user-provided passphrase with a reviewed password KDF and per-backup random salt. Keep it out of cloud storage and never transmit to Evolyra.
2. Encrypt and authenticate versioned data snapshots or per-record mutation files before upload using a vetted authenticated encryption implementation. Include a format version, salt/KDF parameters, unique nonce and authenticated metadata. No homemade encryption.
3. Use stable opaque record IDs, workspace IDs, version, deletion tombstones and device IDs. Use idempotent mutations, conflict resolution and keep recovery history.
4. Cloud provider account is chosen by user. Disallow mixing identities on sign-in/out; isolate caches, never silently upload a previous user's records; verify backup identity and require approval to merge.
5. On another device, select the same provider account and unlock with the backup passphrase. Restore/merge only after validation; reject corrupted/tampered files.
6. Clearly distinguish local-only, last successful cloud backup, pending changes and failed sync. Keep offline functionality independent of provider connectivity.
7. User controls backup deletion, disconnect, portable encrypted export/import, and recovery. Losing the only passphrase may make the backup unrecoverable. No developer recovery keys.

## Advertising and AI

Only limited consented third-party ad provider technical information may be processed by the provider; no private planner context used for targeting, no developer analytics, no compulsory account. Offline sponsored material cannot be treated as ad-network impressions. AI is off by default, separate from backup and sync; external AI input requires user-selected provider and informed approval of the data being sent.

## Verification before release

Platform SDK sign-in flow, correct cloud account, no broad access, separate accounts, interrupted upload retry, concurrent synchronization, encrypted content verification, wrong-password and tamper failure, deletion propagation, offline behavior, recovery/export, consent, noncollection checks. Any unsupported or unconfigured provider is disabled with an honest status rather than simulated as working.

Official provider documentation:
- https://developers.google.com/workspace/drive/api/guides/appdata
- https://learn.microsoft.com/en-us/graph/onedrive-sharepoint-appfolder
- https://developers.google.com/identity/protocols/oauth2/native-app


## Current implementation boundary

- Encrypted portable task and planner-record snapshots, including user-owned attachments, and transactional add-only import are implemented. Conflicts cancel the import rather than silently overwrite data.
- The HTTP adapters in `app/lib/core/cloud_backup.dart` implement app-folder listing, upload, download and deletion using a provider-issued access token, with account identity lookup, per-vault membership checks, restricted HTTPS endpoints, no token persistence and no application server. Microsoft download requests to the provider's temporary download URL omit the bearer token.
- `account_vault.dart` provides isolated local database namespaces derived from the provider's stable subject ID; opening a namespace does not copy local-only records. A future sign-in UI must select that vault before any transfer. These components are intentionally **not a working sign-in/sync UI** yet.
- Cloud transport currently accepts encrypted containers up to 5 MB. Larger snapshots can be exported manually; resumable upload and concurrent/delta sync are still required.
- Before enabling any provider, configure public OAuth client IDs for the target platform, implement the supported OAuth authorization flow, and test actual user consent, token revocation, account switching, storage quotas, redirects and browser CORS. No client secrets or access tokens belong in GitHub. Tests use mocked provider responses, not real accounts.
- Android's generated manifest disables automatic app backup and defines cloud/device-transfer exclusions. Physical-device validation remains required; iOS backup exclusion must also be verified.
