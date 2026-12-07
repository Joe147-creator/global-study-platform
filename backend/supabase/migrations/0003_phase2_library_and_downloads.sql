-- Phase 2 search, validation state, download accounting, and moderation queues.

alter table public.resources
  add column if not exists academic_year text,
  add column if not exists file_format text,
  add column if not exists is_flagged boolean not null default false;

alter table public.resource_files
  add column if not exists file_format text;

alter table public.reports
  add column if not exists reviewed_by uuid references public.profiles (id) on delete set null,
  add column if not exists resolved_at timestamptz;

create or replace function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    left(coalesce(new.raw_user_meta_data ->> 'display_name', ''), 120)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

do $$
begin
  if not exists (
    select 1
    from pg_catalog.pg_trigger
    where tgname = 'global_study_create_profile'
      and tgrelid = 'auth.users'::regclass
      and not tgisinternal
  ) then
    create trigger global_study_create_profile
    after insert on auth.users
    for each row execute function public.create_profile_for_auth_user();
  end if;
end;
$$;

insert into public.profiles (id, display_name)
select
  u.id,
  left(coalesce(u.raw_user_meta_data ->> 'display_name', ''), 120)
from auth.users as u
on conflict (id) do nothing;

drop index if exists public.resources_search_vector_gin_idx;
alter table public.resources drop column if exists search_vector;
alter table public.resources
  add column search_vector tsvector generated always as (
    to_tsvector(
      'simple'::regconfig,
      coalesce(title, '') || ' ' ||
      coalesce(description, '') || ' ' ||
      coalesce(academic_year, '') || ' ' ||
      coalesce(resource_type, '') || ' ' ||
      coalesce(file_format, '')
    )
  ) stored;
create index resources_search_vector_gin_idx
  on public.resources using gin (search_vector);

create index if not exists resources_education_level_filter_idx
  on public.resources (education_level_id, updated_at desc);
create index if not exists resources_country_filter_idx
  on public.resources (country_id, updated_at desc);
create index if not exists resources_institution_filter_idx
  on public.resources (institution_id, updated_at desc);
create index if not exists resources_programme_filter_idx
  on public.resources (programme_id, updated_at desc);
create index if not exists resources_course_filter_idx
  on public.resources (course_id, updated_at desc);
create index if not exists resources_subject_filter_idx
  on public.resources (subject_id, updated_at desc);
create index if not exists resources_topic_filter_idx
  on public.resources (topic_id, updated_at desc);
create index if not exists resources_academic_year_filter_idx
  on public.resources (academic_year, updated_at desc);
create index if not exists resources_type_filter_idx
  on public.resources (resource_type, updated_at desc);
create index if not exists resources_format_filter_idx
  on public.resources (file_format, updated_at desc);
create index if not exists resources_licence_filter_idx
  on public.resources (licence_id, updated_at desc);
create index if not exists resources_visibility_moderation_filter_idx
  on public.resources (visibility, moderation_status, updated_at desc);
create index if not exists resources_public_recent_idx
  on public.resources (created_at desc)
  where visibility = 'public'
    and status = 'published'
    and moderation_status = 'approved'
    and not is_flagged;

create table public.downloads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users (id) on delete set null,
  resource_file_id uuid not null references public.resource_files (id) on delete cascade,
  request_id uuid not null unique,
  downloaded_at timestamptz not null default now(),
  bytes_served bigint not null check (bytes_served >= 0)
);

create index downloads_file_date_idx
  on public.downloads (resource_file_id, downloaded_at desc);
create index downloads_user_date_idx
  on public.downloads (user_id, downloaded_at desc)
  where user_id is not null;

alter table public.downloads enable row level security;

create policy downloads_read_own_or_moderator
on public.downloads for select
using (
  user_id = (select auth.uid())
  or (select public.is_moderator_or_admin())
);

-- Download rows are inserted by the trusted Worker only. No client write
-- policy is intentionally defined.

