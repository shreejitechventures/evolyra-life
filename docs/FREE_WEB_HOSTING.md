# Evolyra Life — independent static web hosting

This branch contains the approved stable web diary, not the cloud-login release candidate. Its app assets are the stable 1.0 release plus the live About, SEO and mobile-download updates. No private diary data is copied between hosts. There are no servers, databases, functions or usage-based backend calls to operate.

## Recommended: Cloudflare Pages (Free)

1. Open https://dash.cloudflare.com/ and sign in using the business account. Choose the Free plan; do not enable paid Workers or add billing for this static planner.
2. Open Workers & Pages, create a Pages application, and choose Import an existing Git repository. Connect GitHub and grant access only to `shreejitechventures/evolyra-life`.
3. Project name: `evolyra-life` (or an available name). In the Pages build settings:
   - Production branch: `web-public`
   - Framework preset: None
   - Root directory: repository root
   - Build command: `python3 tools/build_public_web.py`
   - Build output directory: `dist`
4. Set the build environment variable `PUBLIC_ORIGIN` to the **actual assigned production HTTPS origin** (for example, `https://evolyra-life.pages.dev` if available; no trailing path). Without it, the site still builds using the provider deployment URL but is intentionally noindex. Deploy again after setting this value.
5. Verify the stable planner, About page, privacy policy, offline installation, backup/restore, and new canonical URL. Keep the old website live until users migrate.

Cloudflare Pages static asset requests are free and unlimited under the current plan: https://developers.cloudflare.com/pages/functions/pricing/ . Other plan limits and terms apply: https://developers.cloudflare.com/pages/platform/limits/ . No provider can guarantee lifetime pricing, availability or domain retention. GitHub source provides hosting portability.

## Existing user data migration

The browser's local data is isolated by website origin. Changing hosts will not automatically copy a user's diary. On the original site, export the encrypted backup, retain the passphrase, open the verified new site, restore, and check records, photos, handwriting, and financial/health logs before removing the old app. Do not delete the old site's data in advance. Both URLs can be used during transition.

Actual Google Drive and OneDrive cloud login are still pending provider registration. Register the new verified origin and callback URL separately before activating cloud authentication. Do not deploy private OAuth secrets in the static application.

## Maintenance

Deploy the `web-public` branch, not `main` (which may contain unactivated release candidates). Promote future stable shared web assets only once tested. Update this branch, the new host's canonical links, GitHub repository About, and all marketing links after the production deployment is verified. The original ChatGPT Site remains unchanged during migration.
