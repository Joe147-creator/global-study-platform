# Global Study Materials & Learning Platform

An offline-first learning platform for discovering, organizing, and reading study
materials, with English and Swahili support.

## Repository layout

- `apps/mobile/` — Flutter mobile application (Android-first, iOS-ready)
- `apps/admin-web/` — Next.js administration application
- `backend/supabase/` — PostgreSQL schema, RLS policies, and Edge Functions
- `backend/workers/` — Cloudflare Workers for controlled R2 access and processing
- `docs/` — architecture, threat model, and architecture decision records
- `tests/backend/` — backend and database integration tests

See [docs/architecture.md](docs/architecture.md) for the system design and
[docs/threat-model.md](docs/threat-model.md) for security boundaries.

## Development status

Phase 0 and Phase 1 foundations are in place. Phase 2 adds the public library,
contributor upload flow, private R2 signed-URL workflow, asynchronous
validation contract, and offline download registration.

The Flutter app reads configuration from compile-time defines; `.env.example`
is a reference template, not an automatically loaded file:

```powershell
cd apps/mobile
flutter run --dart-define=SUPABASE_URL=https://your-project.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=your-public-anon-key `
  --dart-define=STORAGE_WORKER_URL=https://storage.example.org
```

Never put Supabase service-role, R2, validation-service, or AI provider secrets
in the mobile app. The Worker deployment needs its own secret bindings and a
deployed validation service; see [backend/workers/README.md](backend/workers/README.md).
