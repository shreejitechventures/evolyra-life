# Evolyra Life 1.0.0 — Public release

**Free personal and business diary by Shreeji Tech Ventures.** The approved design, eight cover choices, and 15 planner sections are retained across phones, tablets, desktop and web.

- Daily/weekly/monthly/yearly planning, goals, mood pixels, habits, health logs, meals, grocery lists, important dates, budget/savings, memories with photo captions, and handwritten notes.
- Guest offline mode, email-labelled password-encrypted local accounts, lock/switch, and encrypted backup/restore. No online identity verification, password reset or automatic cloud sync.
- Local account deletion, clear privacy and support information, and protection against concurrent tabs overwriting newer diary data.
- Planner data stays on the device. Guest storage is not app-encrypted; private accounts use AES-GCM with PBKDF2-SHA256. Export encrypted backups to your own storage before uninstalling or clearing data.
- Public web app: https://evolyra-life-app.annualbard1024.chatgpt.site
- Privacy policy: https://evolyra-life-app.annualbard1024.chatgpt.site/privacy.html
- Support: https://github.com/shreejitechventures/evolyra-life/issues (never share sensitive records on public issues).

## Platform and distribution notes

Web (including installable PWA on compatible browsers) and Windows x64 share the same frontend. Windows installer is **unsigned** and needs Microsoft Edge WebView2 Runtime. Android production builds target API 36; APK/AAB are signed only when owner-managed signing secrets are supplied, and unsigned files are not distributed as installable release assets. Native iOS/iPadOS and Play/Microsoft Store listings are not yet published. Advertising is not activated. The prior Flutter edition in the repository has a different data format; keep its backup separately. Upgrade from test Android snapshots only after verifying your encrypted backup (debug and release signatures differ).

Verify downloads using SHA256SUMS.txt. Automated testing verifies shared assets and diary workflows; it is not a substitute for physical-device store testing.
