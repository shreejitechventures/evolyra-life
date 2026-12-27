# Evolyra Life 0.2.0 — approved diary design release candidate

The 15 approved planner tabs are available in the shared Flutter app: Today, Week, Month, Year, Habits, Mood, Goals, Finance, Health, Meals, Grocery, Lists, Memories, Notes and Settings. On phones, a scrollable right-side tab rail preserves the notebook feel. Tablets and desktops get a wide book layout with horizontal colored tabs. All platforms share the same records, workspace isolation, encrypted backup/sync model, and native Flutter code. The original design prototype is preserved under `design/approved-web-demo/`; it uses an independent demo-only backup format and is not a sync client.

## New data
- Annual mini-calendars open the relevant month, and the word of the year is a synced diary record.
- Daily mood (one stable ID per workspace/date), check-in, intention, gratitude, daily notes; monthly habits and wellness entries.
- Weekly four-meal plan; grocery department lists and checkboxes; personal collections and annual birthdays/anniversaries. The cycle log records dates only; it is not a fertility or clinical predictor.
- Photo memories: date, title, story, locally selected photo. Decode at a bounded output size, re-encode JPEG at up to 1100 px on the longest side and include the photo in the existing entry snapshot. Input photos up to 20 MB; keep original photos separately. Backup and sync retain the existing 16 MiB plaintext snapshot cap; a large album may exceed that limit. Never delete originals to fit a backup.
- Handwriting: pen, highlighter, eraser, undo/redo and dotted/blank/ruled paper. Older pen-only records are readable.
- Eight device-local cover styles, five diary color themes plus existing system/light/dark modes, week-start setting, translations. All native planner features remain available through the Tasks and Tools buttons.

## Privacy and acceptance
No hosted application database, telemetry or ad SDK is introduced. Local information remains protected by OS/browser access controls, not application-level database encryption. Password-encrypted export and optional direct user-owned cloud sync use the existing core. The provider registrations and device authorization must be configured and verified before claiming live automatic sync. Sponsorship settings remain opt-in at the build level; no active ad network or ad revenue is represented by this build.

The prototype's UI is a design reference, not a pixel-perfect native implementation. New installs have no fictional tasks or photos. Native photos and ink are part of the same snapshot; older applications that do not understand the new entry kinds must be updated before syncing. A prototype `.evdemo` file cannot be restored as a native `.evolyra` backup.

## Build channels
CI runs analysis/domain/widget checks, Android debug APK, Windows x64 build/installer test, and the offline Flutter web build. Release candidates are explicitly prereleases: Android debug signing and the unsigned Windows installer are for testing, not store distribution. The iOS/iPadOS source is shared; an unsigned simulator build is a separate optional check, not an installable IPA. Until Apple signing, use the web edition on iPad. Live provider registration, store signing, Play Store/App Store review, real-device stylus testing and security review remain gates for the final public store release.
