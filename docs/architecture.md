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
authenticate and authorize each operation. R2 is private by default; clients
receive only short-lived, operation-scoped signed URLs after authorization.
Secrets are stored only in server-side secret stores.

## Resource lifecycle and R2 access

1. A contributor creates pending resource metadata through the Worker with a
   Supabase access token. The Worker verifies identity and profile role, then
   checks ownership, resource state, visibility, MIME declaration, and size.
2. The Worker creates pending file/version metadata and returns a five-minute
   presigned `PUT` bound to a random quarantine key, declared MIME type, and
   exact requested size. The mobile app uploads directly to the private R2
   bucket. The filename is display metadata only and is never used as an object
   key; clients receive neither credentials nor an unsigned object URL/key.
3. On upload completion, the Worker checks the actual R2 object size and
   validates its magic bytes against the declared MIME type. It then queues the
   object for asynchronous validation. A private service binding passes the
   quarantined object to the separately deployed validation service. Malware
   scanning, PDF text extraction, preview/thumbnail generation, SHA-256
   duplicate hashing, and CPU-heavy analysis run there, outside request Worker
   limits.
4. A clean validation result marks the file validated but does not publish it.
   Moderators must approve the file and resource. A database publication guard
   rejects resources that are unapproved, flagged, or lack an approved file.
   Failed validation and moderation leave the object unavailable to the public.
5. Public library search reads a restricted database view containing only
   published, approved, unflagged public metadata. Download counts are an
   activity signal, not academic quality. Public/private file access goes
   through the Worker, which checks current visibility, moderation, ownership,
   and validation before issuing a five-minute presigned R2 `GET`. These signed
   URLs remain usable until expiry if access is revoked after issuance, so they
   must never be logged or cached. Download counts represent authorized URL
   issuance, not confirmed transfer completion. Private responses are not
   cached.

The Worker uses a server-side Supabase service-role binding only for trusted
metadata and download-event writes. User identity is independently verified
with Supabase Auth; never accept a client role or owner ID as authorization.
The R2 bucket, queue, and validation service binding are configured at deploy
time. Missing validation infrastructure fails closed and leaves uploads
pending.

## Library and offline downloads

Guest users can browse the public library, search its PostgreSQL full-text
vector, filter by education and taxonomy metadata, and sort by recent or
download activity. Resource details expose only file preview metadata. Upload
requires an authenticated contributor/educator account, a licence declaration,
an explicit public/private choice, client prechecks, and the Worker-side
validation above. Public submissions remain private until approved.

The mobile download manager requests Worker authorization, streams the file to
app-private storage, verifies the server-provided SHA-256 digest, and only then
registers it in Drift's `downloaded_resources` table. A completed file remains
available when its contributor or the network goes offline. The local
registration is independent of the remote resource's continued availability.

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
- **Phase 1 — Identity foundation:** Supabase Auth/profile onboarding,
  localization, secure session storage, initial Flutter/Next.js shells, and
  Drift/outbox foundations.
- **Phase 2 — Global library and downloads:** public search/filter/detail,
  contributor upload and withdrawal, private R2 brokerage, async validation,
  moderation queues, controlled downloads, integrity checks, and local download
  registration.
- **Phase 3 — Offline learning:** Drift cache and outbox, bookmarks, collections,
  reading progress, highlights, notes, retry/idempotency behavior, and conflict
  resolution UX.
- **Phase 4+ — Scale and learning services:** consent-based grounded AI,
  observability and abuse controls, performance/accessibility improvements,
  localization expansion, and operational hardening based on measured needs.
