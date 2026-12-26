# Build and test

Install a supported stable Flutter SDK with Android SDK and JDK for Android, Visual Studio C++ desktop tools for Windows, and Xcode for iOS. Install Python 3.

From repository root:
```sh
python3 tools/bootstrap_platforms.py android web
cd app
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build web --release
flutter build apk --debug
```

Windows: run `python tools/bootstrap_platforms.py windows` and `flutter build windows --release` from app. Native wrappers are generated from the official Flutter SDK without overwriting application source. CI runs these commands from a clean checkout and publishes build artifacts if successful. CI uses verified Flutter 3.50.4; analysis allows informational notices but rejects warnings/errors. The SDK flags legacy Material imports as deprecated; migration is tracked before future SDK upgrades. A reproducible release also requires a checked-in dependency lockfile and validated wrappers.

Phase 02: local task and preferences persistence, Today dashboard, three daily priorities, personal/business/student/family workspace separation, dark/light/system themes and English/Gujarati/Hindi strings. Phase 03/04 development: task recurrence, checklist subtasks, search, scheduled time and duration, in-app reminders, urgency/importance, calendar day/week/month/year/timeline and drag rescheduling. Device notifications, encrypted personal cloud sync and other modules remain under development.
