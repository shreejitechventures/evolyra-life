# Evolyra Life 1.1 — Activation and release gates

## 1. Personal cloud

The 1.1 candidate uses personal Microsoft/OneDrive accounts on all device types. The user chooses their own provider account; the publisher does not receive their planner records. **No cloud sign-in works with a blank public client ID.** The product uses the same registered provider application across systems so that the app-folder is consistent.

1. Open [Microsoft Entra app registrations](https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationsListBlade). The owner must have an eligible account/tenant and permission to create an app registration. Create **Evolyra Life** and select an account type that includes personal Microsoft accounts.
2. Under Authentication, add a **Single-page application** redirect URI exactly `https://evolyra-life-app.annualbard1024.chatgpt.site/oauth-callback.html`. For approved localhost tests add the exact localhost callback URL separately. Enable public client flows for the native Android and Windows device-code flow. The implementation uses the `consumers` authority (personal Microsoft accounts).
3. Add delegated Microsoft Graph permissions **User.Read** and **Files.ReadWrite.AppFolder** only (plus standard OpenID/profile/email/offline_access scopes). Do not request all Drive files, application permissions, or upload a developer/service account key. Configure publisher details and perform any provider verification needed for the selected account type.
4. Copy the **Application (client) ID** (a public UUID, NOT a secret) into `diary-app/www/cloud-config.js` in `microsoftClientId`. Do not generate or paste a client secret. Deploy the identical frontend and rebuild native packages.
5. Use the same Microsoft account on two actual devices. Sign in via the provider, create/unlock the matched local private account and enter the same separate cloud passphrase. Explicitly initialize the first cloud copy or choose a cloud version on a new device. Check that the user's app folder contains ciphertext only. Test local edits, offline resume, concurrent changes, wrong passphrase, interrupted uploads, logout, different account, and recovery with an encrypted manual backup. Confirm actual browser popup and native device-code flows.
6. User device sync occurs every minute when unlocked, connected and not editing. The user must reconnect after app restart. Tokens and cloud passphrase remain in memory and are cleared on disconnect/lock. No background sync with a closed application. Unencrypted guest diaries are never auto-uploaded. Cloud versions remain in the user's own OneDrive app-specific folder; local deletion does not delete cloud backups. Delete cloud copies separately through OneDrive/your account's storage controls. Sync is limited to 12 MB plaintext per revision; manual exports remain available for larger diaries.
7. Publish a stable version after real-provider testing. Google Drive support requires separately registered Google OAuth platform clients and implementation testing; don't substitute a personal API key. Microsoft provider docs: https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-auth-code-flow and https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-device-code.

## 2. Windows trusted publisher signing

A valid publicly trusted Windows Authenticode code-signing certificate and publisher validation are required. A self-signed certificate is not publicly trusted. Obtain a CA-issued code-signing certificate or compatible cloud signing/HSM service in the legitimate publisher's approved name. Do not pay or enroll in a certificate program without owner consent. Microsoft Artifact Signing Public Trust eligibility varies by jurisdiction; Microsoft currently does not list India as an eligible organizational location. Refer to https://learn.microsoft.com/en-us/azure/artifact-signing/quickstart.

### Recommended owner-controlled certificate/HSM
- Install the authorized vendor middleware and expose the signing certificate in Current User → Personal certificate store, with the HSM/token accessible to SignTool. Use vendor-approved access and retained custody of the signing key.
- Install .NET 8, Windows SDK SignTool, and Inno Setup 6.
- In a Windows PowerShell terminal, build the shared native host:
  `dotnet publish diary-app/windows -c Release -r win-x64 --self-contained true -o diary-app/windows/publish`
- Run the signing script with the actual public certificate thumbprint, exact subject, and the vendor RFC 3161 timestamp endpoint:
  `./tools/sign_windows.ps1 -Thumbprint '<certificate thumbprint>' -ExpectedSubject '<exact certificate subject>' -TimestampUrl '<CA timestamp URL>'`.
- Verify the signed installer and installed launcher/uninstaller with Authenticode. Script fails if trust, publisher or timestamp checks fail. Verify package contents and smoke-test install/uninstall on Windows. SmartScreen reputation is a separate Windows decision; signing does not guarantee the absence of all warnings.

### CI signing (only for legitimately exportable trusted certificates)
- If your certificate provider explicitly supports secure PFX signing on the CI runner, configure GitHub Actions secrets `WINDOWS_SIGNING_PFX_BASE64` and `WINDOWS_SIGNING_PFX_PASSWORD`; use Actions variables `WINDOWS_SIGNING_EXPECTED_SUBJECT` and `WINDOWS_SIGNING_TIMESTAMP_URL`. Never provide private key or passwords in chat, source, or public issues.
- Modern public code-signing private keys are commonly non-exportable/hardware protected. Do not bypass this by attempting to export the key or by replacing it with a self-signed PFX. Use the owner-controlled certificate-store method or approved vendor signing integration instead.
- CI without a signing certificate builds an explicitly unsigned installer. The signed script and CI gate verify trusted signatures on the actual launcher, setup and uninstaller before release. Existing production 1.0 downloads are not overwritten.

## Stable release gate
Owner-verified provider registration; same-account live cross-device sync; wrong account/password and conflict tests; verified timestamped trusted Windows signatures; Android signing/physical tests where applicable. Until those are complete, keep 1.1 as a candidate and don't promote it as a fully activated public build.
