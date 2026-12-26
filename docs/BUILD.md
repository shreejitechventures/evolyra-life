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
