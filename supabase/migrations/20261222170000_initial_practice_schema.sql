-- Mukalp Healing: initial practice-management schema.
-- This migration stores administrative booking data only.
-- Do not add counselling notes, diagnoses or clinical records to these tables.

begin;

create extension if not exists btree_gist with schema extensions;

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  timezone text not null default 'Asia/Kolkata',
  currency text not null default 'INR' check (currency ~ '^[A-Z]{3}$'),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default 'New user',
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.organization_memberships (
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('owner', 'admin', 'therapist')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

create table public.services (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  slug text not null,
  description text,
  session_mode text not null check (session_mode in ('online', 'in_person', 'both')),
  duration_minutes smallint not null check (duration_minutes between 15 and 240),
  buffer_before_minutes smallint not null default 0 check (buffer_before_minutes between 0 and 120),
  buffer_after_minutes smallint not null default 0 check (buffer_after_minutes between 0 and 120),
  price_amount numeric(10, 2) check (price_amount is null or price_amount >= 0),
  currency text not null default 'INR' check (currency ~ '^[A-Z]{3}$'),
  is_active boolean not null default true,
  is_publicly_bookable boolean not null default false,
  display_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, slug),
  unique (organization_id, id)
);

create table public.availability_rules (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  therapist_user_id uuid not null,
  day_of_week smallint not null check (day_of_week between 0 and 6),
  starts_at time not null,
  ends_at time not null,
  effective_from date not null default current_date,
  effective_until date,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check (effective_until is null or effective_until >= effective_from),
  foreign key (organization_id, therapist_user_id)
    references public.organization_memberships (organization_id, user_id)
    on delete cascade
);

create table public.availability_exceptions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  therapist_user_id uuid not null,
  exception_type text not null check (exception_type in ('blocked', 'extra_availability')),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  foreign key (organization_id, therapist_user_id)
    references public.organization_memberships (organization_id, user_id)
    on delete cascade
);

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  service_id uuid not null,
  therapist_user_id uuid not null,
  client_name text not null check (length(trim(client_name)) between 1 and 120),
  client_email text check (client_email is null or length(trim(client_email)) <= 254),
  client_phone text check (client_phone is null or length(trim(client_phone)) between 7 and 30),
  session_mode text not null check (session_mode in ('online', 'in_person')),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  buffer_before_minutes smallint not null default 0 check (buffer_before_minutes between 0 and 120),
  buffer_after_minutes smallint not null default 0 check (buffer_after_minutes between 0 and 120),
  -- Precomputed boundaries keep the GiST exclusion expression immutable.
  reservation_starts_at timestamptz not null,
  reservation_ends_at timestamptz not null,
  status text not null default 'requested'
    check (status in ('requested', 'confirmed', 'cancelled', 'completed', 'no_show')),
  source text not null default 'website' check (source in ('website', 'admin')),
  consented_at timestamptz not null,
  consent_policy_version text not null,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check (reservation_ends_at > reservation_starts_at),
  check (client_email is not null or client_phone is not null),
  foreign key (organization_id, service_id)
    references public.services (organization_id, id)
    on delete restrict,
  foreign key (organization_id, therapist_user_id)
    references public.organization_memberships (organization_id, user_id)
    on delete restrict,
  -- The database, not the UI, is the final guard against concurrent double-booking.
  -- Requested and confirmed appointments reserve the slot until cancelled/completed.
  exclude using gist (
    organization_id extensions.gist_uuid_ops with =,
    therapist_user_id extensions.gist_uuid_ops with =,
    tstzrange(reservation_starts_at, reservation_ends_at, '[)') with &&
  ) where (status in ('requested', 'confirmed'))
);

-- Timestamp arithmetic runs in a trigger, not in the index expression.
create or replace function public.set_appointment_reservation_window()
returns trigger
language plpgsql
set search_path = ''
as $
begin
  new.reservation_starts_at :=
    new.starts_at - make_interval(mins => new.buffer_before_minutes::integer);
  new.reservation_ends_at :=
    new.ends_at + make_interval(mins => new.buffer_after_minutes::integer);
  return new;
end;
$;

create trigger z_set_appointment_reservation_window
before insert or update of starts_at, ends_at, buffer_before_minutes, buffer_after_minutes
on public.appointments
for each row execute function public.set_appointment_reservation_window();

create index services_public_listing_idx
  on public.services (organization_id, display_order)
  where (is_active and is_publicly_bookable);

create index availability_rules_lookup_idx
  on public.availability_rules (organization_id, therapist_user_id, day_of_week)
  where is_active;

create index availability_exceptions_lookup_idx
  on public.availability_exceptions (organization_id, therapist_user_id, starts_at, ends_at);

create index appointments_org_start_idx
  on public.appointments (organization_id, starts_at);

create index appointments_therapist_start_idx
  on public.appointments (therapist_user_id, starts_at);

create index appointments_org_status_start_idx
  on public.appointments (organization_id, status, starts_at);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create or replace function public.handle_new_user()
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

create or replace function public.is_org_member(target_organization_id uuid)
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

create or replace function public.is_org_admin(target_organization_id uuid)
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

create or replace function public.is_org_therapist(target_organization_id uuid)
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

