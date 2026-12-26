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


## Current implementation and release gate

- The development branch now includes optional provider authorization, direct app-folder transport, per-account isolated local vault selection, encrypted portable exports/imports, encrypted revision-based synchronization, three-way merging with explicit conflict review, and optional foreground automatic synchronization every two minutes. A disconnect stops sync, removes the in-memory token/passphrase and returns to the independent local-only database. There is no developer backend.
- Cloud revision payloads authenticate the stable account-vault hash, revision identifiers, parents and the snapshot. Filenames contain opaque IDs and ancestry hints, not planner contents. Each relevant revision's encrypted metadata is validated before merge. Revisions are append-only to preserve concurrent writes. Identical changes are idempotent; delete versus concurrent edit is a conflict, not an implicit overwrite. Local sync application and checkpoint advancement share a transaction and abort if local records changed while syncing.
- Manual backups are distinct from sync history. Individual history revisions are not deletable from the app because removing parents would break other devices. A user can delete the provider app folder directly, after exporting a portable recovery backup and disconnecting devices. Reset/recovery and compaction must receive additional acceptance testing.
- Current upload size cap is 5 MB per encrypted cloud object; larger snapshots can still use the portable encrypted export. Foreground sync is not a background daemon, and the passphrase is not retained on restart. An account vault can be selected through verified sign-in or a previously enabled local offline access shortcut after restart; local-only mode remains offline without an account.
- This source is **not proof of live provider authorization**. Google and Microsoft public client IDs, Android registered SHA fingerprints, web authorized origins/redirects, iOS URL schemes, and OAuth provider verification are release setup requirements. Empty configuration disables the corresponding sign-in option. Real provider consent/revocation, browser CORS, mobile/tablet devices, Windows loopback, interruption and multi-device contention require end-to-end acceptance. No fake tokens or user passwords are solicited.
- Android auto-backup is disabled and cloud/device-transfer exclusions are generated. OS behavior and iOS backup exclusion are release validation tasks.

See [OAuth setup](OAUTH_SETUP.md) for platform-specific configuration.

## Optional offline access after restart
After a verified provider sign-in, the user may enable an offline shortcut in Settings, choosing a local nickname and separate 12+ character passphrase. The shortcut is kept in a device-local registry only; it holds an opaque hashed account namespace and an authenticated encrypted access record. No email, provider token, or passphrase is stored in this registry (unless the user voluntarily types an email as nickname). The app starts in local-only mode; unlock a saved shortcut to reopen that exact account's existing local database without network. No sync occurs until the user reconnects a verified account. Reconnecting the same account reuses its active controller rather than closing and reopening the same database. Selecting another account opens a separate vault, never merging automatically. Removing a shortcut disables that offline opening path but does not erase records or remote backups. The app shortcut is **not encryption at rest**; device/OS/browser protection is still needed. Use only on trusted personal devices. An online verified login can reset the shortcut; it cannot recover a lost cloud backup encryption passphrase.

Settings includes a local record erase action, restricted to the active vault across its four workspaces. The user must pause synchronization, export any wanted changes, and type DELETE to confirm. A transaction checks for intervening edits before clearing records and the merge checkpoint. This prevents an intentional device cleanup from being treated as deletions to publish. Preferences and the optional access shortcut are separate. Cloud records may be restored during a later sync. Removing local data is a logical deletion, with no guarantee of forensic erasure.
