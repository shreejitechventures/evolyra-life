# Build and test

Install a supported stable Flutter SDK with Android SDK and JDK for Android, Visual Studio C++ desktop tools for Windows, and Xcode for iOS. Install Python 3.

From repository root:
```sh
python3 tools/bootstrap_platforms.py android web
cd app
flutter pub get
flutter analyze
flutter test
flutter build web --release
flutter build apk --debug
```

Windows: run `python tools/bootstrap_platforms.py windows` and `flutter build windows --release` from app. Native wrappers are generated from the official Flutter SDK without overwriting application source. CI runs these commands from a clean checkout and publishes build artifacts if successful. This foundation uses a floating stable Flutter channel initially; a reproducible release requires pinning the verified SDK/dependencies and checking in the lockfile and validated platform wrappers.

Phase 02: local task and preferences persistence, Today dashboard, three daily priorities, personal/business/student/family workspace separation, dark/light/system themes and English/Gujarati/Hindi strings. Personal cloud sync, full calendar, all other modules and real advertising are not implemented yet.
