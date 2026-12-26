-- Tenant-safe Google Calendar metadata and durable appointment sync intent.
-- OAuth, Google API calls, booking workflows and workers are intentionally
-- implemented outside this migration.

begin;

-- Supabase Vault stores encrypted secrets in vault.secrets. The API schema list
-- intentionally excludes vault; anon/authenticated also receive no schema usage.
create extension if not exists supabase_vault with schema vault;

-- Recurring rules may overlap only if either their effective dates or their
-- local-time intervals do not overlap. One rule remains a same-day interval.
alter table public.availability_rules
  add constraint availability_rules_no_overlapping_windows
  exclude using gist (
    organization_id extensions.gist_uuid_ops with =,
    therapist_user_id extensions.gist_uuid_ops with =,
    day_of_week extensions.gist_int2_ops with =,
    daterange(effective_from, effective_until, '[]') with &&,
    tsrange(
      date '2000-01-01' + starts_at,
      date '2000-01-01' + ends_at,
      '[)'
    ) with &&
  ) where (is_active);

create index availability_rules_therapist_effective_idx
  on public.availability_rules
    (organization_id, therapist_user_id, day_of_week, effective_from, effective_until)
  where is_active;

-- Composite keys let integration rows prove the appointment tenant and
-- therapist match the referenced appointment.
alter table public.appointments
  add constraint appointments_id_org_therapist_unique
  unique (id, organization_id, therapist_user_id);

create table public.therapist_calendar_connections (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  therapist_user_id uuid not null,
  provider text not null default 'google' check (provider = 'google'),
  calendar_id text not null check (length(trim(calendar_id)) between 1 and 512),
  granted_scopes text[] not null default array[]::text[],
  status text not null default 'pending'
    check (status in ('pending', 'connected', 'reauthorization_required', 'disconnected', 'error')),
  last_successful_sync_at timestamptz,
  last_error_code text check (last_error_code is null or length(last_error_code) <= 100),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, therapist_user_id, provider),
  unique (id, organization_id, therapist_user_id),
  foreign key (organization_id, therapist_user_id)
    references public.organization_memberships (organization_id, user_id)
    on delete cascade
);

create trigger set_calendar_connections_updated_at
before update on public.therapist_calendar_connections
for each row execute function private.set_updated_at();

create table private.calendar_connection_secrets (
  connection_id uuid primary key
    references public.therapist_calendar_connections (id) on delete cascade,
  vault_secret_id uuid not null unique
    references vault.secrets (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table private.calendar_sync_state (
  connection_id uuid primary key
    references public.therapist_calendar_connections (id) on delete cascade,
  incremental_sync_token text,
  channel_id text,
  channel_resource_id text,
  channel_token text,
  channel_expires_at timestamptz,
  updated_at timestamptz not null default now(),
  check (
    (channel_id is null and channel_resource_id is null and channel_expires_at is null)
    or (channel_id is not null and channel_resource_id is not null and channel_expires_at is not null)
  )
);

create table public.calendar_event_mappings (
  id uuid primary key default gen_random_uuid(),
  connection_id uuid not null,
  organization_id uuid not null,
  therapist_user_id uuid not null,
  appointment_id uuid,
  calendar_id text not null check (length(trim(calendar_id)) between 1 and 512),
  provider_event_id text not null check (length(trim(provider_event_id)) between 1 and 1024),
  etag text,
  direction text not null check (direction in ('external', 'platform')),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  is_cancelled boolean not null default false,
  blocks_availability boolean not null default true,
  provider_updated_at timestamptz,
  last_synced_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  unique (connection_id, calendar_id, provider_event_id),
  unique (id, organization_id, therapist_user_id),
  foreign key (connection_id, organization_id, therapist_user_id)
    references public.therapist_calendar_connections (id, organization_id, therapist_user_id)
    on delete cascade,
  foreign key (organization_id, therapist_user_id)
    references public.organization_memberships (organization_id, user_id)
    on delete cascade,
  foreign key (appointment_id, organization_id, therapist_user_id)
    references public.appointments (id, organization_id, therapist_user_id)
    on delete cascade
);

create index calendar_event_mappings_busy_window_idx
  on public.calendar_event_mappings
    (organization_id, therapist_user_id, starts_at, ends_at)
  where not is_cancelled and blocks_availability;

create index calendar_event_mappings_appointment_idx
  on public.calendar_event_mappings (organization_id, appointment_id)
  where appointment_id is not null;

create trigger set_calendar_event_mappings_updated_at
before update on public.calendar_event_mappings
for each row execute function private.set_updated_at();

create table public.calendar_sync_outbox (
  id uuid primary key default gen_random_uuid(),
  connection_id uuid not null,
  organization_id uuid not null,
  therapist_user_id uuid not null,
  appointment_id uuid not null,
  appointment_version integer not null check (appointment_version > 0),
  operation text not null check (operation in ('create', 'update', 'cancel')),
  idempotency_key text not null unique check (length(trim(idempotency_key)) between 1 and 200),
  status text not null default 'pending'
    check (status in ('pending', 'processing', 'retry', 'succeeded', 'dead')),
  attempt_count integer not null default 0 check (attempt_count >= 0),
  available_at timestamptz not null default now(),
  lease_expires_at timestamptz,
  last_error_code text check (last_error_code is null or length(last_error_code) <= 100),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (connection_id, appointment_id, appointment_version, operation),
  foreign key (connection_id, organization_id, therapist_user_id)
    references public.therapist_calendar_connections (id, organization_id, therapist_user_id)
    on delete cascade,
  foreign key (appointment_id, organization_id, therapist_user_id)
    references public.appointments (id, organization_id, therapist_user_id)
    on delete cascade,
  check ((status = 'processing') = (lease_expires_at is not null))
);

create index calendar_sync_outbox_claim_idx
  on public.calendar_sync_outbox (available_at, created_at)
  where status in ('pending', 'retry');

create index calendar_sync_outbox_expired_lease_idx
  on public.calendar_sync_outbox (lease_expires_at)
  where status = 'processing';

create trigger set_calendar_sync_outbox_updated_at
before update on public.calendar_sync_outbox
for each row execute function private.set_updated_at();

alter table public.therapist_calendar_connections enable row level security;
alter table public.calendar_event_mappings enable row level security;
alter table public.calendar_sync_outbox enable row level security;
alter table private.calendar_connection_secrets enable row level security;
alter table private.calendar_sync_state enable row level security;

create policy calendar_connections_read_scoped
on public.therapist_calendar_connections for select to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

create policy calendar_event_mappings_read_scoped
on public.calendar_event_mappings for select to authenticated
using (
  private.is_org_admin(organization_id)
  or (
    therapist_user_id = (select auth.uid())
    and private.is_org_therapist(organization_id)
  )
);

-- Supabase Vault grants service_role server-side access. The vault schema is
-- absent from Data API config and has no anon/authenticated schema usage.
revoke all on table
  public.therapist_calendar_connections,
  public.calendar_event_mappings,
  public.calendar_sync_outbox,
  private.calendar_connection_secrets,
  private.calendar_sync_state
from anon, authenticated, service_role;

grant select on public.therapist_calendar_connections,
  public.calendar_event_mappings to authenticated;
grant usage on schema private to service_role;
grant all on public.therapist_calendar_connections,
  public.calendar_event_mappings,
  public.calendar_sync_outbox,
  private.calendar_connection_secrets,
  private.calendar_sync_state to service_role;

commit;
