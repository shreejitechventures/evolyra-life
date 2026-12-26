"""Generate Flutter-owned platform wrappers without replacing application sources."""
from pathlib import Path
import argparse
import shutil
import subprocess
import tempfile
import re
import json
import os
import plistlib

root = Path(__file__).resolve().parents[1]
app = root / "app"
parser = argparse.ArgumentParser()
parser.add_argument("platforms", nargs="+", choices=["android", "web", "windows", "ios"])
args = parser.parse_args()
with tempfile.TemporaryDirectory() as scratch:
    generated = Path(scratch) / "evolyra_life"
    flutter = shutil.which("flutter")
    if not flutter:
        raise SystemExit("Flutter SDK not available on PATH")
    subprocess.run([flutter, "create", "--no-pub", "--empty",
                    "--org", "com.shreejitechventures", "--project-name", "evolyra_life",
                    "--platforms", ",".join(args.platforms), str(generated)], check=True)
    for target in args.platforms:
        destination = app / target
        if not destination.exists():
            shutil.copytree(generated / target, destination)
    # Flutter tooling also uses the project's generated metadata.
    if not (app / ".metadata").exists() and (generated / ".metadata").exists():
        shutil.copy2(generated / ".metadata", app / ".metadata")
    android = app / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    if android.exists():
        text = android.read_text(encoding="utf-8")
        text = text.replace('android:label="evolyra_life"', 'android:label="Evolyra Life"')
        # Prevent the OS cloud backup path from bypassing the encrypted export flow.
        for name, value in {
            "allowBackup": "false", "fullBackupContent": "false",
            "dataExtractionRules": "@xml/evolyra_data_extraction",
            "usesCleartextTraffic": "false",
        }.items():
            text = re.sub(r'\s+android:' + name + r'="[^"]*"', '', text)
            text = text.replace("<application", f'<application android:{name}="{value}"', 1)
        if 'android.permission.INTERNET' not in text:
            text = text.replace("<application", '<uses-permission android:name="android.permission.INTERNET" />\n    <application', 1)
        if 'android.permission.RECEIVE_BOOT_COMPLETED' not in text:
            text = text.replace("<application", '<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />\n    <application', 1)
        if "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" not in text:
            receivers = """<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
            </intent-filter>
        </receiver>
        """
            text = text.replace("</application>", receivers + "</application>")
        android.write_text(text, encoding="utf-8")
        drawable = android.parent / "res" / "drawable" / "evolyra_reminder.xml"
        drawable.parent.mkdir(parents=True, exist_ok=True)
        drawable.write_text('<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24"><path android:fillColor="#FFFFFF" android:pathData="M2,12 L9,19 L22,5 L20,3 L9,15 L4,10 Z" /></vector>', encoding="utf-8")
        gradle = app / "android" / "app" / "build.gradle.kts"
        if gradle.exists():
            gradle_text = gradle.read_text(encoding="utf-8")
            if "isCoreLibraryDesugaringEnabled" not in gradle_text:
                gradle_text = gradle_text.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
                gradle_text += '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
            gradle.write_text(gradle_text, encoding="utf-8")
        rules = android.parent / "res" / "xml" / "evolyra_data_extraction.xml"
        rules.parent.mkdir(parents=True, exist_ok=True)
        exclusions = "".join(f'<exclude domain="{domain}" path="." />' for domain in
                             ("root", "file", "database", "sharedpref", "external",
                              "device_root", "device_file", "device_database", "device_sharedpref"))
        rules.write_text(f'<?xml version="1.0" encoding="utf-8"?>\n<data-extraction-rules><cloud-backup>{exclusions}</cloud-backup><device-transfer>{exclusions}</device-transfer></data-extraction-rules>\n', encoding="utf-8")
    web = app / "web"
    if web.exists():
        index = web / "index.html"
        text = index.read_text(encoding="utf-8")
        text = re.sub(r"<title>.*?</title>", "<title>Evolyra Life</title>", text)
        text = text.replace("evolyra_life", "Evolyra Life")
        # Runs in the OAuth popup before Flutter boot; the parent verifies its
        # exact origin, redirect path and cryptographic request state.
        callback = """<script>
(function() {
  const u = new URL(window.location.href);
  if (u.searchParams.has('state') && (u.searchParams.has('code') || u.searchParams.has('error'))) {
    history.replaceState(null, '', u.pathname);
    if (window.opener) {
      window.opener.postMessage('evolyra-oauth:' + u.href, u.origin);
      window.close();
    }
  }
})();
</script>"""
        if "evolyra-oauth:" not in text:
            text = text.replace("</head>", callback + "\n</head>")
        index.write_text(text, encoding="utf-8")
        manifest = web / "manifest.json"
        data = json.loads(manifest.read_text(encoding="utf-8"))
        data.update(name="Evolyra Life", short_name="Evolyra", description="Plan. Progress. Evolve.", theme_color="#123D32", background_color="#F7F7EF")
        manifest.write_text(json.dumps(data, indent=2), encoding="utf-8")
    # iOS Google Sign-In callback scheme is a public client identifier,
    # not a secret. It must match the registered iOS client.
    ios = app / "ios" / "Runner" / "Info.plist"
    ios_client_id = os.environ.get("GOOGLE_IOS_CLIENT_ID", "")
    if ios.exists() and re.fullmatch(r"[A-Za-z0-9_-]+\.apps\.googleusercontent\.com", ios_client_id):
        data = plistlib.loads(ios.read_bytes())
        scheme = ".".join(reversed(ios_client_id.split(".")))
        urls = data.setdefault("CFBundleURLTypes", [])
        if not any(scheme in entry.get("CFBundleURLSchemes", []) for entry in urls):
            urls.append({"CFBundleURLSchemes": [scheme], "CFBundleTypeRole": "Editor"})
        ios.write_bytes(plistlib.dumps(data))
    win = app / "windows" / "runner" / "main.cpp"
    if win.exists():
        win.write_text(win.read_text(encoding="utf-8").replace('L"evolyra_life"', 'L"Evolyra Life"'), encoding="utf-8")

    # The notification plugin still uses the legacy coroutine API on MSVC.
    # Keep this compatibility flag local to that plugin, not the application.
    cmake = app / 'windows' / 'CMakeLists.txt'
    if cmake.exists():
        config = cmake.read_text(encoding='utf-8')
        if '_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS' not in config:
            config += '''
if(MSVC AND TARGET flutter_local_notifications_windows)
  target_compile_definitions(flutter_local_notifications_windows PRIVATE _SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)
endif()
'''
            cmake.write_text(config, encoding='utf-8')

    # Generate only the platform launcher icons present in this build.
    selected = set(args.platforms)
    flag = lambda name: "true" if name in selected else "false"
    icon_config = f"""flutter_launcher_icons:
  image_path: assets/brand/app-icon.png
  android: {flag('android')}
  ios: {flag('ios')}
  remove_alpha_ios: true
  web:
    generate: {flag('web')}
    image_path: assets/brand/app-icon.png
    background_color: '#F7F7EF'
    theme_color: '#123D32'
  windows:
    generate: {flag('windows')}
    image_path: assets/brand/app-icon.png
    icon_size: 48
"""
    (app / "flutter_launcher_icons.yaml").write_text(icon_config, encoding="utf-8")
