-- Resource reports are private to the reporter and authorized moderators.
-- Private resource metadata remains scoped to its owner.

drop view if exists public.resource_reports;

create table public.resource_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete restrict,
  resource_id uuid not null references public.resources (id) on delete cascade,
  reason text not null,
  details text not null default '',
  status text not null default 'open'
    check (status in ('open', 'reviewing', 'resolved', 'dismissed')),
  reviewed_by uuid references public.profiles (id) on delete set null,
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into public.resource_reports (
  id, user_id, resource_id, reason, details, status, reviewed_by,
  resolved_at, created_at, updated_at
)
select
  id, reporter_id, resource_id, reason, details, status, reviewed_by,
  resolved_at, created_at, updated_at
from public.reports
on conflict (id) do nothing;

create index resource_reports_user_created_idx
  on public.resource_reports (user_id, created_at desc);
create index resource_reports_resource_status_idx
  on public.resource_reports (resource_id, status, created_at desc);
create index resource_reports_status_created_idx
  on public.resource_reports (status, created_at);

create table public.resource_report_events (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.resource_reports (id) on delete cascade,
  actor_id uuid references public.profiles (id) on delete set null,
  previous_status text not null
    check (previous_status in ('open', 'reviewing', 'resolved', 'dismissed')),
  new_status text not null
    check (new_status in ('open', 'reviewing', 'resolved', 'dismissed')),
  changed_at timestamptz not null default now()
);

create index resource_report_events_report_changed_idx
  on public.resource_report_events (report_id, changed_at desc);

create or replace function public.guard_resource_report()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if (select auth.uid()) is not null
       and (
         new.user_id <> (select auth.uid())
         or new.status <> 'open'
         or new.reviewed_by is not null
         or new.resolved_at is not null
       ) then
      raise exception 'Reports must be submitted by their authenticated owner'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if new.user_id is distinct from old.user_id
     or new.resource_id is distinct from old.resource_id
     or new.reason is distinct from old.reason
     or new.details is distinct from old.details then
    if (select auth.uid()) is not null
       and not (select public.is_moderator_or_admin()) then
      raise exception 'Only moderators may edit report details'
        using errcode = '42501';
    end if;
  end if;

  if new.status is distinct from old.status then
    if (select auth.uid()) is not null
       and not (select public.is_moderator_or_admin()) then
      raise exception 'Only moderators may change report status'
        using errcode = '42501';
    end if;
    new.reviewed_by := (select auth.uid());
    if new.status in ('resolved', 'dismissed') then
      new.resolved_at := now();
    else
      new.resolved_at := null;
    end if;
  end if;

  return new;
end;
$$;

create trigger resource_reports_guard
before insert or update on public.resource_reports
for each row execute function public.guard_resource_report();

drop trigger if exists resource_reports_touch_updated_at
  on public.resource_reports;
create trigger resource_reports_touch_updated_at
before update on public.resource_reports
for each row execute function public.touch_updated_at();

create or replace function public.audit_resource_report_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    insert into public.resource_report_events (
      report_id, actor_id, previous_status, new_status
    ) values (
      new.id, (select auth.uid()), old.status, new.status
    );
  end if;
  return new;
end;
$$;

create trigger resource_reports_audit_status
after update on public.resource_reports
for each row execute function public.audit_resource_report_status_change();

alter table public.resource_reports enable row level security;
alter table public.resource_reports force row level security;
alter table public.resource_report_events enable row level security;
alter table public.resource_report_events force row level security;

drop policy if exists resource_reports_read_owner_or_moderator
  on public.resource_reports;
create policy resource_reports_read_owner_or_moderator
on public.resource_reports for select
using (
  user_id = (select auth.uid())
  or (select public.is_moderator_or_admin())
);

drop policy if exists resource_reports_insert_owner on public.resource_reports;
create policy resource_reports_insert_owner
on public.resource_reports for insert
with check (
  user_id = (select auth.uid())
  and status = 'open'
  and reviewed_by is null
  and resolved_at is null
);