create trigger set_organizations_updated_at
before update on public.organizations
for each row execute function public.set_updated_at();

create trigger set_profiles_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

create trigger set_memberships_updated_at
before update on public.organization_memberships
for each row execute function public.set_updated_at();

create trigger set_services_updated_at
before update on public.services
for each row execute function public.set_updated_at();

create trigger set_availability_rules_updated_at
before update on public.availability_rules
for each row execute function public.set_updated_at();

create trigger set_availability_exceptions_updated_at
before update on public.availability_exceptions
for each row execute function public.set_updated_at();

create trigger set_appointments_updated_at
before update on public.appointments
for each row execute function public.set_updated_at();

create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- RLS is enabled on every application table.
alter table public.organizations enable row level security;
alter table public.profiles enable row level security;
alter table public.organization_memberships enable row level security;
alter table public.services enable row level security;
alter table public.availability_rules enable row level security;
alter table public.availability_exceptions enable row level security;
alter table public.appointments enable row level security;

-- Remove inherited/default table access, then grant only what the MVP needs.
revoke all on table
  public.organizations,
  public.profiles,
  public.organization_memberships,
  public.services,
  public.availability_rules,
  public.availability_exceptions,
  public.appointments
from anon, authenticated;

grant select on public.organizations to authenticated;
grant select, update (full_name, phone) on public.profiles to authenticated;
grant select, insert, update on public.organization_memberships to authenticated;
grant select on public.services to anon, authenticated;
grant insert, update, delete on public.services to authenticated;
grant select, insert, update, delete on public.availability_rules to authenticated;
grant select, insert, update, delete on public.availability_exceptions to authenticated;
grant select on public.appointments to authenticated;
grant update (status, starts_at, ends_at) on public.appointments to authenticated;

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.set_appointment_reservation_window() from public, anon, authenticated;
revoke all on function public.is_org_member(uuid) from public, anon, authenticated;
revoke all on function public.is_org_admin(uuid) from public, anon, authenticated;
revoke all on function public.is_org_therapist(uuid) from public, anon, authenticated;

grant execute on function public.is_org_member(uuid) to authenticated;
grant execute on function public.is_org_admin(uuid) to authenticated;
grant execute on function public.is_org_therapist(uuid) to authenticated;

-- Profiles: each signed-in user can see and edit only their own basic profile.
create policy profiles_select_own
on public.profiles for select to authenticated
using (id = (select auth.uid()));

create policy profiles_update_own
on public.profiles for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

-- Organisation and membership data is restricted to members.
create policy organizations_select_member
on public.organizations for select to authenticated
using (public.is_org_member(id));

create policy memberships_select_self_or_admin
on public.organization_memberships for select to authenticated
using (
  user_id = (select auth.uid())
  or public.is_org_admin(organization_id)
);

create policy memberships_insert_admin
on public.organization_memberships for insert to authenticated
with check (public.is_org_admin(organization_id));

create policy memberships_update_admin
on public.organization_memberships for update to authenticated
using (public.is_org_admin(organization_id))
with check (public.is_org_admin(organization_id));

-- Public visitors may read only services explicitly marked as bookable.
create policy services_public_read
on public.services for select to anon, authenticated
using (is_active and is_publicly_bookable);

create policy services_member_read
on public.services for select to authenticated
using (public.is_org_member(organization_id));

create policy services_insert_admin
on public.services for insert to authenticated
with check (public.is_org_admin(organization_id));

create policy services_update_admin
on public.services for update to authenticated
using (public.is_org_admin(organization_id))
with check (public.is_org_admin(organization_id));

create policy services_delete_admin
on public.services for delete to authenticated
using (public.is_org_admin(organization_id));

-- Availability is visible only to signed-in practice members.
create policy availability_rules_select_member
on public.availability_rules for select to authenticated
using (public.is_org_member(organization_id));

create policy availability_rules_insert_admin_or_owner_therapist
on public.availability_rules for insert to authenticated
with check (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
);

create policy availability_rules_update_admin_or_owner_therapist
on public.availability_rules for update to authenticated
using (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
)
with check (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
);

create policy availability_rules_delete_admin_or_owner_therapist
on public.availability_rules for delete to authenticated
using (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
);

create policy availability_exceptions_select_member
on public.availability_exceptions for select to authenticated
using (public.is_org_member(organization_id));

create policy availability_exceptions_insert_admin_or_owner_therapist
on public.availability_exceptions for insert to authenticated
with check (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
);

create policy availability_exceptions_update_admin_or_owner_therapist
on public.availability_exceptions for update to authenticated
using (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
)
with check (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
);

create policy availability_exceptions_delete_admin_or_owner_therapist
on public.availability_exceptions for delete to authenticated
using (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_therapist(organization_id)
  )
);

-- Appointment rows contain personal contact data. They are never public.
-- Browser clients cannot create or delete appointments directly; public booking
-- will be implemented through a validated server-side booking operation.
create policy appointments_select_assigned_member
on public.appointments for select to authenticated
using (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_member(organization_id)
  )
);

create policy appointments_update_assigned_member
on public.appointments for update to authenticated
using (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_member(organization_id)
  )
)
with check (
  public.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and public.is_org_member(organization_id)
  )
);

commit;
