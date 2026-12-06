-- Authorization helpers use the table owner to read profile roles without
-- recursively invoking profiles RLS. The search path is fixed and objects
-- referenced by the functions are schema-qualified.
create function public.current_profile_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.role
  from public.profiles as p
  where p.id = (select auth.uid())
$$;

create function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public.current_profile_role() = 'admin', false)
$$;

create function public.is_moderator_or_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public.current_profile_role() in ('moderator', 'admin'), false)
$$;

create function public.protect_profile_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role is distinct from old.role
     and (select auth.uid()) is not null
     and not public.is_admin() then
    raise exception 'Only an administrator may change profile roles'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger profiles_protect_role
before update of role on public.profiles
for each row execute function public.protect_profile_role();

alter table public.profiles enable row level security;
alter table public.countries enable row level security;
alter table public.education_levels enable row level security;
alter table public.institutions enable row level security;
alter table public.programmes enable row level security;
alter table public.courses enable row level security;
alter table public.subjects enable row level security;
alter table public.topics enable row level security;
alter table public.categories enable row level security;
alter table public.licences enable row level security;
alter table public.resources enable row level security;
alter table public.resource_versions enable row level security;
alter table public.resource_files enable row level security;
alter table public.bookmarks enable row level security;
alter table public.collections enable row level security;
alter table public.collection_items enable row level security;
alter table public.reading_progress enable row level security;
alter table public.highlights enable row level security;
alter table public.personal_notes enable row level security;
alter table public.sync_operations enable row level security;
alter table public.moderation_decisions enable row level security;
alter table public.reports enable row level security;
alter table public.copyright_complaints enable row level security;
alter table public.audit_logs enable row level security;

create policy profiles_select_self_or_admin
on public.profiles for select
using (id = (select auth.uid()) or (select public.is_admin()));

create policy profiles_insert_self_as_student
on public.profiles for insert
with check (id = (select auth.uid()) and role = 'student');

create policy profiles_update_self_or_admin
on public.profiles for update
using (id = (select auth.uid()) or (select public.is_admin()))
with check (id = (select auth.uid()) or (select public.is_admin()));

create policy countries_public_read on public.countries for select using (true);
create policy countries_admin_write on public.countries for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy education_levels_public_read on public.education_levels for select using (true);
create policy education_levels_admin_write on public.education_levels for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy institutions_public_read on public.institutions for select using (true);
create policy institutions_admin_write on public.institutions for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy programmes_public_read on public.programmes for select using (true);
create policy programmes_admin_write on public.programmes for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy courses_public_read on public.courses for select using (true);
create policy courses_admin_write on public.courses for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy subjects_public_read on public.subjects for select using (true);
create policy subjects_admin_write on public.subjects for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy topics_public_read on public.topics for select using (true);
create policy topics_admin_write on public.topics for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy categories_public_read on public.categories for select using (true);
create policy categories_admin_write on public.categories for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy licences_public_read on public.licences for select using (true);
create policy licences_admin_write on public.licences for all
using ((select public.is_admin())) with check ((select public.is_admin()));

create policy resources_read_public_owner_or_moderator
on public.resources for select
using (
  (
    visibility = 'public'
    and status = 'published'
    and moderation_status = 'approved'
  )
  or owner_id = (select auth.uid())
  or (select public.is_moderator_or_admin())
);

create policy resources_insert_owner
on public.resources for insert
with check (
  owner_id = (select auth.uid())
  and status in ('draft', 'pending')
  and moderation_status = 'pending'
);

create policy resources_update_owner_drafts
on public.resources for update
using (
  owner_id = (select auth.uid())
  and status in ('draft', 'pending')
)
with check (
  owner_id = (select auth.uid())
  and status in ('draft', 'pending')
  and moderation_status = 'pending'
);

create policy resources_moderator_manage
on public.resources for all
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));

create policy resources_delete_owner_drafts
on public.resources for delete
using (
  owner_id = (select auth.uid())
  and status in ('draft', 'pending')
);

create policy resource_versions_read_authorized_resource
on public.resource_versions for select
using (
  exists (
    select 1
    from public.resources as r
    where r.id = resource_id
      and (
        (r.visibility = 'public' and r.status = 'published' and r.moderation_status = 'approved')
        or r.owner_id = (select auth.uid())
        or (select public.is_moderator_or_admin())
      )
  )
);

create policy resource_versions_insert_owner_or_moderator
on public.resource_versions for insert
with check (
  created_by = (select auth.uid())
  and (
    (select public.is_moderator_or_admin())
    or exists (
      select 1 from public.resources as r
      where r.id = resource_id
        and r.owner_id = (select auth.uid())
        and r.status in ('draft', 'pending')
    )
  )
);

create policy resource_versions_moderator_manage
on public.resource_versions for all
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));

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
          and resource_files.visibility = 'public'
          and resource_files.validation_status = 'approved'
          and resource_files.moderation_status = 'approved'
        )
        or r.owner_id = (select auth.uid())
        or (select public.is_moderator_or_admin())
      )
  )
);

-- Resource file metadata is written by the trusted upload/validation backend;
-- direct clients cannot mark an unvalidated object approved or inject an R2 key.
create policy resource_files_moderator_manage
on public.resource_files for all
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));

create policy bookmarks_owner_all on public.bookmarks for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy collections_owner_all on public.collections for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy collection_items_owner_all on public.collection_items for all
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

create policy reading_progress_owner_all on public.reading_progress for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy highlights_owner_all on public.highlights for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy personal_notes_owner_all on public.personal_notes for all
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy sync_operations_owner_read
on public.sync_operations for select
using (owner_id = (select auth.uid()));

create policy sync_operations_owner_enqueue
on public.sync_operations for insert
with check (
  owner_id = (select auth.uid())
  and state = 'pending'
);

create policy moderation_decisions_moderator_read
on public.moderation_decisions for select
using ((select public.is_moderator_or_admin()));

create policy moderation_decisions_moderator_insert
on public.moderation_decisions for insert
with check (
  moderator_id = (select auth.uid())
  and (select public.is_moderator_or_admin())
);

create policy reports_read_reporter_or_moderator
on public.reports for select
using (
  reporter_id = (select auth.uid())
  or (select public.is_moderator_or_admin())
);

create policy reports_insert_self
on public.reports for insert
with check (
  reporter_id = (select auth.uid())
  and status = 'open'
);

create policy reports_moderator_update
on public.reports for update
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));

create policy copyright_complaints_read_claimant_or_moderator
on public.copyright_complaints for select
using (
  claimant_id = (select auth.uid())
  or (select public.is_moderator_or_admin())
);

create policy copyright_complaints_insert_self
on public.copyright_complaints for insert
with check (
  claimant_id = (select auth.uid())
  and status = 'open'
);

create policy copyright_complaints_moderator_update
on public.copyright_complaints for update
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));

create policy audit_logs_admin_read
on public.audit_logs for select
using ((select public.is_admin()));

-- Audit inserts are reserved for trusted backend/service-role code. No client
-- UPDATE or DELETE policy is intentionally defined, making the table append-only.
