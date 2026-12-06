# System architecture

## Containers and trust boundaries

```text
[Untrusted clients]
  Flutter mobile (Android / iOS) ── Supabase Auth + public API ──┐
  Next.js admin web ─────────────── authenticated server calls ─┤
                                                                v
                                                     [Supabase boundary]
                                           Auth | PostgreSQL + RLS | Functions
                                                                |
                                    authorized metadata / jobs / short-lived URLs
                                                                v
 [Untrusted upload bytes] ──> [Cloudflare Worker boundary] ──> [Cloudflare R2]
                                      |                         quarantine/private
                                      └── async validation ──> approved publication
```

Clients, uploaded files, and client-supplied metadata are untrusted. Supabase
Auth establishes identity; PostgreSQL RLS enforces row access. Edge Functions
and Cloudflare Workers are trusted server-side boundaries, but must independently
authenticate and authorize each operation. R2 is private by default and is not
directly exposed to clients. Secrets are stored only in server-side secret
stores.

## Resource lifecycle and R2 access

1. An authenticated contributor submits metadata and requests an upload. The
   backend checks the user's authorization, resource state, declared size, and
   permitted media types before issuing a narrowly scoped, short-lived upload
   URL for a quarantine object.
2. The client uploads bytes to the quarantine location. Client extensions and
   MIME headers are hints only.
3. An asynchronous worker reads the object and enforces size limits, detects
   the actual format using magic bytes, checks MIME/format consistency, scans
   for malware, computes SHA-256, and records the result. Rejected objects
   remain unavailable and are deleted or retained only under a documented
   quarantine policy.
4. A successful validation creates a version/file record and enters moderation.
   Only an authorized moderation decision can publish a resource. Public
   publication additionally requires approved metadata and a public visibility
   setting.
5. Public downloads are mediated by a Worker or a deliberately configured
   public delivery path that serves only approved public objects. Private
   downloads require an authenticated request, an RLS-authorized resource/file,
   and a short-lived signed URL. Do not expose private object keys or durable
   URLs to unauthorized users; avoid caching private responses in shared caches.

Workers must bind each upload/download authorization to the authenticated user,
resource, object key, operation, and expiry. Never accept an arbitrary bucket
key as proof of access. Keep storage credentials and signing secrets in Worker
secret bindings.

## Offline-first data and synchronization

Drift/SQLite is the mobile source of truth for local reads and edits. The app
stores cached metadata/content references, user library state, and a durable
`sync_operations` outbox. Each local mutation is committed to Drift before a
network request and carries a stable idempotency key, entity identifier,
operation, base sync version, and payload. Retries reuse the same key.

The server validates ownership and authorization, applies operations
transactionally, and deduplicates idempotency keys per user. User-owned records
carry `updated_at`, `is_deleted` (tombstones), and monotonically advancing
`sync_version` values. Synchronization uses versions rather than trusting device
clocks.

On a version match, accept the edit and increment the server version. If the
server has a newer version, do not silently replace it or discard the local
edit: return a conflict with both versions, retain the local pending operation,
and present a resolution flow. Resolution may keep server data, reapply a
user-confirmed local edit against the latest base, or merge fields where the
domain supports a safe merge. Tombstones synchronize like other edits and are
purged only after a defined retention and replication window.

## Phased roadmap

- **Phase 0 — Foundation:** repository rules, trust boundaries, threat model,
  core schema, and baseline RLS policies.
- **Phase 1 — Identity and discovery:** Supabase Auth/profile onboarding,
  taxonomy, resource metadata, search, and the initial Flutter/Next.js shells.
- **Phase 2 — Content and moderation:** brokered R2 upload/download, asynchronous
  validation, resource versioning, moderation queues, and audit events.
- **Phase 3 — Offline learning:** Drift cache and outbox, bookmarks, collections,
  reading progress, highlights, notes, retry/idempotency behavior, and conflict
  resolution UX.
- **Phase 4+ — Scale and learning services:** consent-based grounded AI,
  observability and abuse controls, performance/accessibility improvements,
  localization expansion, and operational hardening based on measured needs.
