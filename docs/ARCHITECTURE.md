# Proposed Architecture

App: Flutter/Dart; Riverpod for state; Drift/SQLite on supported targets, with a validated browser-compatible local persistence strategy. No Flutter application is generated in Phase 01. Pin actual SDK and dependency versions after Phase 02 compatibility tests.

Layers: presentation, application/use cases, domain, local persistence, optional integrations. Keep domain logic testable without platform dependencies. Use adapters for notifications, ad networks, speech, AI, calendar, export and synchronization. Platform-specific availability must be surfaced clearly.

## Offline and online
Local data is authoritative while disconnected. Queue mutation events with unique ids, workspace ids, entity versions and idempotency keys. On reconnection, authenticate, sync with server, detect concurrent edits, offer resolution and retain recovery history. Use deletion tombstones with retention policy. Test duplicate events, network failure, clock differences and account switch. Optional backend: Supabase/PostgreSQL, with row-level workspace isolation and verified access policies before production. Calendar integration opt-in via provider-supported authorization.

## Core records
Workspace, task, subtask, reminder, recurrence rule, calendar event, goal, milestone, habit, habit log, focus session, project, note, journal entry, budget, expense, wellness log, learning record, inbox item, countdown, routine, client, notebook page, automation rule, sync mutation. Use opaque stable identifiers, workspace scope, timestamps, version and optional deletion markers.

## Security
Store credentials using platform secure storage; never embed provider secrets. AI keys supplied by user remain private or use authorized server-side secret storage. Do not sync private logs without opt-in. Scope access tokens, isolate workspace access, encrypt in transit, evaluate at-rest encryption; backups and export should clearly distinguish encrypted versus unencrypted files. Keep telemetry minimal and separate from planner data.

## Platform targets
Android first, responsive web and Windows next, iOS and tablet adaptations following compatibility tests. Develop local functionality before cloud services. Free-tier hosting is a starting point, not an uptime or cost guarantee.
