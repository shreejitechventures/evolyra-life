# Evolyra Life

**Plan. Progress. Evolve.** — A free local-first personal and business diary by **Shreeji Tech Ventures**.

[Open Evolyra Life](https://evolyra-life-app.annualbard1024.chatgpt.site) · [Downloads](https://github.com/shreejitechventures/evolyra-life/releases) · [Privacy policy](https://evolyra-life-app.annualbard1024.chatgpt.site/privacy.html) · [Support](https://github.com/shreejitechventures/evolyra-life/issues)

## Production release 1.0.0

One approved diary interface, eight original covers and fifteen sections: Today, Week, Month, Year, Habits, Mood, Goals, Finance, Health, Meals, Grocery, Lists, Memories, Notes and Settings. The same frontend powers Android phones and tablets, Windows desktop, web and iPad browsers.

- Free core planner and no feature paywalls.
- Local offline diaries and optional password-encrypted local accounts (email is a local label).
- Encrypted portable backups, personal cloud storage by file picker or manual upload, local deletion and restore. Automatic cloud synchronization and verified online account login are not available.
- No advertising, remote AI, analytics SDK or developer-operated diary-data server in 1.0.0.

[Release notes](diary-app/RELEASE.md) · [Production distribution checklist](docs/PRODUCTION_RELEASE.md)

## 1.1 cloud and signing candidate

The candidate prepares OneDrive OAuth, encrypted append-only multi-device synchronization and a trusted Windows publisher signing workflow. Live cloud registration and a trusted certificate remain owner activation gates. [Activation guide](docs/CLOUD_AND_WINDOWS_SIGNING.md). Stable 1.0 public release remains in place.

## Build from source

The current approved frontend is `diary-app/www`; the native Android and Windows hosts package these exact assets. For local browser testing, run `python -m http.server 8080 --directory diary-app/www` and open http://localhost:8080. Use HTTPS for public hosting. CI tests the interface at phone, tablet and desktop sizes and builds native packages.

The earlier Flutter app in `app/` is separate and is retained for existing users; its backup format is incompatible with the current diary.

## Project status and rights

Free to use. Copyright © 2026 Shreeji Tech Ventures. No additional source redistribution license is granted by this README; bundled third-party materials carry their own licenses.
