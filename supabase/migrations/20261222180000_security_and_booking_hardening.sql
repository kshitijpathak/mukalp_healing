-- Mukalp Healing: security and booking-data hardening.
-- Safe to apply after 20261222170000_initial_practice_schema.sql.
-- This migration does not create clinical-record tables or store counselling notes.

begin;

-- Keep authorization helpers outside Supabase's exposed public API schema.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated, service_role;
grant usage on schema private to authenticated;

create or replace function private.is_org_member(target_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_memberships as membership
    where membership.organization_id = target_organization_id
      and membership.user_id = (select auth.uid())
      and membership.is_active
  );
$$;

create or replace function private.is_org_admin(target_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_memberships as membership
    where membership.organization_id = target_organization_id
      and membership.user_id = (select auth.uid())
      and membership.is_active
      and membership.role in ('owner', 'admin')
  );
$$;

create or replace function private.is_org_owner(target_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_memberships as membership
    where membership.organization_id = target_organization_id
      and membership.user_id = (select auth.uid())
      and membership.is_active
      and membership.role = 'owner'
  );
$$;

create or replace function private.is_org_therapist(target_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_memberships as membership
    where membership.organization_id = target_organization_id
      and membership.user_id = (select auth.uid())
      and membership.is_active
      and membership.role = 'therapist'
  );
$$;

-- Trigger functions are also moved out of the exposed public schema.
create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), 'New user')
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

-- Prevent removal/deactivation of an organisation's final active owner.
-- Locking the organisation row serialises concurrent owner-demotion attempts.
create or replace function private.prevent_last_active_owner_removal()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.role = 'owner'
     and old.is_active
     and (new.role <> 'owner' or not new.is_active) then
    perform 1
    from public.organizations
    where id = old.organization_id
    for update;

    if not exists (
      select 1
      from public.organization_memberships as membership
      where membership.organization_id = old.organization_id
        and membership.user_id <> old.user_id
        and membership.role = 'owner'
        and membership.is_active
    ) then
      raise exception 'An organisation must retain at least one active owner.'
        using errcode = '23514';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists set_organizations_updated_at on public.organizations;
create trigger set_organizations_updated_at
before update on public.organizations
for each row execute function private.set_updated_at();

drop trigger if exists set_profiles_updated_at on public.profiles;
create trigger set_profiles_updated_at
before update on public.profiles
for each row execute function private.set_updated_at();

drop trigger if exists set_memberships_updated_at on public.organization_memberships;
create trigger set_memberships_updated_at
before update on public.organization_memberships
for each row execute function private.set_updated_at();

drop trigger if exists set_services_updated_at on public.services;
create trigger set_services_updated_at
before update on public.services
for each row execute function private.set_updated_at();

drop trigger if exists set_availability_rules_updated_at on public.availability_rules;
create trigger set_availability_rules_updated_at
before update on public.availability_rules
for each row execute function private.set_updated_at();

drop trigger if exists set_availability_exceptions_updated_at on public.availability_exceptions;
create trigger set_availability_exceptions_updated_at
before update on public.availability_exceptions
for each row execute function private.set_updated_at();

drop trigger if exists set_appointments_updated_at on public.appointments;
create trigger set_appointments_updated_at
before update on public.appointments
for each row execute function private.set_updated_at();

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function private.handle_new_user();

drop trigger if exists prevent_last_active_owner_removal on public.organization_memberships;
create trigger prevent_last_active_owner_removal
before update of role, is_active on public.organization_memberships
for each row execute function private.prevent_last_active_owner_removal();

-- Only an owner may create or change organisation memberships.
-- Column-level UPDATE privileges prevent changing the organisation/user identity.
drop policy if exists memberships_insert_admin on public.organization_memberships;
drop policy if exists memberships_update_admin on public.organization_memberships;

create policy memberships_insert_owner
on public.organization_memberships for insert to authenticated
with check (private.is_org_owner(organization_id));

create policy memberships_update_owner_other_member
on public.organization_memberships for update to authenticated
using (
  private.is_org_owner(organization_id)
  and user_id <> (select auth.uid())
)
with check (
  private.is_org_owner(organization_id)
  and user_id <> (select auth.uid())
);

