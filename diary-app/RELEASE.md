# Evolyra Life 0.4.0 – Diary selection and private accounts (release candidate)

One shared diary interface runs on Android phones/tablets, Windows PC, web and iPad browser. The approved 15 planner sections are unchanged. New opening screen:
- Choose one of eight original diary covers before opening the planner.
- Continue offline, or create/sign in to a local email-labelled diary account.
- Local account passwords derive a 256-bit AES-GCM key using PBKDF2-SHA256 (600,000 iterations), with a random salt and fresh IV for each write. Only ciphertext, salt, nonce, version and the email-labelled storage key are persisted. No password, email or planner information is uploaded to Shreeji Tech Ventures. The email is **not** verified online and the account is local to this device; Internet OAuth, password reset and automatic cloud synchronization are not implemented. Keep your own password and backup.
- Multiple local accounts are isolated. Lock/switch from Settings or the unlocked account start screen. Existing 0.3.0 offline diary remains unchanged and can optionally be copied to a new encrypted account; the original offline copy remains, so do not treat it as encrypted.
- Encrypted .evdiary/.evdemo backup and restore are available before entering the planner and in Settings. Sign in first to back up or restore an account rather than the offline diary. Android and Windows use the system save dialog; choose a cloud folder if your Google Drive, OneDrive or other storage provider is available there. Web downloads a file for manual upload. On a second device, create a local account and restore the encrypted backup. No automatic provider connection.
- All prior planner tools and empty/sample mode are preserved. The prior Flutter 0.2.0 edition remains separate; its .evolyra backups are incompatible.
- Test APK only; back up before replacing the previous Android test installation. Debug signing keys may differ between CI builds. If Android rejects an update, keep the old app until you have made and verified a backup; then reinstall and restore. Windows requires Microsoft Edge WebView2 Runtime. Native iPad/iPhone build and physical-device testing remain pending. No live advertising.

Run the web edition via an HTTP server on localhost or a secure HTTPS host, not a file:// URL.
