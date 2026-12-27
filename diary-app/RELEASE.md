# Evolyra Life 0.3.0 – Exact Diary Interface (release candidate)

This is the product owner's approved Evolyra Life diary demo, running the same HTML, CSS, JavaScript, Open Sans fonts and illustrations on Android phones and tablets, Windows PC, and the web (including iPad browser). All 15 tabs and their tools are shared, not reimplemented individually.

- Start with an empty personal planner, or open Settings → Load example to inspect the original fictional demonstration.
- Data is stored locally using IndexedDB. No Shreeji Tech Ventures account or server is required. Photos are compressed; retain the original photographs separately.
- Encrypted .evdiary backup/restore is portable across the new edition on all platforms. Original .evdemo files are also accepted. Save backups to a personal cloud folder via the OS picker; automatic cloud sign-in and synchronization, live advertisements and native iOS signing are not implemented in this edition.
- The prior Flutter 0.2.0 edition remains installed separately and uses a different vault/backup format. Do not uninstall it if you have personal records. The prior Flutter advanced tools remain in the repository, not in this shared diary edition. This keeps older data safe; migration from .evolyra files is not yet implemented.
- Android debug APK is for testing, not final store distribution. Windows requires Microsoft Edge WebView2 Runtime (normally present on Windows 10/11). Web is installable as a PWA on compatible browsers via HTTPS. iPad currently uses the web version. No native-device certification yet.

Run the shared web edition locally: serve `diary-app/www` using an HTTP server on localhost, not by opening a file:// URL. Install builds from the official GitHub release.
