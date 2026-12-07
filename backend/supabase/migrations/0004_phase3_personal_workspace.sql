-- Phase 3 personal workspace. owner_id is the authenticated user id for every
-- row; public resource visibility never grants access to personal annotations.

create table public.study_folders (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  parent_folder_id uuid,
  course_id uuid references public.courses (id) on delete set null,
  subject_id uuid references public.subjects (id) on delete set null,
  name text not null,
  description text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  sync_version bigint not null default 1 check (sync_version > 0),
  unique (owner_id, id),
  constraint study_folders_parent_owner_fk
    foreign key (owner_id, parent_folder_id)
    references public.study_folders (owner_id, id)
);

create table public.study_notes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  folder_id uuid,
  resource_id uuid references public.resources (id) on delete set null,
  page_number integer check (page_number is null or page_number >= 0),
  title text not null default '',
  body_markdown text not null default '',
  tags text[] not null default '{}',
  is_pinned boolean not null default false,
  is_archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  sync_version bigint not null default 1 check (sync_version > 0),
  constraint study_notes_folder_owner_fk
    foreign key (owner_id, folder_id)
    references public.study_folders (owner_id, id)
);

insert into public.study_folders (
  id, owner_id, name, description, updated_at, deleted_at, sync_version
)
select
  c.id, c.owner_id, c.name, c.description, c.updated_at,
  case when c.is_deleted then c.updated_at else null end, c.sync_version
from public.collections as c
on conflict (id) do nothing;

insert into public.study_notes (
  id, owner_id, resource_id, page_number, body_markdown,
  updated_at, deleted_at, sync_version
)
select
  n.id, n.owner_id, n.resource_id, n.page_number, n.body,
  n.updated_at,
  case when n.is_deleted then n.updated_at else null end,
  n.sync_version
from public.personal_notes as n
on conflict (id) do nothing;

alter table public.bookmarks
  add column if not exists page_number integer
    check (page_number is null or page_number >= 0),
  add column if not exists section text,
  add column if not exists position_offset integer
    check (position_offset is null or position_offset >= 0),
  add column if not exists label text not null default '',
  add column if not exists color text not null default 'yellow',
  add column if not exists annotation_note text,
  add column if not exists deleted_at timestamptz;

alter table public.highlights
  add column if not exists section text,
  add column if not exists start_offset integer
    check (start_offset is null or start_offset >= 0),
  add column if not exists end_offset integer
    check (end_offset is null or end_offset >= 0),
  add column if not exists label text not null default '',
  add column if not exists annotation_note text,
  add column if not exists deleted_at timestamptz;

alter table public.reading_progress
  add column if not exists last_position numeric(12, 4)
    check (last_position is null or last_position >= 0),
  add column if not exists completion_status text not null default 'in_progress'
    check (completion_status in ('not_started', 'in_progress', 'completed')),
  add column if not exists last_opened_at timestamptz,
  add column if not exists deleted_at timestamptz;

update public.bookmarks
set deleted_at = updated_at
where is_deleted and deleted_at is null;
update public.highlights
set deleted_at = updated_at
where is_deleted and deleted_at is null;
update public.reading_progress
set deleted_at = updated_at
where is_deleted and deleted_at is null;
update public.reading_progress
set completion_status = case
      when progress_fraction >= 1 then 'completed'
      when progress_fraction = 0 then 'not_started'
      else 'in_progress'
    end,
    last_opened_at = coalesce(last_opened_at, updated_at);

do $$
declare
  constraint_name text;
begin
  for constraint_name in
    select c.conname
    from pg_catalog.pg_constraint as c
    where c.conrelid = 'public.bookmarks'::regclass
      and c.contype = 'u'
      and pg_catalog.pg_get_constraintdef(c.oid) = 'UNIQUE (owner_id, resource_id)'
  loop
    execute format(
      'alter table public.bookmarks drop constraint %I',
      constraint_name
    );
  end loop;
end;
$$;

create index if not exists study_folders_owner_updated_idx
  on public.study_folders (owner_id, updated_at desc);
create index if not exists study_folders_owner_parent_idx
  on public.study_folders (owner_id, parent_folder_id);
create index if not exists study_notes_owner_updated_idx
  on public.study_notes (owner_id, updated_at desc);
create index if not exists study_notes_owner_resource_idx
  on public.study_notes (owner_id, resource_id);
create index if not exists bookmarks_owner_updated_idx
  on public.bookmarks (owner_id, updated_at desc);
create index if not exists bookmarks_owner_resource_idx
  on public.bookmarks (owner_id, resource_id);
create index if not exists highlights_owner_updated_idx
  on public.highlights (owner_id, updated_at desc);
create index if not exists highlights_owner_resource_idx
  on public.highlights (owner_id, resource_id);
create index if not exists reading_progress_owner_updated_idx
  on public.reading_progress (owner_id, updated_at desc);
create index if not exists reading_progress_owner_resource_idx
  on public.reading_progress (owner_id, resource_id);
create index if not exists collections_owner_updated_idx
  on public.collections (owner_id, updated_at desc);
create index if not exists personal_notes_owner_resource_idx
  on public.personal_notes (owner_id, resource_id);

create trigger study_folders_bump_sync_version
before insert or update on public.study_folders
for each row execute function public.bump_sync_version();
create trigger study_notes_bump_sync_version
before insert or update on public.study_notes
for each row execute function public.bump_sync_version();

alter table public.study_folders enable row level security;
alter table public.study_folders force row level security;
alter table public.study_notes enable row level security;
alter table public.study_notes force row level security;

drop policy if exists bookmarks_owner_all on public.bookmarks;
create policy bookmarks_owner_all
on public.bookmarks for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

drop policy if exists collections_owner_all on public.collections;
create policy collections_owner_all
on public.collections for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

drop policy if exists collection_items_owner_all on public.collection_items;
create policy collection_items_owner_all
on public.collection_items for all
using (
  owner_id = (select auth.uid())
  and exists (
    select 1 from public.collections as c
    where c.id = collection_id and c.owner_id = (select auth.uid())
  )
)
with check (
  owner_id = (select auth.uid())
  and exists (
    select 1 from public.collections as c
    where c.id = collection_id and c.owner_id = (select auth.uid())
  )
);

drop policy if exists reading_progress_owner_all on public.reading_progress;
create policy reading_progress_owner_all
on public.reading_progress for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

drop policy if exists highlights_owner_all on public.highlights;
create policy highlights_owner_all
on public.highlights for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

drop policy if exists personal_notes_owner_all on public.personal_notes;
create policy personal_notes_owner_all
on public.personal_notes for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy study_folders_owner_all
on public.study_folders for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy study_notes_owner_all
on public.study_notes for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

alter table public.bookmarks force row level security;
alter table public.collections force row level security;
alter table public.collection_items force row level security;
alter table public.reading_progress force row level security;
alter table public.highlights force row level security;
alter table public.personal_notes force row level security;

grant select, insert, update, delete on public.study_folders,
  public.study_notes, public.bookmarks, public.highlights,
  public.reading_progress to authenticated;

comment on table public.study_folders is
  'Private user-owned study folders. owner_id must match auth.uid().';
comment on table public.study_notes is
  'Private Markdown notes, including notes linked to public resources. owner_id must match auth.uid().';
