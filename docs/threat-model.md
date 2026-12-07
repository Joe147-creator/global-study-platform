# Threat model

## Scope and assumptions

Protected assets include account identities, private resources, user library
and reader state, uploaded files, moderation decisions, audit records, and any
content sent to AI providers. Mobile devices and browsers can be compromised;
all client inputs and uploaded bytes are untrusted. Supabase and Cloudflare
credentials remain server-side.

## Authentication and session abuse

- **Threats:** stolen sessions, account enumeration, weak recovery flows, token
  leakage through logs, and requests made after logout or revocation.
- **Controls:** use Supabase Auth, short-lived access tokens with refresh
  rotation/revocation, secure platform storage, rate-limit authentication and
  recovery endpoints, and avoid logging tokens or sensitive query parameters.
- **Verification:** test unauthenticated access, expired/revoked sessions,
  cross-account access, and account recovery abuse limits.

## RLS isolation and privilege escalation

- **Threats:** a user changes an owner ID, guesses another UUID, invokes a
  privileged endpoint directly, or promotes their own profile to moderator or
  admin.
- **Controls:** enable RLS on every application table; derive ownership from
  `auth.uid()`; use narrowly scoped policies; keep role mutation out of
  self-service paths; validate roles in trusted functions; and use `service_role`
  only in server-side secret storage. Test denial as well as allowed cases.
- **Verification:** use at least two users and non-admin/admin identities in
  database policy tests. Include insert, select, update, and delete attempts
  with spoofed owners and roles.

## Private resource leakage

- **Threats:** public bucket configuration, reusable URLs, predictable object
  keys, incorrect resource visibility, shared-cache leakage, and unauthorized
  downloads through a Worker.
- **Controls:** keep R2 private; authorize every object request against the
  resource/file record; issue short-lived, operation-scoped signed URLs; avoid
  shared caching of private responses; keep public delivery restricted to
  approved published content; and do not treat an object key as a capability.
- The storage Worker verifies Supabase identity and retrieves the trusted
  profile role before upload, retry, withdrawal, or private download. Public
  download access is limited to published, approved, unflagged resources with
  approved public files. Private access requires the owner or a moderator/admin.
  The Worker issues five-minute operation-scoped R2 URLs only after
  authorization; the bucket remains private. A signed URL cannot be revoked
  before expiry, so keep its lifetime short and never log or cache it.
- **Verification:** test expired URLs, key substitution, visibility changes,
  unauthorized user downloads, and cache behavior.

## Upload MIME and magic-byte validation

- **Threats:** extension/MIME spoofing, oversized files, malformed/polyglot
  files, malware, and resource exhaustion during processing.
- **Controls:** enforce request and decompressed-size limits; validate detected
  magic bytes and MIME/format agreement server-side; malware-scan in
  quarantine; compute and persist a digest; rate-limit uploads; and publish only
  after validation and moderation succeed.
- The Phase 2 upload flow accepts PDF, JPEG, and PNG and presigns an upload URL
  for the declared MIME type and requested size, with a 20 MiB cap. Completion
  checks the actual stored size and signature against the MIME declaration
  before queueing validation. Filenames/extensions are display metadata only.
  Queue consumers send the object to a separately deployed validation service
  for malware scanning, PDF extraction, preview generation, SHA-256 hashing,
  and resource-intensive duplicate analysis. A clean scan marks a file
  validated; it does not automatically approve or publish it.
- **Verification:** test mismatched extension/MIME/signature, oversized and
  truncated payloads, duplicate digests, scanner failures, and retry behavior.

## Public search and download activity

- **Threats:** search views accidentally expose private or flagged resource
  metadata; popularity counts expose identifiable download history or imply
  academic quality.
- **Controls:** the public library view projects only published, approved,
  unflagged public metadata. Download rows are private to the downloader and
  moderators; the public view exposes only aggregate counts for approved public
  files. Label counts as popularity/activity and never as an academic quality
  score.
- **Verification:** exercise the view as `anon` and `authenticated` users with
  private, pending, flagged, and approved-public fixtures; ensure download
  identities are not selectable by anonymous clients.

## AI privacy and consent

- **Threats:** private text or personal data sent without consent, provider-key
  exposure, prompt injection in uploaded documents, unsupported answers, and
  excessive usage/cost.
- **Controls:** require explicit, revocable consent; minimize and redact data;
  route requests through a provider-independent backend; keep API keys
  server-side; enforce per-user rate and cost limits; treat retrieved documents
  as untrusted input; authorize retrieval using the user's access; and cite
  source pages for grounded responses.
- **Verification:** assert no AI request without consent, no private-content
  retrieval across users, safe handling of malicious document instructions,
  and citations tied to authorized pages.

## Admin RBAC and audit logs

- **Threats:** compromised admin sessions, excessive privilege, unauthorized
  moderation or role changes, and alteration or deletion of investigation
  records.
- **Controls:** apply least-privilege role assignments and server-side checks;
  require stronger authentication for privileged actions; separate moderation
  capabilities from general user actions where practical; write append-only
  audit events with actor, action, target, timestamp, and outcome; and restrict
  audit reads to authorized administrators.
- **Verification:** test each role boundary and ensure application users cannot
  update or delete audit entries. Alert on privilege changes and unusual
  moderation activity.

## Operational risks

Back up database and storage metadata, monitor policy/function errors and
abnormal upload/download rates, rotate server secrets, and define incident
response and retention procedures before production launch. Avoid recording
private content, credentials, or signed URLs in telemetry.
