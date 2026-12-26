# Advertising and Privacy

Business model: core features free, ad-supported. Candidate integrations: AdMob for Android/iOS, AdSense for web, permitted sponsorship placement for Windows and offline versions. All third-party integrations are conditional on provider terms, platform support, consent and publisher approval. Use provider test ads in development; never manufacture traffic or impressions.

## Offline
Offline planner functionality never depends on an ad response. Live network ads are not guaranteed without connectivity. Separately contracted first-party sponsor creative may be stored locally, with a clear sponsorship label and expiry. Do not cache or replay third-party ad-network assets outside their authorized mechanisms, and do not claim offline impressions as network revenue.

## Ad placements
A clearly marked small banner or sponsored template in noncritical overview screens. No forced interstitial during writing, focus sessions, tasks, reminders, authentication, consent, exports or onboarding. No ad placement near action buttons likely to produce accidental clicks. Disable inappropriate targeting for users under applicable age and consent rules. No ad data from journal, health, financial, client or other private records.

## Privacy design
User-controlled online sync exclusively to the user's personal cloud account (see USER_OWNED_SYNC.md); local core without account; data export and deletion; no Evolyra developer analytics; transparent consent settings; explicit AI data transfer confirmation; no sale of sensitive planner data. Implement and validate age-specific controls, applicable regional notices, SDK disclosure, store data safety details and privacy policy before release. This is a design document, not a published privacy policy or legal assessment.