drop policy if exists resource_reports_moderator_update
  on public.resource_reports;
create policy resource_reports_moderator_update
on public.resource_reports for update
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));

drop policy if exists resource_report_events_moderator_read
  on public.resource_report_events;
create policy resource_report_events_moderator_read
on public.resource_report_events for select
using ((select public.is_moderator_or_admin()));

grant select, insert, update on public.resource_reports to authenticated;
grant select on public.resource_report_events to authenticated;

drop view if exists public.moderation_queue;
create view public.moderation_queue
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
left join public.resource_reports as rep on rep.resource_id = r.id
where (select public.is_moderator_or_admin())
  and (
    r.status = 'pending'
    or r.moderation_status = 'pending'
    or r.is_flagged
    or rep.status in ('open', 'reviewing')
  )
group by r.id;

grant select on public.moderation_queue to authenticated;

-- A private resource is visible only to its owner. Moderators may inspect
-- public submissions, but unapproved, flagged, or rejected content is never
-- readable through public policies.
drop policy if exists resources_read_public_owner_or_moderator
  on public.resources;
create policy resources_read_public_owner_or_moderator
on public.resources for select
using (
  owner_id = (select auth.uid())
  or (
    visibility = 'public'
    and status = 'published'
    and moderation_status = 'approved'
    and not is_flagged
    and public.resource_has_public_approved_file(id)
  )
  or (
    visibility = 'public'
    and (select public.is_moderator_or_admin())
  )
);

drop policy if exists resources_moderator_manage on public.resources;
create policy resources_moderator_insert
on public.resources for insert
with check ((select public.is_moderator_or_admin()));
create policy resources_moderator_update
on public.resources for update
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));
create policy resources_moderator_delete
on public.resources for delete
using ((select public.is_moderator_or_admin()));

drop policy if exists resource_versions_read_authorized_resource
  on public.resource_versions;
create policy resource_versions_read_authorized_resource
on public.resource_versions for select
using (
  exists (
    select 1
    from public.resources as r
    where r.id = resource_id
      and (
        r.owner_id = (select auth.uid())
        or (
          r.visibility = 'public'
          and r.status = 'published'
          and r.moderation_status = 'approved'
          and not r.is_flagged
          and public.resource_has_public_approved_file(r.id)
        )
        or (
          r.visibility = 'public'
          and (select public.is_moderator_or_admin())
        )
      )
  )
);

drop policy if exists resource_versions_moderator_manage
  on public.resource_versions;
create policy resource_versions_moderator_update
on public.resource_versions for update
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));
create policy resource_versions_moderator_delete
on public.resource_versions for delete
using ((select public.is_moderator_or_admin()));

drop policy if exists resource_files_read_authorized_resource
  on public.resource_files;
create policy resource_files_read_authorized_resource
on public.resource_files for select
using (
  exists (
    select 1
    from public.resource_versions as rv
    join public.resources as r on r.id = rv.resource_id
    where rv.id = resource_version_id
      and (
        r.owner_id = (select auth.uid())
        or (
          r.visibility = 'public'
          and r.status = 'published'
          and r.moderation_status = 'approved'
          and not r.is_flagged
          and resource_files.visibility = 'public'
          and resource_files.validation_status = 'approved'
          and resource_files.moderation_status = 'approved'
        )
        or (
          r.visibility = 'public'
          and (select public.is_moderator_or_admin())
        )
      )
  )
);

drop policy if exists resource_files_moderator_manage
  on public.resource_files;
create policy resource_files_moderator_insert
on public.resource_files for insert
with check ((select public.is_moderator_or_admin()));
create policy resource_files_moderator_update
on public.resource_files for update
using ((select public.is_moderator_or_admin()))
with check ((select public.is_moderator_or_admin()));
create policy resource_files_moderator_delete
on public.resource_files for delete
using ((select public.is_moderator_or_admin()));

comment on table public.resource_reports is
  'Resource reports are private to their reporter and authorized moderators; client submissions start open.';
comment on table public.resource_report_events is
  'Append-only audit history of moderator/admin resource-report status changes.';
