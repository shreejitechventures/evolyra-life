# Evolyra Life – Free Digital Planner, Life Organizer & Journal for 2027

![Evolyra Life product logo](assets/brand/product-logo.png)

**Plan. Progress. Evolve.** A free, privacy-first digital diary, habit tracker, goal planner and personal finance organizer for Android phones, tablets, iPad browsers, Windows PC and web. Built and maintained by **[Shreeji Tech Ventures](https://shreejitechventures.com/)**, developing AI, blockchain and cross-platform applications.

[**Start your free 2027 planner**](https://evolyra-life.pages.dev) · [**App downloads and installation**](https://evolyra-life.pages.dev/about) · [Download for Windows](https://github.com/shreejitechventures/evolyra-life/releases/latest) · [Share feedback](https://github.com/shreejitechventures/evolyra-life/issues/new/choose) · [About & feedback](https://evolyra-life.pages.dev/about.html) · [Privacy policy](https://evolyra-life.pages.dev/privacy.html)

**Company website:** [shreejitechventures.com](https://shreejitechventures.com/) · [Cloudflare-hosted company and product page](https://shreejitechventures.pages.dev/#products)

> **Moving from the original web app?** Your diary records are local to each website address. Open the [original planner](https://evolyra-life-app.annualbard1024.chatgpt.site/), export an encrypted backup, then restore it at the [new public planner](https://evolyra-life.pages.dev/). Keep the backup and the original site until you have checked your restored data.

## Make 2027 your year

Choose your diary cover, plan today, organize the week, track your goals and habits, record your mood and keep personal memories. Evolyra Life brings the approved notebook interface to every screen size. No paid planner subscription is required.

| Plan your life | Build your future | Remember what matters |
|---|---|---|
| Daily priorities, tasks, week/month/year calendar | Goals, savings targets, budgets and expenses | Photo memories, written stories and handwritten notes |
| Habit tracker, year-in-pixels mood tracker | Meal plans, grocery lists and health logs | Important dates, books, movies and personal lists |

All 15 sections and 8 diary covers are available in the stable public edition. Use offline guest mode or a password-encrypted local account. Your personal diary is stored on your device; encrypted backup files can be saved to your own cloud storage. No Shreeji Tech Ventures diary-data server.

## Free downloads and supported platforms

| Platform | How to use |
|---|---|
| Windows PC | [Stable installer and web download](https://github.com/shreejitechventures/evolyra-life/releases/latest). The existing installer is explicitly unsigned. |
| Android phone / tablet | [Download the temporary native Android preview APK](https://github.com/shreejitechventures/evolyra-life/releases/download/v1.2.0-android-preview.1/Evolyra-Life-1.2.0-Android-preview.apk) (evaluation only), or [open the web app](https://evolyra-life.pages.dev). Play Store distribution is pending. |
| iPad / iPhone | [Install the web app from Safari](https://evolyra-life.pages.dev) using Share → Add to Home Screen. An installable iOS IPA for unrestricted public download is not available. |
| Web | Open in a modern HTTPS browser; offline use is supported after the app loads and caches. |

The [1.2.0 release candidate](https://github.com/shreejitechventures/evolyra-life/releases/tag/v1.2.0-rc.1) adds Google Drive and Microsoft OneDrive personal-cloud sync, a portable Windows ZIP, and Microsoft Store MSIX packaging. Provider registrations and live tests are required before connecting real accounts. Microsoft Store listing and SignPath Foundation signing are not approved or published yet. The existing 1.0 public app remains available while we test improvements.

The temporary Android preview uses a distinct package ID and a one-release signing key. It is not an update to the future Google Play app. Export an encrypted backup before uninstalling or switching editions. See [mobile distribution and migration](docs/MOBILE_DISTRIBUTION.md).

## Help shape Evolyra Life

Your honest feedback is welcome. Tell us which planner section you use, what could work better, or what feature you would like next. Please do not share passwords, diary entries, photos, health records, or backup files in public GitHub issues.

- [Share an honest review](https://github.com/shreejitechventures/evolyra-life/issues/new?template=feedback.yml)
- [Suggest a feature](https://github.com/shreejitechventures/evolyra-life/issues/new?template=feature.yml)
- [Report a bug](https://github.com/shreejitechventures/evolyra-life/issues/new?template=bug.yml)
- Star this repository if you enjoy using the planner.

## Build and privacy

The current shared frontend is `diary-app/www`; Windows and Android package the same assets. For local use: `python -m http.server 8080 --directory diary-app/www`. Run the production CI for the browser workflow, cloud-provider mock tests, and native package builds. The earlier Flutter edition in `app/` is separate and retained for existing users.

[Production distribution](docs/PRODUCTION_RELEASE.md) · [Cloud and Windows activation](docs/CLOUD_AND_WINDOWS_SIGNING.md) · [Security](SECURITY.md) · [Contributing](CONTRIBUTING.md) · [Release notes](diary-app/RELEASE.md)

## Public website hosting

The stable planner is deployed on Cloudflare Pages from the [`web-public` branch](https://github.com/shreejitechventures/evolyra-life/tree/web-public). The company product page is deployed independently from the [`company-web` branch](https://github.com/shreejitechventures/evolyra-life/tree/company-web). Both are static sites; no company diary-data backend is required. See the [hosting and migration guide](https://github.com/shreejitechventures/evolyra-life/blob/web-public/docs/FREE_WEB_HOSTING.md). The custom product subdomain is being configured; use the verified Pages link above until DNS and HTTPS are active.

## Open-source license

Copyright © 2026 Shreeji Tech Ventures. The original Evolyra Life source code is available under the [Apache License 2.0](LICENSE). Third-party materials preserve their own licenses. The Evolyra Life and Shreeji Tech Ventures brand names and marks are not licensed for impersonation or endorsement. See [NOTICE](NOTICE).

We are preparing an application for free, trusted Windows signing through the SignPath Foundation. We will identify the signing publisher and policy when approved; no current unsigned installer is represented as SignPath-signed.
