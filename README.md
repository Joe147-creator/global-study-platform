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

Phase 0 establishes the repository structure, security invariants, and initial
database schema. Application code and deployment configuration will be added in
subsequent phases.