revoke update on table public.organization_memberships from authenticated;
grant update (role, is_active) on table public.organization_memberships to authenticated;

-- The snapshot trigger, not the browser, calculates appointment end times.
revoke update on table public.appointments from authenticated;
grant update (status, starts_at) on table public.appointments to authenticated;

-- Replace references to the old public helper functions with private functions.
drop policy if exists organizations_select_member on public.organizations;
create policy organizations_select_member
on public.organizations for select to authenticated
using (private.is_org_member(id));

drop policy if exists memberships_select_self_or_admin on public.organization_memberships;
create policy memberships_select_self_or_admin
on public.organization_memberships for select to authenticated
using (
  user_id = (select auth.uid())
  or private.is_org_admin(organization_id)
);

drop policy if exists services_member_read on public.services;
create policy services_member_read
on public.services for select to authenticated
using (private.is_org_member(organization_id));

drop policy if exists services_insert_admin on public.services;
create policy services_insert_admin
on public.services for insert to authenticated
with check (private.is_org_admin(organization_id));

drop policy if exists services_update_admin on public.services;
create policy services_update_admin
on public.services for update to authenticated
using (private.is_org_admin(organization_id))
with check (private.is_org_admin(organization_id));

drop policy if exists services_delete_admin on public.services;
create policy services_delete_admin
on public.services for delete to authenticated
using (private.is_org_admin(organization_id));

drop policy if exists availability_rules_select_member on public.availability_rules;
create policy availability_rules_select_member
on public.availability_rules for select to authenticated
using (private.is_org_member(organization_id));

drop policy if exists availability_rules_insert_admin_or_owner_therapist on public.availability_rules;
create policy availability_rules_insert_admin_or_owner_therapist
on public.availability_rules for insert to authenticated
with check (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

drop policy if exists availability_rules_update_admin_or_owner_therapist on public.availability_rules;
create policy availability_rules_update_admin_or_owner_therapist
on public.availability_rules for update to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
)
with check (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

drop policy if exists availability_rules_delete_admin_or_owner_therapist on public.availability_rules;
create policy availability_rules_delete_admin_or_owner_therapist
on public.availability_rules for delete to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

drop policy if exists availability_exceptions_select_member on public.availability_exceptions;
create policy availability_exceptions_select_member
on public.availability_exceptions for select to authenticated
using (private.is_org_member(organization_id));

drop policy if exists availability_exceptions_insert_admin_or_owner_therapist on public.availability_exceptions;
create policy availability_exceptions_insert_admin_or_owner_therapist
on public.availability_exceptions for insert to authenticated
with check (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

drop policy if exists availability_exceptions_update_admin_or_owner_therapist on public.availability_exceptions;
create policy availability_exceptions_update_admin_or_owner_therapist
on public.availability_exceptions for update to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
)
with check (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

drop policy if exists availability_exceptions_delete_admin_or_owner_therapist on public.availability_exceptions;
create policy availability_exceptions_delete_admin_or_owner_therapist
on public.availability_exceptions for delete to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

drop policy if exists appointments_select_assigned_member on public.appointments;
create policy appointments_select_assigned_member
on public.appointments for select to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_member(organization_id)
  )
);

drop policy if exists appointments_update_assigned_member on public.appointments;
create policy appointments_update_assigned_member
on public.appointments for update to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_member(organization_id)
  )
)
with check (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_member(organization_id)
  )
);

-- Remove the old callable helper functions from the exposed public schema.
drop function if exists public.is_org_member(uuid);
drop function if exists public.is_org_admin(uuid);
drop function if exists public.is_org_therapist(uuid);
drop function if exists public.set_updated_at();
drop function if exists public.handle_new_user();

-- Preserve service details and price at booking time. If a service's price/name
-- changes later, historical appointment records must retain the original values.
alter table public.appointments
  add column if not exists service_name_snapshot text,
  add column if not exists duration_minutes smallint,
  add column if not exists price_amount numeric(10, 2),
  add column if not exists currency text not null default 'INR';

alter table public.appointments
  add constraint appointments_snapshot_values_check
  check (
    (duration_minutes is null or duration_minutes between 15 and 240)
    and (price_amount is null or price_amount >= 0)
    and currency ~ '^[A-Z]{3}$'
  );