drop policy if exists resources_read_public_owner_or_moderator
  on public.resources;
create or replace function public.resource_has_public_approved_file(
  p_resource_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.resources as r
    join public.resource_versions as rv on rv.resource_id = r.id
    join public.resource_files as rf on rf.resource_version_id = rv.id
      where r.id = p_resource_id
        and r.visibility = 'public'
        and r.status = 'published'
        and r.moderation_status = 'approved'
        and not r.is_flagged
      and rf.validation_status = 'approved'
      and rf.moderation_status = 'approved'
      and rf.visibility = 'public'
  )
$$;

revoke all on function public.resource_has_public_approved_file(uuid) from public;
grant execute on function public.resource_has_public_approved_file(uuid)
  to anon, authenticated, service_role;

create or replace function public.resource_has_approved_file(
  p_resource_id uuid,
  p_visibility text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.resource_versions as rv
    join public.resource_files as rf on rf.resource_version_id = rv.id
    where rv.resource_id = p_resource_id
      and rf.validation_status = 'approved'
      and rf.moderation_status = 'approved'
      and (p_visibility is null or rf.visibility = p_visibility)
  )
$$;

revoke all on function public.resource_has_approved_file(uuid, text)
  from public, anon, authenticated;
grant execute on function public.resource_has_approved_file(uuid, text)
  to service_role;

create policy resources_read_public_owner_or_moderator
on public.resources for select
using (
  (
    visibility = 'public'
    and status = 'published'
    and moderation_status = 'approved'
    and not is_flagged
    and public.resource_has_public_approved_file(id)
  )
  or owner_id = (select auth.uid())
  or (select public.is_moderator_or_admin())
);

drop policy if exists resource_files_read_authorized_resource
  on public.resource_files;
create policy resource_files_read_authorized_resource
on public.resource_files for select
using (
  exists (
    select 1
    from public.resource_versions as rv
    join public.resources as r on r.id = rv.resource_id
    where rv.id = resource_files.resource_version_id
      and (
        (
          r.visibility = 'public'
          and r.status = 'published'
          and r.moderation_status = 'approved'
          and not r.is_flagged
          and public.resource_has_public_approved_file(r.id)
          and resource_files.visibility = 'public'
          and resource_files.validation_status = 'approved'
          and resource_files.moderation_status = 'approved'
        )
        or r.owner_id = (select auth.uid())
        or (select public.is_moderator_or_admin())
      )
  )
);

drop policy if exists resource_versions_read_authorized_resource
  on public.resource_versions;
create policy resource_versions_read_authorized_resource
on public.resource_versions for select
using (
  exists (
    select 1
    from public.resources as r
    where r.id = resource_versions.resource_id
      and (
        (
          r.visibility = 'public'
          and r.status = 'published'
          and r.moderation_status = 'approved'
          and not r.is_flagged
          and public.resource_has_public_approved_file(r.id)
        )
        or r.owner_id = (select auth.uid())
        or (select public.is_moderator_or_admin())
      )
  )
);

create or replace function public.enforce_resource_publishability()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'published' then
    if new.moderation_status <> 'approved' or new.is_flagged then
      raise exception 'A resource must be approved and unflagged before publication'
        using errcode = '23514';
    end if;

    if not public.resource_has_approved_file(
      new.id,
      case when new.visibility = 'public' then 'public' else null end
    ) then
      raise exception 'A resource requires an approved file before publication'
        using errcode = '23514';
    end if;
  end if;
  return new;
end;
$$;

create trigger resources_enforce_publishability
before insert or update on public.resources
for each row execute function public.enforce_resource_publishability();

create or replace function public.flag_resource_when_file_rejected()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.validation_status = 'rejected'
     or new.moderation_status = 'rejected' then
    update public.resources as r
    set is_flagged = true,
        status = case when r.status = 'published' then 'pending' else r.status end
    from public.resource_versions as rv
    where rv.id = new.resource_version_id
      and r.id = rv.resource_id;
  end if;
  return new;
