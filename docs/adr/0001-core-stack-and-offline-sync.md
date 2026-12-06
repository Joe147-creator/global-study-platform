# ADR 0001: Core stack and offline synchronization

- **Status:** Accepted for Phase 0
- **Date:** 2026-12-06

## Context

The platform must support mobile learning with unreliable connectivity, a
moderated resource catalog, private user data, and controlled file delivery.
Clients cannot be trusted to enforce authorization, validate uploads, or hold
long-lived service credentials.

## Decisions

- Build the mobile app with Flutter/Dart, Android-first and iOS-ready, using
  feature-first `presentation/`, `application/`, `domain/`, and `data/` layers.
  Use Riverpod, GoRouter, and English/Swahili localization.
- Use Drift/SQLite as the mobile offline source of truth. Persist each edit and
  its outbox operation before attempting network synchronization.
- Use Supabase Auth and PostgreSQL with RLS as the identity and data
  authorization boundary. Evolve schema through SQL migrations and place
  privileged workflows in Edge Functions.
- Use Next.js, TypeScript, and Tailwind CSS for the administration interface.
- Keep Cloudflare R2 private and broker access through authenticated Workers or
  backend-issued short-lived signed URLs.
- Route AI through a provider-independent backend with explicit consent, rate
  limits, and grounded page citations.

## Upload, validation, and download flow

Uploads enter a quarantine object location through narrowly scoped,
short-lived authorization. An asynchronous Worker validates actual magic bytes,
MIME consistency, file size, and malware status; it computes a SHA-256 digest.
Unvalidated objects are never published. A validated file still requires
moderation before public availability.

Public downloads are available only for approved public resources. Private
downloads require a fresh authorization check and a short-lived signed URL.
Neither client-provided extensions nor knowledge of an R2 key grants access.

## Sync and conflict rules

The local database contains cached data and a durable outbox named
`sync_operations`. Each operation has a stable idempotency key, user and entity
scope, operation payload, and base server version. Retries are safe and
deduplicated server-side.

The server's `sync_version` is authoritative; device wall clocks do not decide
which edit wins. A stale base version produces a conflict. The client retains
the pending local edit and the server version and asks the user to choose or
offers only domain-safe merges. Never silently overwrite a newer edit. Deletions
are tombstones (`is_deleted`) until synchronization and retention requirements
permit cleanup.

## Consequences

- Offline reads and writes work independently of connectivity, but local storage
  must be treated as sensitive and protected by platform safeguards.
- Sync requires explicit idempotency, version checks, retry handling, and
  conflict UX; simple last-write-wins is intentionally disallowed.
- File access and privileged moderation add backend/Worker responsibilities,
  but prevent client-held storage secrets and accidental private data exposure.
- RLS policies and negative authorization tests are release-critical.

## Roadmap

Phase 0 establishes rules, architecture, threat model, schema, and baseline
policies. Phase 1 adds identity, taxonomy, search, and app shells. Phase 2 adds
moderated uploads and controlled file delivery. Phase 3 delivers offline
library/reader synchronization and conflict resolution. Phase 4+ adds consented
grounded AI, operational scaling, accessibility, and further localization.