comment on column public.appointments.service_name_snapshot is
  'Service name copied at booking time so later edits do not change historical records.';
comment on column public.appointments.duration_minutes is
  'Service duration copied at booking time.';
comment on column public.appointments.price_amount is
  'Agreed price copied at booking time; NULL is allowed for legacy/unpriced records.';
comment on column public.appointments.currency is
  'ISO 4217 currency snapshot copied at booking time.';

-- Backfill service details for appointments created before this migration.
-- For historic rows, this uses the current catalogue because no older price snapshot
-- exists to reconstruct the exact price charged at the time.
update public.appointments as appointment
set
  service_name_snapshot = service.name,
  duration_minutes = service.duration_minutes,
  price_amount = service.price_amount,
  currency = service.currency
from public.services as service
where service.id = appointment.service_id
  and service.organization_id = appointment.organization_id;

alter table public.appointments
  alter column service_name_snapshot set not null,
  alter column duration_minutes set not null;

-- Automatically preserve the service terms used when the booking is created.
-- Rescheduling recalculates its end from the saved duration, not a later catalogue edit.
create or replace function private.populate_appointment_service_snapshot()
returns trigger
language plpgsql
set search_path = ''
as $function$
declare
  service_row record;
  service_changed boolean := false;
begin
  if tg_op = 'INSERT' then
    service_changed := true;
  else
    service_changed :=
      new.service_id is distinct from old.service_id
      or new.organization_id is distinct from old.organization_id;
  end if;

  if service_changed then
    select
      service.name,
      service.session_mode,
      service.duration_minutes,
      service.price_amount,
      service.currency,
      service.buffer_before_minutes,
      service.buffer_after_minutes,
      service.is_active,
      service.is_publicly_bookable
    into service_row
    from public.services as service
    where service.id = new.service_id
      and service.organization_id = new.organization_id
    for share;

    if not found then
      raise exception 'The selected service does not belong to this practice.'
        using errcode = '23503';
    end if;

    if new.source = 'website'
       and (not service_row.is_active or not service_row.is_publicly_bookable) then
      raise exception 'This service is not currently available for online booking.'
        using errcode = '23514';
    end if;

    if service_row.session_mode <> 'both'
       and service_row.session_mode <> new.session_mode then
      raise exception 'The selected session mode is not supported by this service.'
        using errcode = '23514';
    end if;

    new.service_name_snapshot := service_row.name;
    new.duration_minutes := service_row.duration_minutes;
    new.price_amount := service_row.price_amount;
    new.currency := service_row.currency;
    new.buffer_before_minutes := service_row.buffer_before_minutes;
    new.buffer_after_minutes := service_row.buffer_after_minutes;
    new.ends_at := new.starts_at + make_interval(mins => service_row.duration_minutes);
  elsif tg_op = 'UPDATE' and new.starts_at is distinct from old.starts_at then
    new.ends_at := new.starts_at + make_interval(mins => old.duration_minutes);
  end if;

  return new;
end;
$function$;

drop trigger if exists set_appointments_service_snapshot on public.appointments;
create trigger set_appointments_service_snapshot
before insert or update of service_id, organization_id, starts_at
on public.appointments
for each row execute function private.populate_appointment_service_snapshot();

-- A held slot temporarily reserves the time while a client completes booking.
alter table public.appointments
  add column if not exists hold_expires_at timestamptz;

do $$
declare
  constraint_row record;
begin
  for constraint_row in
    select conname
    from pg_constraint
    where conrelid = 'public.appointments'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%status%'
  loop
    execute format(
      'alter table public.appointments drop constraint %I',
      constraint_row.conname
    );
  end loop;
end;
$$;

alter table public.appointments
  add constraint appointments_status_check
  check (status in ('held', 'requested', 'confirmed', 'cancelled', 'completed', 'no_show', 'expired'));

alter table public.appointments
  add constraint appointments_held_requires_expiry
  check (status <> 'held' or hold_expires_at is not null);

-- Materialise buffer-adjusted appointment boundaries as ordinary columns.
-- The exclusion index can now use an immutable tstzrange over stored values.
alter table public.appointments
  add column if not exists reservation_starts_at timestamptz,
  add column if not exists reservation_ends_at timestamptz;

