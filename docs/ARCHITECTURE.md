# Proposed Architecture

App: Flutter/Dart; ChangeNotifier presentation state and Sembast embedded database for the initial implementation (file-backed native, IndexedDB web), so one persistence API works across platforms. Pin actual SDK and dependency versions after Phase 02 compatibility tests.

Layers: presentation, application/use cases, domain, local persistence, optional integrations. Keep domain logic testable without platform dependencies. Use adapters for notifications, ad networks, speech, AI, calendar, export and synchronization. Platform-specific availability must be surfaced clearly.

## Offline and online
Local data is authoritative while disconnected. Queue mutation events with unique ids, workspace ids, entity versions and idempotency keys. On reconnection, authenticate, sync with server, detect concurrent edits, offer resolution and retain recovery history. Use deletion tombstones with retention policy. Test duplicate events, network failure, clock differences and account switch. No company backend; sync directly with the user's own Google Drive or OneDrive app-specific storage. Encrypt and authenticate backup content on the client, isolate provider identities, and test conflicts. See USER_OWNED_SYNC.md. Calendar integration is opt-in via provider-supported authorization.

## Core records
Workspace, task, subtask, reminder, recurrence rule, calendar event, goal, milestone, habit, habit log, focus session, project, note, journal entry, budget, expense, wellness log, learning record, inbox item, countdown, routine, client, notebook page, automation rule, sync mutation. Use opaque stable identifiers, workspace scope, timestamps, version and optional deletion markers.

## Security
Store credentials using platform secure storage; never embed provider secrets. AI keys supplied by user remain in their device's supported secure credential storage; do not use developer-owned secret storage. Do not sync private logs without opt-in. Scope access tokens, isolate workspace access, encrypt in transit, evaluate at-rest encryption; backups and export should clearly distinguish encrypted versus unencrypted files. No company telemetry or planner-data collection.

## Platform targets
Android first, responsive web and Windows next, iOS and tablet adaptations following compatibility tests. Develop local functionality before direct-to-user-cloud integration. No developer-hosted personal-data backend.
