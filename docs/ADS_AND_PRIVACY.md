# Advertising and Privacy

Business model: core features free, ad-supported. Candidate integrations: AdMob for Android/iOS, AdSense for web, permitted sponsorship placement for Windows and offline versions. All third-party integrations are conditional on provider terms, platform support, consent and publisher approval. Use provider test ads in development; never manufacture traffic or impressions.

## Offline
Offline planner functionality never depends on an ad response. Live network ads are not guaranteed without connectivity. Separately contracted first-party sponsor creative may be stored locally, with a clear sponsorship label and expiry. Do not cache or replay third-party ad-network assets outside their authorized mechanisms, and do not claim offline impressions as network revenue.

## Ad placements
A clearly marked small banner or sponsored template in noncritical overview screens. No forced interstitial during writing, focus sessions, tasks, reminders, authentication, consent, exports or onboarding. No ad placement near action buttons likely to produce accidental clicks. Disable inappropriate targeting for users under applicable age and consent rules. No ad data from journal, health, financial, client or other private records.

## Privacy design
User-controlled online sync exclusively to the user's personal cloud account (see USER_OWNED_SYNC.md); local core without account; data export and deletion; no Evolyra developer analytics; transparent consent settings; explicit AI data transfer confirmation; no sale of sensitive planner data. Implement and validate age-specific controls, applicable regional notices, SDK disclosure, store data safety details and privacy policy before release. This is a design document, not a published privacy policy or legal assessment.

## Built-in sponsor adapter
The Today screen has a non-blocking first-party sponsor card. It is hidden unless the build includes approved text and a currently valid UTC window. Build defines: `SPONSOR_NAME` (1–60 characters), `SPONSOR_MESSAGE` (1–180), `SPONSOR_START_UTC`, `SPONSOR_END_UTC` (ISO UTC with Z), optional `SPONSOR_URL` (HTTPS, no query/fragment or credentials). Review creative and destination before building; users may disable it from the card or Settings, with no feature loss. The card itself works offline; it sends no requests, creates no impressions and passes no planner content. External links prompt before opening. Revenue requires a separate sponsor agreement; not a network ad or revenue guarantee. The default build has no sponsor and no ad SDK. AdMob/AdSense live integration and publisher setup remain pending.