update public.appointments
set
  reservation_starts_at = starts_at - make_interval(mins => buffer_before_minutes::integer),
  reservation_ends_at = ends_at + make_interval(mins => buffer_after_minutes::integer);

alter table public.appointments
  alter column reservation_starts_at set not null,
  alter column reservation_ends_at set not null;

alter table public.appointments
  add constraint appointments_reservation_window_check
  check (reservation_ends_at > reservation_starts_at);

-- The snapshot trigger is named earlier alphabetically and populates ends_at and
-- buffers first; this trigger then computes the final reservation boundaries.
drop trigger if exists z_set_appointment_reservation_window on public.appointments;
drop trigger if exists set_appointment_reservation_window on public.appointments;
drop function if exists public.set_appointment_reservation_window();

create or replace function private.set_appointment_reservation_window()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  new.reservation_starts_at :=
    new.starts_at - make_interval(mins => new.buffer_before_minutes::integer);
  new.reservation_ends_at :=
    new.ends_at + make_interval(mins => new.buffer_after_minutes::integer);
  return new;
end;
$function$;

create trigger z_set_appointment_reservation_window
before insert or update of starts_at, ends_at, buffer_before_minutes, buffer_after_minutes
on public.appointments
for each row execute function private.set_appointment_reservation_window();

-- Rebuild the overlap guard so active holds reserve their slots too.
do $$
declare
  constraint_row record;
begin
  for constraint_row in
    select conname
    from pg_constraint
    where conrelid = 'public.appointments'::regclass
      and contype = 'x'
  loop
    execute format(
      'alter table public.appointments drop constraint %I',
      constraint_row.conname
    );
  end loop;
end;
$$;

alter table public.appointments
  add constraint appointments_no_overlapping_reservations
  exclude using gist (
    organization_id extensions.gist_uuid_ops with =,
    therapist_user_id extensions.gist_uuid_ops with =,
    tstzrange(reservation_starts_at, reservation_ends_at, '[)') with &&
  )
  where (status in ('held', 'requested', 'confirmed'));

create index if not exists appointments_expired_holds_idx
  on public.appointments (hold_expires_at)
  where status = 'held';

-- Internal expiry routine. The server-side booking workflow will call the
-- public wrapper below before availability checks and before creating a hold.
create or replace function private.expire_appointment_holds(target_organization_id uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  expired_count integer;
begin
  update public.appointments
  set status = 'expired'
  where status = 'held'
    and hold_expires_at <= now()
    and (
      target_organization_id is null
      or organization_id = target_organization_id
    );

  get diagnostics expired_count = row_count;
  return expired_count;
end;
$$;

-- Supabase server code will call this with a server-only service-role client.
-- Anon/authenticated users cannot execute it.
create or replace function public.expire_appointment_holds(target_organization_id uuid default null)
returns integer
language sql
security definer
set search_path = ''
as $$
  select private.expire_appointment_holds(target_organization_id);
$$;

revoke all on function private.is_org_member(uuid) from public, anon, authenticated;
revoke all on function private.is_org_admin(uuid) from public, anon, authenticated;
revoke all on function private.is_org_owner(uuid) from public, anon, authenticated;
revoke all on function private.is_org_therapist(uuid) from public, anon, authenticated;
revoke all on function private.set_updated_at() from public, anon, authenticated, service_role;
revoke all on function private.handle_new_user() from public, anon, authenticated, service_role;
revoke all on function private.prevent_last_active_owner_removal() from public, anon, authenticated, service_role;
revoke all on function private.populate_appointment_service_snapshot() from public, anon, authenticated, service_role;
revoke all on function private.set_appointment_reservation_window() from public, anon, authenticated, service_role;
revoke all on function private.expire_appointment_holds(uuid) from public, anon, authenticated, service_role;

grant execute on function private.is_org_member(uuid) to authenticated;
grant execute on function private.is_org_admin(uuid) to authenticated;
grant execute on function private.is_org_owner(uuid) to authenticated;
grant execute on function private.is_org_therapist(uuid) to authenticated;

revoke all on function public.expire_appointment_holds(uuid) from public, anon, authenticated;
grant execute on function public.expire_appointment_holds(uuid) to service_role;

commit;
