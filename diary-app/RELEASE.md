# Evolyra Life 1.2.0 RC — Google Drive, OneDrive, Windows portable and Store packaging

The 15 approved planner sections and 8 covers remain unchanged. The 1.0 stable public web app remains online while this candidate is validated. The original project source is now licensed under Apache-2.0.

## Cloud providers
- Google Drive: web token authorization in a dedicated Google sign-in popup; Windows desktop system-browser OAuth with loopback PKCE; Android Google Play services authorization. Verified Google email is checked using the provider's userinfo endpoint.
- Microsoft OneDrive: web PKCE and native device-code authorization.
- Each uses the same encrypted revision engine, an app-specific folder and matching local private diary. No company-operated diary-data server. A separate cloud passphrase is required. Only one provider is active for a diary at a time; an explicit confirmed switch retains old cloud copies.
- Automatic sync while unlocked, connected and not editing, with immutable encrypted revisions and conflict review. No background sync when closed. Google web/Android short-lived tokens require reconnection; desktop refresh tokens, if issued, remain in memory. Per-revision limit 12 MB plaintext.
- The publisher still needs to register the appropriate public OAuth client IDs in the cloud consoles; blank IDs leave cloud buttons disabled. Simulated provider tests are not live account or physical-device tests.

## Windows free distribution options
- Portable Windows x64 ZIP (extract all files; no installer needed). It is unsigned unless a trusted signing provider signs it, so Windows may still warn or block execution.
- MSIX Store packaging and artifact verification. A QA-only unsigned MSIX is produced until exact Partner Center package identity values are configured. Microsoft Store signs the approved package after certification; no CA certificate purchase is required for this route. MSIX QA output is a CI artifact, not a public installable package.
- SignPath Foundation application and gated workflow for an approved signed portable archive. No Foundation signature or approval is claimed yet. The Windows launcher and DLL are verified for publisher and timestamp after signing.
- Existing optional owner certificate workflow and unsigned installer remain. Windows requires Edge WebView2 Runtime. Android store and native Apple distribution remain pending.

[Activation guide](https://github.com/shreejitechventures/evolyra-life/blob/main/docs/CLOUD_AND_WINDOWS_SIGNING.md) · [Feedback](https://github.com/shreejitechventures/evolyra-life/issues/new/choose)
