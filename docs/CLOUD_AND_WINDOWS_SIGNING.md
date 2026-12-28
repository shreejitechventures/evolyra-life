# Activate Google Drive, OneDrive and Windows distribution

The same encrypted revision protocol works with the user's own Google Drive or OneDrive, one selected provider at a time. The 1.2 candidate remains disabled for actual cloud connections until public client IDs are configured and real accounts are tested. No private user diary database or backend is operated by Shreeji Tech Ventures.

## Google Drive setup (Google login)

1. Open [Google Cloud Console](https://console.cloud.google.com/). Create a new project named Evolyra Life. Enable the [Google Drive API](https://console.cloud.google.com/apis/library/drive.googleapis.com).
2. Open [Google Auth Platform](https://console.cloud.google.com/auth/overview), configure branding, audience (External for public Gmail users), data access, homepage and privacy-policy URL. Use the verified publisher/contact information required by Google. Add test users while the OAuth app is in testing mode. Request only `openid`, `https://www.googleapis.com/auth/userinfo.email`, and `https://www.googleapis.com/auth/drive.appdata` (not broad Drive access).
3. Under Clients create **Web application** OAuth client. Authorized JavaScript origin: `https://evolyra-life-app.annualbard1024.chatgpt.site` (no trailing slash). For localhost testing separately add the exact local origin and port. The Google Identity Services token popup does not use the Microsoft redirect URI. Enter its public client ID into `googleWebClientId`.
4. Create **Desktop app** OAuth client in the same Google project. Enter its public ID into `googleDesktopClientId`. Windows launches the system browser and listens only on a random loopback port; uses state and PKCE. The documented client-secret-free public-client exchange is used; verify it on the registered desktop app. Do not share confidential web OAuth secrets. If Google requires a different desktop registration or an installed-app credential for that registration, do not enable it until the required flow is verified.
5. Create **Android** OAuth client in the same project, using package `com.shreejitechventures.evolyralife.diary` and the SHA-1 fingerprint of the signing certificate on the actual installed release. If distributed through Google Play use the Play app-signing certificate fingerprint. Register separate test/signing fingerprints when appropriate. Enter the client ID in `googleAndroidClientId`; Android Google Play services authorization uses the registered package/fingerprint. On Android devices without Google Play services use the browser app.
6. Copy the four public IDs (three Google plus Microsoft if configured) into `diary-app/www/cloud-config.js`. Do not commit or share OAuth client secrets, access tokens, refresh tokens, cloud passphrases, or API keys. Rebuild native packages and increment web cache version to activate changed IDs.
7. Complete Google's required publishing/verification, then test the same signed-in account and passphrase on two physical devices. Check ciphertext, offline/reconnect, wrong passphrase/identity, and conflict resolution. Google appDataFolder is hidden from normal Drive UI; it belongs to the user and can be deleted under Google Drive's manage-apps controls.

Google docs: https://developers.google.com/identity/oauth2/web/guides/use-token-model · https://developers.google.com/identity/protocols/oauth2/native-app · https://developer.android.com/identity/authorization · https://developers.google.com/workspace/drive/api/guides/appdata.

## Microsoft Application (client) ID (OneDrive)

1. Open [Microsoft Entra App registrations](https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationsListBlade). Sign in with the publisher's eligible Entra account/tenant. Choose **New registration**, name **Evolyra Life**, and an account type that includes personal Microsoft accounts.
2. In Overview copy **Application (client) ID** (UUID). Tenant ID is not needed. Under Authentication → Add a platform → Single-page application add exact URL `https://evolyra-life-app.annualbard1024.chatgpt.site/oauth-callback.html`. Enable public client flows for native device-code login. Add separate local redirect for tests as needed.
3. API permissions → Microsoft Graph → Delegated permissions: `User.Read` and `Files.ReadWrite.AppFolder`. Standard OpenID/profile/email/offline_access scopes are requested. Do not use application permissions or Files.ReadWrite.All.
4. Set `microsoftClientId` in the config. No client secret. Verify live sign-in/restore on actual devices before stable rollout.
5. Connect to the matching local account. Cloud passphrase is independent of local password. New-device restore and switching providers require confirmation. Sync runs while unlocked and connected; closing or locking requires reconnecting. Previous cloud revisions remain in personal account storage. Delete the app-specific folder separately if desired.

Provider docs: https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-auth-code-flow · https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-device-code.

## Windows: no purchase of a certificate needed for Microsoft Store MSIX

1. Open [Microsoft Store developer onboarding](https://storedeveloper.microsoft.com/) and complete publisher registration/identity checks in Partner Center. Check eligibility or account-specific registration charges before enrolling.
2. Reserve the app name **Evolyra Life**. In Partner Center product identity, copy exact Package/Identity/Name, Package/Identity/Publisher and PublisherDisplayName. Use repository Settings → Secrets and variables → Actions → Variables: `WINDOWS_STORE_PACKAGE_NAME`, `WINDOWS_STORE_PUBLISHER`, `WINDOWS_STORE_PUBLISHER_DISPLAY_NAME`.
3. Run production CI. Download the `diary-msix-store-preparation` artifact with the **Store-submission-unsigned.msix** package. Without those identity values CI produces **Store-QA-unsigned.msix** only; do not submit the QA placeholder. The package declares desktop full trust for the Win32 host and internet access for optional cloud connections. Explain them during certification. WebView2 Runtime is required.
4. Submit the actual MSIX with the listing, free pricing, screenshots, privacy URL, age rating, content disclosures and testing information. Microsoft Store applies its trusted signature after certification. The direct GitHub unsigned EXE/MSIX is not made trusted by this process. Store install/upgrade may use separate local storage; export a verified encrypted backup first.

Official signing options: https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options.

## Free open-source signing (SignPath Foundation)

Original project source is licensed under Apache-2.0. Apply at https://signpath.org/apply.html with the public repository, release history, privacy URL, accurate adoption information and contact details. The Foundation evaluates OSS eligibility, dependencies, reputation and signed-artifact policies; approval is not automatic. Third-party fonts and platform libraries retain their license terms, including WebView2 Redistributable and Google Play services. Do not claim that the project is Foundation-signed until approval and verification. Foundation may require removal or changes to dependencies/packaging. The signer, if approved, will be SignPath Foundation, not a certificate issued to Shreeji Tech Ventures.

Once approved:
- Configure the trusted GitHub build source, project, approvers and release policy in SignPath. Start with `signpath/portable-artifact.xml`, signing only original launcher and DLL within portable ZIP. Follow Foundation review requirements, enable MFA, and document authorized approvers. Get approval of artifact configuration before running.
- Add organization ID, project slug, signing policy slug and exact signer subject as GitHub Actions variables `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`, `SIGNPATH_SIGNING_POLICY_SLUG`, `SIGNPATH_EXPECTED_SUBJECT`. Add `SIGNPATH_API_TOKEN` as a GitHub Actions secret, not chat or source. Set `SIGNPATH_ENABLED=true` only after Foundation approval. Run manual `Windows portable SignPath signing` workflow on main. It verifies actual trust, timestamp, publisher, and unchanged non-signed files. Review the output and checksums before publishing as a signed portable release. It does not claim that the Inno installer or embedded uninstaller is signed.
- If a signed installer is desired using an independently held trusted certificate, the prior `tools/sign_windows.ps1` supports launcher, setup and uninstaller from a compatible owner-controlled certificate store/HSM. Use approved CA/vendor process; never bypass hardware protection or use a self-signed cert as public trust.

SignPath conditions: https://signpath.org/terms ; build integration: https://docs.signpath.io/trusted-build-systems/github.

## Immediate Windows options

The public PWA is usable from Edge/Chrome and can be installed via "Install app" without a downloaded EXE. The portable ZIP is extract-and-run but unsigned until a signing service approves and signs it; Windows or enterprise policies may warn/block. Do not instruct users to disable security. The Microsoft Store route does not require a separate code-signing certificate purchase. Keep stable 1.0 online while the new candidate is verified.
