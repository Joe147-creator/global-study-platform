# Repository Engineering Rules

## Mobile — `apps/mobile`

- Use Flutter and Dart. Target Android first while keeping the app iOS-ready.
- Organize code by feature; each feature uses `presentation/`, `application/`,
  `domain/`, and `data/` layers as appropriate.
- Use Riverpod for state management and GoRouter for navigation.
- Use Drift (SQLite) for offline-first data and the durable sync outbox.
- Support English (`en`) and Swahili (`sw`) localization. Keep user-facing
  strings localizable.

## Backend — `backend/supabase`

- Use Supabase PostgreSQL, including PostgreSQL full-text search.
- Use Supabase Auth for identity and enforce authorization with Row Level
  Security (RLS), not client-side checks alone.
- Make database changes through ordered SQL migrations.
- Put trusted server-side workflows in Supabase Edge Functions.

## Storage — `backend/workers`

- Access Cloudflare R2 only through Cloudflare Workers or backend-issued,
  short-lived signed URLs.
- Never expose R2 credentials or permit direct client access to private buckets.

## Admin — `apps/admin-web`

- Use Next.js, TypeScript, and Tailwind CSS.
- Treat admin operations as privileged server-side actions and enforce role
  checks on the backend.

## Security and synchronization invariants

- Never put Supabase `service_role` keys, R2 secret keys, or AI provider API keys
  in mobile, web-client, or other client code.
- Never trust a client-provided filename or extension. Validate file size,
  declared MIME type, and file magic bytes server-side before publication.
- Enforce public versus private resource access with RLS and controlled signed
  URLs; an unguessable object key is not authorization.
- Persist offline edits to Drift before attempting network synchronization.
  Give every queued operation an idempotency key. Never silently overwrite a
  newer user edit when resolving a conflict; preserve the local version and
  surface a resolvable conflict.
- Route AI requests through a provider-independent backend. Obtain user consent,
  apply rate limits, minimize retained data, and ground answers in cited page
  references from authorized content.

## General engineering

- Keep changes focused, typed, testable, and documented where behavior or
  architecture changes.
- Validate authorization at trusted boundaries and fail closed.
- Do not log secrets, signed URLs, private document contents, or unnecessary
  personal data.
