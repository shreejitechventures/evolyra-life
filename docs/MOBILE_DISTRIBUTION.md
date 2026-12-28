# Evolyra Life: temporary mobile distribution

Shreeji Tech Ventures develops AI, blockchain and cross-platform applications.

## Android phones and tablets
- Public evaluation edition: https://github.com/shreejitechventures/evolyra-life/releases/tag/v1.2.0-android-preview.1
- The native preview carries the same current diary features and shared assets as the 1.2 candidate. Real Google Drive / OneDrive accounts cannot be connected until owner OAuth registration is complete.
- The preview package ID ends in `.preview`, and the launcher name is Evolyra Life Preview. It is a non-debuggable, signed APK with a temporary, single-release signing certificate. It is not the production app and cannot receive an in-place update from Google Play.
- Use the encrypted backup export feature before switching, updating, or uninstalling. Keep the backup passphrase safely. Install the future store app and restore your backup; verify all records and memories before removing the preview.
- Android may require permission for the browser or file manager to install an APK from outside Google Play. Only use the official repository link and verify the SHA-256 checksum when possible. Do not disable Play Protect. If the device refuses installation, use the web edition instead.
- The temporary signing key is intentionally not retained; do not promise in-place preview updates. A later preview needs a distinct package ID or uninstall/restore with a verified backup.
- When Google Play is live, replace direct-preview links with the verified store listing and remove the preview APK from the GitHub release. Preserve the source and instructions for safe migration; already installed copies cannot be remotely revoked.

## iPhone and iPad
Open https://evolyra-life-app.annualbard1024.chatgpt.site in Safari, tap Share and Add to Home Screen (enable Open as Web App if shown). The installable web app offers the shared diary UI. Core features work offline after the first successful load. iOS does not allow arbitrary public direct IPA installation in all regions. Native App Store release or TestFlight requires an Apple Developer account and Apple's distribution workflow. Do not provide an unsigned IPA as an installable product.

## Directory and metadata
Repository About describes the product first and credits Shreeji Tech Ventures (AI, blockchain and application development). Use the official live web app as repository Website. See LAUNCH_2027.md for launch topics and feedback.