end;
$$;

create trigger resource_files_flag_rejected_resource
after insert or update
on public.resource_files
for each row execute function public.flag_resource_when_file_rejected();

create or replace view public.moderation_queue
with (security_invoker = true)
as
select
  r.id as resource_id,
  r.owner_id,
  r.title,
  r.visibility,
  r.status,
  r.moderation_status,
  r.is_flagged,
  r.updated_at,
  count(rep.id) filter (where rep.status in ('open', 'reviewing')) as open_report_count
from public.resources as r
left join public.reports as rep on rep.resource_id = r.id
where r.status = 'pending'
   or r.moderation_status = 'pending'
   or r.is_flagged
group by r.id;

create or replace view public.resource_reports
with (security_invoker = true)
as
select
  rep.id,
  rep.resource_id,
  rep.reporter_id,
  rep.reason,
  rep.details,
  rep.status,
  rep.reviewed_by,
  rep.resolved_at,
  rep.created_at,
  rep.updated_at
from public.reports as rep;

-- This aggregate contains no user identifiers. It deliberately counts only
-- approved, public, unflagged files; popularity is not an academic quality score.
create or replace view public.public_resource_download_counts
with (security_barrier = true)
as
select
  r.id as resource_id,
  count(d.id)::bigint as download_count
from public.resources as r
join public.resource_versions as rv on rv.resource_id = r.id
join public.resource_files as rf on rf.resource_version_id = rv.id
left join public.downloads as d on d.resource_file_id = rf.id
where r.visibility = 'public'
  and r.status = 'published'
  and r.moderation_status = 'approved'
  and not r.is_flagged
  and rf.visibility = 'public'
  and rf.validation_status = 'approved'
  and rf.moderation_status = 'approved'
group by r.id;

create or replace view public.public_library_index
with (security_barrier = true)
as
select
  r.id,
  r.title,
  r.description,
  r.language,
  r.resource_type,
  r.academic_year,
  r.file_format,
  r.country_id,
  r.education_level_id,
  r.institution_id,
  r.programme_id,
  r.course_id,
  r.subject_id,
  r.topic_id,
  r.licence_id,
  r.search_vector,
  r.created_at,
  r.updated_at,
  coalesce(downloads.download_count, 0)::bigint as download_count
from public.resources as r
left join lateral (
  select count(d.id)::bigint as download_count
  from public.resource_versions as rv
  join public.resource_files as rf on rf.resource_version_id = rv.id
  left join public.downloads as d on d.resource_file_id = rf.id
  where rv.resource_id = r.id
    and rf.visibility = 'public'
    and rf.validation_status = 'approved'
    and rf.moderation_status = 'approved'
) as downloads on true
where r.visibility = 'public'
  and r.status = 'published'
  and r.moderation_status = 'approved'
  and not r.is_flagged
  and public.resource_has_public_approved_file(r.id);

grant select on public.moderation_queue to authenticated;
grant select on public.resource_reports to authenticated;
grant select on public.public_resource_download_counts to anon, authenticated;
grant select on public.public_library_index to anon, authenticated;
grant select on public.resources, public.resource_versions, public.resource_files,
  public.countries, public.education_levels, public.institutions, public.programmes,
  public.courses, public.subjects, public.topics, public.categories, public.licences
  to anon, authenticated;
grant select on public.downloads to authenticated;
grant select, insert on public.reports to authenticated;

comment on table public.downloads is
  'Trusted Worker signed-URL issuance events. Counts measure access activity, not educational quality.';
comment on view public.public_resource_download_counts is
  'Aggregated popularity for approved public resources only; never use as a quality signal.';
comment on view public.public_library_index is
  'Public search/filter index. Includes only published, approved, unflagged public resource metadata.';
