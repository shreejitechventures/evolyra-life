# Build and test

Install a supported stable Flutter SDK with Android SDK and JDK for Android, Visual Studio C++ desktop tools for Windows, and Xcode for iOS. Install Python 3.

From repository root:
```sh
python3 tools/bootstrap_platforms.py android web
cd app
flutter pub get
dart run flutter_launcher_icons
flutter analyze --no-fatal-infos
flutter test
flutter build web --release
flutter build apk --debug
```

Windows: run `python tools/bootstrap_platforms.py windows` from the repository root, then `flutter pub get`, `dart run flutter_launcher_icons` and `flutter build windows --release` from app. For iOS use macOS/Xcode, run the same bootstrap with `ios`, generate icons, then `flutter build ios --no-codesign`; App Store/TestFlight distribution needs Apple signing and account setup. Native wrappers are generated from the official Flutter SDK without overwriting application source. CI runs these commands from a clean checkout and publishes build artifacts if successful. CI uses verified Flutter 3.50.4; analysis allows informational notices but rejects warnings/errors. The SDK flags legacy Material imports as deprecated; migration is tracked before future SDK upgrades. A reproducible release also requires a checked-in dependency lockfile and validated wrappers.

Phase 02: local task and preferences persistence, Today dashboard, three daily priorities, personal/business/student/family workspace separation, dark/light/system themes and English/Gujarati/Hindi strings. Phase 03/04 development: task recurrence, checklist subtasks, search, scheduled time and duration, in-app reminders, urgency/importance, calendar day/week/month/year/timeline and drag rescheduling. Phase 05–09 development: local goal/milestone progress, vision image records, habit logs and calendar heatmap, countdowns, focus timer with saved sessions, priority matrix, local analytics, projects and Kanban, notes and links, journal, finance summary, wellness logs, study tracker, inbox conversion, routine checklists, and client follow-ups. Encrypted portable import/export covers task and module data. Provider adapters and isolated account vault keys are implemented but live sign-in and automatic personal cloud sync are not yet enabled. Device notifications, advanced integrations, notebook/PDF and release gates remain under development. All modules require their functional and platform acceptance checks.

Phase 13 development: offline ink notebooks, annual hyperlinked printable PDF templates (English headings), and weekly/monthly task exports with non-Latin titles rendered using the Flutter text engine. PDF files are deliberately unencrypted and contain task titles/dates/times/status (not private notes); portable backups are the encrypted transfer option. Quick capture parses a limited English grammar and requires review, and monthly recurrence preserves its original day. Actual stylus hardware and PDF viewer hyperlink acceptance remain required.

Phase 12/14 development: optional user-key Gemini task suggestions with explicit prompt consent, review and undo of unchanged tasks; offline deterministic recurring task rules with run history and guarded undo; local day architect suggests priority-aware time blocks around fixed appointments and buffers. Provider API tests use mocked HTTPS responses; actual user key and model availability must be checked before release.

## Device reminders and Windows preview
Turn on Device reminders in Settings on a supported Android, iOS or Windows device. Alerts have generic text and no task payload. The active workspace in the active vault supplies the next 60 distinct instants within 30 days. Opening the app, resuming, changing planner data, or switching workspaces refreshes that schedule. On restart the initial local-only workspace replaces the previous queue. Reopen the appropriate vault for its alerts. Android requests no exact-alarm permission, so delivery may be delayed. Browser reminders appear within Today. Verify permission denial, reboot, time-zone travel, completion, cancellation and vault changes on real hardware before release.

The Windows workflow packages the x64 release folder with Inno Setup and checks a silent per-user install and uninstall in a temporary directory. The preview installer is unsigned. The test checks installed files and removal, without a physical desktop interaction test. No signing credentials are checked in.

## Web offline packaging
Use Linux with fonts-noto-core installed. Run python3 tools/offline_web.py after flutter build web --release from the repository root with the build in app/build/web. Serve the whole output directory over HTTPS or a localhost HTTP server. Wait for the first successful service worker installation before testing offline reload. Browser cache clearing or eviction can remove offline availability. Test with python3 tools/test_offline_web.py on a machine with Playwright and Google Chrome. The test blocks off-origin page requests and checks both a mobile launch and a desktop reload without a network. The worker caches only versioned application files from its directory. Query strings, auth responses and planner data are excluded.


## 0.2 diary release candidate
See [DIARY_RELEASE.md](DIARY_RELEASE.md). The main branch CI packages the tested Android debug APK, Windows installer and offline web ZIP into an explicitly marked prerelease. The approved HTML prototype is design-only; use the Flutter web build for the shared vault format.
