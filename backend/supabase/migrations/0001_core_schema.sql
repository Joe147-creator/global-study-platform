-- Core schema for the Global Study Materials & Learning Platform.
-- Apply through Supabase migrations; do not make production schema changes by hand.

create extension if not exists pgcrypto;

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default '',
  role text not null default 'student'
    check (role in ('student', 'contributor', 'educator', 'moderator', 'admin')),
  locale text not null default 'en' check (locale in ('en', 'sw')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.countries (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z]{2}$'),
  name text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.education_levels (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null unique,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.institutions (
  id uuid primary key default gen_random_uuid(),
  country_id uuid references public.countries (id) on delete set null,
  name text not null,
  website_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (country_id, name)
);

create table public.programmes (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid references public.institutions (id) on delete set null,
  education_level_id uuid references public.education_levels (id) on delete set null,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, name)
);

create table public.courses (
  id uuid primary key default gen_random_uuid(),
  programme_id uuid references public.programmes (id) on delete set null,
  code text,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (programme_id, code)
);

create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  course_id uuid references public.courses (id) on delete set null,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (course_id, name)
);

create table public.topics (
  id uuid primary key default gen_random_uuid(),
  subject_id uuid not null references public.subjects (id) on delete cascade,
  parent_topic_id uuid references public.topics (id) on delete set null,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (subject_id, parent_topic_id, name)
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  parent_category_id uuid references public.categories (id) on delete set null,
  slug text not null unique,
  name text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.licences (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  url text,
  allows_commercial_use boolean not null default false,
  allows_derivatives boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.resources (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete restrict,
  category_id uuid references public.categories (id) on delete set null,
  licence_id uuid references public.licences (id) on delete set null,
  country_id uuid references public.countries (id) on delete set null,
  education_level_id uuid references public.education_levels (id) on delete set null,
  institution_id uuid references public.institutions (id) on delete set null,
  programme_id uuid references public.programmes (id) on delete set null,
  course_id uuid references public.courses (id) on delete set null,
  subject_id uuid references public.subjects (id) on delete set null,
  topic_id uuid references public.topics (id) on delete set null,
  title text not null,
  description text not null default '',
  language text not null default 'en' check (language in ('en', 'sw')),
  resource_type text not null default 'document',
  status text not null default 'draft'
    check (status in ('draft', 'pending', 'published', 'rejected', 'archived')),
  visibility text not null default 'private'
    check (visibility in ('public', 'private')),
  moderation_status text not null default 'pending'
    check (moderation_status in ('pending', 'approved', 'rejected')),
  current_version integer not null default 1 check (current_version > 0),
  search_vector tsvector generated always as (
    to_tsvector('english'::regconfig, coalesce(title, '') || ' ' || coalesce(description, ''))
  ) stored,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (visibility <> 'public' or status in ('pending', 'published', 'rejected', 'archived'))
);

create table public.resource_versions (
  id uuid primary key default gen_random_uuid(),
  resource_id uuid not null references public.resources (id) on delete cascade,
  version_number integer not null check (version_number > 0),
  created_by uuid not null references public.profiles (id) on delete restrict,
  change_summary text not null default '',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (resource_id, version_number)
);

create table public.resource_files (
  id uuid primary key default gen_random_uuid(),
  resource_version_id uuid not null references public.resource_versions (id) on delete cascade,
  storage_key text not null unique,
  original_filename text not null,
  detected_mime_type text,
  declared_mime_type text,
  size_bytes bigint not null check (size_bytes >= 0),
  sha256_hash text check (sha256_hash is null or sha256_hash ~ '^[a-f0-9]{64}$'),
  visibility text not null default 'private'
    check (visibility in ('public', 'private')),
  moderation_status text not null default 'pending'
    check (moderation_status in ('pending', 'approved', 'rejected')),
  validation_status text not null default 'pending'
    check (validation_status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.bookmarks (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  resource_id uuid not null references public.resources (id) on delete cascade,
  updated_at timestamptz not null default now(),
  is_deleted boolean not null default false,
  sync_version bigint not null default 1 check (sync_version > 0),
  unique (owner_id, resource_id)
);

create table public.collections (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text not null,
  description text not null default '',
  updated_at timestamptz not null default now(),
  is_deleted boolean not null default false,
  sync_version bigint not null default 1 check (sync_version > 0)
);

create table public.collection_items (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  collection_id uuid not null references public.collections (id) on delete cascade,
  resource_id uuid not null references public.resources (id) on delete cascade,
  position integer not null default 0,
  updated_at timestamptz not null default now(),
  is_deleted boolean not null default false,
  sync_version bigint not null default 1 check (sync_version > 0),
  unique (collection_id, resource_id)
);

create table public.reading_progress (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  resource_id uuid not null references public.resources (id) on delete cascade,
  page_number integer not null default 0 check (page_number >= 0),
  progress_fraction numeric(6, 5) not null default 0
    check (progress_fraction >= 0 and progress_fraction <= 1),
  updated_at timestamptz not null default now(),
  is_deleted boolean not null default false,
  sync_version bigint not null default 1 check (sync_version > 0),
  unique (owner_id, resource_id)
);

create table public.highlights (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  resource_id uuid not null references public.resources (id) on delete cascade,
  page_number integer not null check (page_number >= 0),
  selected_text text not null default '',
  color text not null default 'yellow',
  updated_at timestamptz not null default now(),
  is_deleted boolean not null default false,
  sync_version bigint not null default 1 check (sync_version > 0)
);

create table public.personal_notes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  resource_id uuid references public.resources (id) on delete set null,
  page_number integer check (page_number is null or page_number >= 0),
  body text not null default '',
  updated_at timestamptz not null default now(),
  is_deleted boolean not null default false,
  sync_version bigint not null default 1 check (sync_version > 0)
);

create table public.sync_operations (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  idempotency_key uuid not null,
  entity_type text not null,
  entity_id uuid not null,
  operation text not null check (operation in ('insert', 'update', 'delete')),
  base_sync_version bigint not null default 0 check (base_sync_version >= 0),
  payload jsonb not null default '{}'::jsonb,
  state text not null default 'pending'
    check (state in ('pending', 'applied', 'conflict', 'rejected')),
  result jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (owner_id, idempotency_key)
);

create table public.moderation_decisions (
  id uuid primary key default gen_random_uuid(),
  resource_id uuid not null references public.resources (id) on delete cascade,
  moderator_id uuid not null references public.profiles (id) on delete restrict,
  decision text not null check (decision in ('approved', 'rejected', 'needs_changes')),
  reason text not null default '',
  created_at timestamptz not null default now()
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id) on delete restrict,
  resource_id uuid not null references public.resources (id) on delete cascade,
  reason text not null,
  details text not null default '',
  status text not null default 'open'
    check (status in ('open', 'reviewing', 'resolved', 'dismissed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.copyright_complaints (
  id uuid primary key default gen_random_uuid(),
  claimant_id uuid references public.profiles (id) on delete set null,
  resource_id uuid not null references public.resources (id) on delete cascade,
  contact_email text not null,
  claim_details text not null,
  status text not null default 'open'
    check (status in ('open', 'reviewing', 'resolved', 'dismissed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.profiles (id) on delete set null,
  action text not null,
  target_type text not null,
  target_id uuid,
  request_id text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index resources_search_vector_gin_idx
  on public.resources using gin (search_vector);
create index resources_public_listing_idx
  on public.resources (updated_at desc)
  where visibility = 'public' and status = 'published' and moderation_status = 'approved';
create index resource_versions_resource_idx on public.resource_versions (resource_id, version_number desc);
create index resource_files_version_idx on public.resource_files (resource_version_id);
create index bookmarks_owner_updated_idx on public.bookmarks (owner_id, updated_at desc);
create index collections_owner_updated_idx on public.collections (owner_id, updated_at desc);
create index collection_items_owner_collection_idx on public.collection_items (owner_id, collection_id);
create index reading_progress_owner_updated_idx on public.reading_progress (owner_id, updated_at desc);
create index highlights_owner_resource_idx on public.highlights (owner_id, resource_id);
create index personal_notes_owner_updated_idx on public.personal_notes (owner_id, updated_at desc);
create index sync_operations_owner_created_idx on public.sync_operations (owner_id, created_at);
create index moderation_decisions_resource_created_idx on public.moderation_decisions (resource_id, created_at desc);
create index reports_status_created_idx on public.reports (status, created_at);
create index copyright_complaints_status_created_idx on public.copyright_complaints (status, created_at);

create function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create function public.bump_sync_version()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  if tg_op = 'INSERT' then
    new.sync_version := 1;
  else
    new.sync_version := old.sync_version + 1;
  end if;
  return new;
end;
$$;

create trigger profiles_touch_updated_at before update on public.profiles
  for each row execute function public.touch_updated_at();
create trigger countries_touch_updated_at before update on public.countries
  for each row execute function public.touch_updated_at();
create trigger education_levels_touch_updated_at before update on public.education_levels
  for each row execute function public.touch_updated_at();
create trigger institutions_touch_updated_at before update on public.institutions
  for each row execute function public.touch_updated_at();
create trigger programmes_touch_updated_at before update on public.programmes
  for each row execute function public.touch_updated_at();
create trigger courses_touch_updated_at before update on public.courses
  for each row execute function public.touch_updated_at();
create trigger subjects_touch_updated_at before update on public.subjects
  for each row execute function public.touch_updated_at();
create trigger topics_touch_updated_at before update on public.topics
  for each row execute function public.touch_updated_at();
create trigger categories_touch_updated_at before update on public.categories
  for each row execute function public.touch_updated_at();
create trigger licences_touch_updated_at before update on public.licences
  for each row execute function public.touch_updated_at();
create trigger resources_touch_updated_at before update on public.resources
  for each row execute function public.touch_updated_at();
create trigger resource_files_touch_updated_at before update on public.resource_files
  for each row execute function public.touch_updated_at();
create trigger reports_touch_updated_at before update on public.reports
  for each row execute function public.touch_updated_at();
create trigger copyright_complaints_touch_updated_at before update on public.copyright_complaints
  for each row execute function public.touch_updated_at();
create trigger sync_operations_touch_updated_at before update on public.sync_operations
  for each row execute function public.touch_updated_at();

create trigger bookmarks_bump_sync_version before insert or update on public.bookmarks
  for each row execute function public.bump_sync_version();
create trigger collections_bump_sync_version before insert or update on public.collections
  for each row execute function public.bump_sync_version();
create trigger collection_items_bump_sync_version before insert or update on public.collection_items
  for each row execute function public.bump_sync_version();
create trigger reading_progress_bump_sync_version before insert or update on public.reading_progress
  for each row execute function public.bump_sync_version();
create trigger highlights_bump_sync_version before insert or update on public.highlights
  for each row execute function public.bump_sync_version();
create trigger personal_notes_bump_sync_version before insert or update on public.personal_notes
  for each row execute function public.bump_sync_version();
