# Personal cloud sign-in setup (public client IDs only)

No Firebase/Supabase or other Shreeji Tech Ventures server is required. No provider service account, developer cloud folder, OAuth client secret, user email password, access token or refresh token belongs in this repository. The client uses only the end user's app-specific Drive/OneDrive folder.

## Google
Create a project in Google Cloud Console, enable the Drive API, configure the OAuth consent screen using the Evolyra Life brand, and register the minimum Drive app-data and OpenID/email permissions.
- Web: OAuth Web application ID; register the exact deployed site's origin and localhost origin if testing locally. Build with `--dart-define=GOOGLE_WEB_CLIENT_ID=...apps.googleusercontent.com`. Android also uses this public server/web client ID with the Google Sign-In SDK; no company backend is used.
- Android: register the actual application package and SHA-1 signing certificate fingerprints for debug and release. The app uses the Android Google Sign-In SDK. Test the release signing certificate, not only a debug build.
- iOS: create an OAuth iOS client for the actual bundle ID. Set the environment variable `GOOGLE_IOS_CLIENT_ID` before running `tools/bootstrap_platforms.py ios`, and pass the same public value as `--dart-define=GOOGLE_IOS_CLIENT_ID=...` when building. Bootstrap adds the reverse-client-ID callback URL scheme. Xcode and device signing are required.
- Windows: create a Desktop app OAuth client ID and build with `--dart-define=GOOGLE_DESKTOP_CLIENT_ID=...`. The app starts a loopback-only ephemeral HTTP callback and uses PKCE/state plus the system browser, requesting an online access token. It does not embed a client secret. Validate the configuration against Google's current desktop OAuth behavior.

## Microsoft
Register an application for personal Microsoft accounts (and organizational accounts if intended). Enable public client flows and delegated permissions `User.Read` and `Files.ReadWrite.AppFolder`; do not request full OneDrive access.
- Native Android, iOS and Windows: register the native client redirect and enable the public client/device code flow. A user opens the official Microsoft verification URL and enters the temporary code; the app does not request the user's password.
- Web: add a Single-page application redirect URI equal to the precise deployed app URL, including the repository path/trailing slash if served by GitHub Pages. The browser uses PKCE with a same-origin callback popup. Build with `--dart-define=MICROSOFT_CLIENT_ID=<application-client-id>`.
- Sign-in operations fail closed if the provider refuses consent, the wrong account is returned or required scopes are not granted.

## Build
After generating wrappers and icons, supply only the appropriate public IDs for the target platform. An unconfigured development build keeps sign-in disabled and all offline functions available. A release must test genuine accounts across physical devices, verify the provider stores ciphertext only, run the same-account and separate-account restoration checks, revoke consent and check failure behavior. Read the provider policies before public distribution.

## Reference
- https://developers.google.com/workspace/drive/api/guides/appdata
- https://developers.google.com/identity/protocols/oauth2/native-app
- https://pub.dev/packages/google_sign_in
- https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-device-code
- https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-auth-code-flow
- https://learn.microsoft.com/en-us/graph/onedrive-sharepoint-appfolder

## Separate Google Calendar authorization
Enable Calendar API in the same Google Cloud project and add `https://www.googleapis.com/auth/calendar.app.created` to the consent screen. Calendar is authorized only after an already verified Google Drive account connection, with separate in-app confirmation; the returned token identity must match. Calendar uses only app-created dedicated secondary calendars. Windows requests the calendar scope separately over the existing desktop PKCE flow. Google provider verification and physical-device/live account testing are still required.

The browser loads Google Identity Services only after the user selects Google sign-in. An explicit second click requests the token with app-folder access. Android and iOS use their individual platform plugins. Microsoft and Google account tokens remain in memory. The offline launch test fails if an external page request occurs on fresh startup or reload.
