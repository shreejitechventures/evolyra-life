# Offline calendar file exchange

From Calendar, open Calendar files (.ics). Export the selected month's unfinished tasks with titles, dates and times only; no notes, priorities, attachments, contacts or account IDs. All-day events use DATE, scheduled tasks use floating local date-time (recipient calendar interprets them in its timezone). Recurring tasks export only their currently materialized occurrences. The ICS file is **not encrypted**; confirm before saving or sharing.

Import reads files on the device, max 2 MiB / 1,000 events. It accepts single all-day, floating and UTC events with minute precision. UTC dates convert to the device local zone. Multiple-day, recurrence, named TZID, duration property, cancelled, invalid or unsupported events are skipped and counted; alarms, notes and attachments are ignored. Review title and date, deselect unwanted items. Import adds only new tasks to the active workspace and never edits/deletes records. Stable UID plus workspace detects reimports; edited existing tasks remain unchanged. This is intentionally narrower than a full RFC 5545 implementation. Use an export with UTC or floating times if named timezone data is skipped. Reimport does not perform live sync.

This is not automatic Google Calendar synchronization; dedicated scoped OAuth and conflict handling are still required for that integration.
