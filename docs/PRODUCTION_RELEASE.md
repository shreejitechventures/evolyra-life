# Public distribution checklist

## Current release
- Free public web edition (install via browser Home screen / install option where supported).
- Stable GitHub version 1.0.0 after CI passes; shared web ZIP and unsigned Windows x64 installer.
- Android release APK and AAB are built with target API 36. Supply an owner-controlled signing key to produce signed artifacts. The unsigned artifacts are CI outputs only, not advertised as installable packages.
- No advertising, verified online OAuth login or automatic cloud backup in this release. Backups are user-controlled encrypted files. No native iOS build yet.

## Android signing and Play distribution
1. The owner creates and securely backs up an upload keystore outside the repository, retaining its passwords; never post secrets in a chat, issue or code commit.
2. In GitHub repository Settings → Secrets and variables → Actions, supply repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. The workflow decodes the key in its temporary runner folder, uses it for the build, verifies the APK and AAB and removes the temporary key. Keep a separate copy in secure storage.
3. Run the production workflow. If release 1.0.0 already exists, signed artifacts remain available in the verified CI run; publish a new version for public APK distribution rather than overwrite a released binary.
4. In the organization's Google Play Console, create the app, set up Play App Signing, upload the signed AAB, provide the privacy-policy URL, content/data-safety declarations, age audience, screenshots, testing and other required account-specific information. Complete the physical-device/internal test before requesting production rollout.
5. Back up and restore the diary before replacing any debug APK; release signatures are not interchangeable.

## Desktop and Apple
- Windows release is unsigned; use an organization-owned signing certificate before broad installer/store distribution. Keep unsigned status visible.
- iPad/iPhone can use the web version. Native Apple distribution needs an Apple Developer account, signing and review.

## Advertising and cloud integration
Connect the publisher's legitimate ad account before adding live ads. Avoid targeted ads based on planner, health or finance records; update privacy disclosures and consent as appropriate. Do not claim revenue or ads are live until verified.
Future online login and sync must use a user-owned provider account with minimum necessary permissions, keep developer systems out of diary storage, and handle encryption, conflict resolution and recovery. Do not label local email login as OAuth.
