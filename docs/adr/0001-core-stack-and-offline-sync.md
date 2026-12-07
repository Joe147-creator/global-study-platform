# ADR 0001: Core stack and offline synchronization

- **Status:** Accepted; Phase 2 implementation details recorded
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

The authenticated Worker issues a five-minute `aws4fetch`-signed R2 `PUT`
bound to a random quarantine key, declared MIME type, and requested size. The
mobile client uploads directly to the private bucket. On completion, the Worker
checks the stored object's actual size and magic bytes against the MIME
declaration, then sends it through a Cloudflare Queue and private service
binding to a separately deployed validation service. Malware scanning, PDF
extraction, SHA-256 hashing, thumbnails/previews, and other heavy work run in
that service. Unvalidated objects are never published; a clean scan still
requires explicit moderation approval.

Public downloads are available only for published, approved, unflagged public
resources with validated, approved files. Private downloads require an
authenticated owner or authorized moderator/admin. The Worker issues a
five-minute presigned R2 `GET` only after checking the current authorization.
That URL remains valid until expiry if permissions change, so it must not be
logged or cached. Public browsing uses a restricted index view; download counts
track URL issuance and are clearly labeled activity, not academic quality.

The mobile app stores completed downloads in app-private storage, verifies the
server-provided SHA-256 digest, and registers the local path in Drift. This
preserves downloaded material when its contributor or the network goes offline.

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
policies. Phase 1 adds identity, localization, and app foundations. Phase 2
adds public library search, metadata filters, uploads, validation/moderation,
controlled downloads, and local download registration. Phase 3 delivers
offline library/reader synchronization and conflict resolution. Phase 4+ adds
consented grounded AI, operational scaling, accessibility, and further
localization.
