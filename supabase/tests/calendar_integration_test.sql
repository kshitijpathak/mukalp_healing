begin;

create extension if not exists pgtap with schema extensions;

set local search_path = public, extensions;

select plan(18);

insert into auth.users (id, email) values
  ('11000000-0000-4000-8000-000000000001', 'calendar-owner@mukalp.test'),
  ('11000000-0000-4000-8000-000000000002', 'calendar-admin@mukalp.test'),
  ('11000000-0000-4000-8000-000000000003', 'calendar-therapist-one@mukalp.test'),
  ('11000000-0000-4000-8000-000000000004', 'calendar-therapist-two@mukalp.test'),
  ('11000000-0000-4000-8000-000000000005', 'calendar-outside@mukalp.test'),
  ('11000000-0000-4000-8000-000000000006', 'calendar-other-therapist@mukalp.test');

insert into public.organizations (id, name, slug) values
  ('22000000-0000-4000-8000-000000000001', 'Calendar Practice One', 'calendar-practice-one'),
  ('22000000-0000-4000-8000-000000000002', 'Calendar Practice Two', 'calendar-practice-two');

insert into public.organization_memberships (organization_id, user_id, role) values
  ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000001', 'owner'),
  ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000002', 'admin'),
  ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 'therapist'),
  ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000004', 'therapist'),
  ('22000000-0000-4000-8000-000000000002', '11000000-0000-4000-8000-000000000006', 'therapist');

insert into public.services (
  id, organization_id, name, slug, session_mode, duration_minutes,
  is_active, is_publicly_bookable
) values
  ('33000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', 'Calendar Test Session', 'calendar-test-session', 'online', 50, true, true),
  ('33000000-0000-4000-8000-000000000002', '22000000-0000-4000-8000-000000000002', 'Other Practice Session', 'other-practice-session', 'online', 50, true, true);

insert into public.appointments (
  id, organization_id, service_id, therapist_user_id,
  client_name, client_email, session_mode, starts_at, ends_at,
  status, consented_at, consent_policy_version
) values
  ('44000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', '33000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 'Calendar Client One', 'one@mukalp.test', 'online', '2031-01-08 09:00:00+00', '2031-01-08 09:50:00+00', 'confirmed', now(), 'test-v1'),
  ('44000000-0000-4000-8000-000000000002', '22000000-0000-4000-8000-000000000002', '33000000-0000-4000-8000-000000000002', '11000000-0000-4000-8000-000000000006', 'Calendar Client Two', 'two@mukalp.test', 'online', '2031-01-08 09:00:00+00', '2031-01-08 09:50:00+00', 'confirmed', now(), 'test-v1');

insert into public.therapist_calendar_connections (
  id, organization_id, therapist_user_id, calendar_id, status
) values
  ('55000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 'primary-one', 'connected'),
  ('55000000-0000-4000-8000-000000000002', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000004', 'primary-two', 'connected'),
  ('55000000-0000-4000-8000-000000000003', '22000000-0000-4000-8000-000000000002', '11000000-0000-4000-8000-000000000006', 'primary-other', 'connected');

insert into public.calendar_event_mappings (
  id, connection_id, organization_id, therapist_user_id,
  calendar_id, provider_event_id, direction, starts_at, ends_at
) values
  ('66000000-0000-4000-8000-000000000001', '55000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 'primary-one', 'google-event-one', 'external', '2031-01-08 11:00:00+00', '2031-01-08 12:00:00+00'),
  ('66000000-0000-4000-8000-000000000002', '55000000-0000-4000-8000-000000000002', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000004', 'primary-two', 'google-event-two', 'external', '2031-01-08 11:00:00+00', '2031-01-08 12:00:00+00');

insert into public.calendar_sync_outbox (
  id, connection_id, organization_id, therapist_user_id, appointment_id,
  appointment_version, operation, idempotency_key
) values (
  '77000000-0000-4000-8000-000000000001',
  '55000000-0000-4000-8000-000000000001',
  '22000000-0000-4000-8000-000000000001',
  '11000000-0000-4000-8000-000000000003',
  '44000000-0000-4000-8000-000000000001',
  1, 'create', 'calendar-create-appointment-one-v1'
);

select ok(
  (select bool_and(relrowsecurity) from pg_class where oid in (
    'public.therapist_calendar_connections'::regclass,
    'public.calendar_event_mappings'::regclass,
    'public.calendar_sync_outbox'::regclass,
    'private.calendar_connection_secrets'::regclass,
    'private.calendar_sync_state'::regclass
  )),
  'RLS is enabled on public calendar and private credential/state tables'
);

select ok(
  not has_schema_privilege('anon', 'vault', 'USAGE')
  and not has_schema_privilege('authenticated', 'vault', 'USAGE')
  and not has_table_privilege('authenticated', 'private.calendar_connection_secrets', 'SELECT')
  and not has_table_privilege('authenticated', 'private.calendar_sync_state', 'SELECT'),
  'client roles cannot access Vault or private OAuth/sync state'
);

select ok(
  not has_table_privilege('anon', 'public.calendar_sync_outbox', 'SELECT')
  and not has_table_privilege('authenticated', 'public.calendar_sync_outbox', 'SELECT')
  and has_table_privilege('service_role', 'public.calendar_sync_outbox', 'SELECT'),
  'only the trusted server role can access outbox rows'
);

select ok(
  not has_function_privilege('anon', 'public.save_google_calendar_connection(uuid,uuid,text,text[],text)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.save_google_calendar_connection(uuid,uuid,text,text[],text)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.get_google_calendar_refresh_token(uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.disconnect_google_calendar_connection(uuid)', 'EXECUTE')
  and has_function_privilege('service_role', 'public.save_google_calendar_connection(uuid,uuid,text,text[],text)', 'EXECUTE')
  and has_function_privilege('service_role', 'public.get_google_calendar_refresh_token(uuid)', 'EXECUTE')
  and has_function_privilege('service_role', 'public.disconnect_google_calendar_connection(uuid)', 'EXECUTE'),
  'Vault lifecycle RPCs are executable only by the server role'
);

set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000003';

select results_eq(
  $$select count(*)::bigint from public.therapist_calendar_connections$$,
  array[1::bigint],
  'a therapist can read their own connection only'
);

select results_eq(
  $$select count(*)::bigint from public.calendar_event_mappings$$,
  array[1::bigint],
  'a therapist can read only their own event mappings'
);

select throws_ok(
  $$insert into public.therapist_calendar_connections (organization_id, therapist_user_id, calendar_id) values ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 'client-write')$$,
  '42501',
  'permission denied for table therapist_calendar_connections',
  'therapists cannot write OAuth connection metadata directly'
);

reset role;
set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000002';

select results_eq(
  $$select count(*)::bigint from public.therapist_calendar_connections$$,
  array[2::bigint],
  'an organisation admin can read connection metadata for therapists in their organisation'
);

reset role;
set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000005';

select is_empty(
  $$select id from public.therapist_calendar_connections$$,
  'a non-member cannot read any organisation calendar connection'
);

reset role;
set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000006';

select results_eq(
  $$select count(*)::bigint from public.therapist_calendar_connections$$,
  array[1::bigint],
  'a therapist in another organisation sees only their own tenant connection'
);

reset role;

select throws_ok(
  $$insert into public.calendar_event_mappings (connection_id, organization_id, therapist_user_id, calendar_id, provider_event_id, direction, starts_at, ends_at) values ('55000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 'primary-one', 'google-event-one', 'external', '2031-01-09 09:00+00', '2031-01-09 10:00+00')$$,
  '23505',
  'duplicate key value violates unique constraint "calendar_event_mappings_connection_id_calendar_id_provider__key"',
  'duplicate provider event mappings are rejected'
);

select throws_ok(
  $$insert into public.calendar_event_mappings (connection_id, organization_id, therapist_user_id, calendar_id, provider_event_id, direction, starts_at, ends_at) values ('55000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000002', '11000000-0000-4000-8000-000000000006', 'primary-one', 'cross-tenant-event', 'external', '2031-01-09 09:00+00', '2031-01-09 10:00+00')$$,
  '23503',
  'insert or update on table "calendar_event_mappings" violates foreign key constraint "calendar_event_mappings_connection_id_organization_id_ther_fkey"',
  'event mappings cannot cross the connection tenant or therapist boundary'
);

select throws_ok(
  $$insert into public.calendar_sync_outbox (connection_id, organization_id, therapist_user_id, appointment_id, appointment_version, operation, idempotency_key) values ('55000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', '44000000-0000-4000-8000-000000000001', 2, 'update', 'calendar-create-appointment-one-v1')$$,
  '23505',
  'duplicate key value violates unique constraint "calendar_sync_outbox_idempotency_key_key"',
  'the outbox rejects a repeated idempotency key'
);

select throws_ok(
  $$insert into public.calendar_sync_outbox (connection_id, organization_id, therapist_user_id, appointment_id, appointment_version, operation, idempotency_key) values ('55000000-0000-4000-8000-000000000001', '22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', '44000000-0000-4000-8000-000000000001', 1, 'create', 'calendar-create-appointment-one-v1-duplicate')$$,
  '23505',
  'duplicate key value violates unique constraint "calendar_sync_outbox_connection_id_appointment_id_appointme_key"',
  'the outbox rejects duplicate appointment-version operations'
);

insert into public.availability_rules (
  organization_id, therapist_user_id, day_of_week, starts_at, ends_at,
  effective_from, effective_until
) values (
  '22000000-0000-4000-8000-000000000001',
  '11000000-0000-4000-8000-000000000003', 1, '09:00', '12:00',
  '2032-01-01', '2032-01-31'
);

select throws_ok(
  $$insert into public.availability_rules (organization_id, therapist_user_id, day_of_week, starts_at, ends_at, effective_from, effective_until) values ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 1, '11:00', '13:00', '2032-01-15', '2032-02-15')$$,
  '23P01',
  'conflicting key value violates exclusion constraint "availability_rules_no_overlapping_windows"',
  'recurring rules are rejected when both date and local-time windows overlap'
);

select lives_ok(
  $$insert into public.availability_rules (organization_id, therapist_user_id, day_of_week, starts_at, ends_at, effective_from, effective_until) values ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 1, '09:00', '12:00', '2032-02-01', '2032-02-28')$$,
  'same local hours are allowed for disjoint effective dates'
);

select lives_ok(
  $$insert into public.availability_rules (organization_id, therapist_user_id, day_of_week, starts_at, ends_at, effective_from, effective_until) values ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 1, '13:00', '14:00', '2032-01-01', '2032-01-31')$$,
  'disjoint local hours are allowed for overlapping effective dates'
);

select lives_ok(
  $$insert into public.availability_rules (organization_id, therapist_user_id, day_of_week, starts_at, ends_at, effective_from, effective_until, is_active) values ('22000000-0000-4000-8000-000000000001', '11000000-0000-4000-8000-000000000003', 1, '10:00', '11:00', '2032-01-01', '2032-01-31', false)$$,
  'inactive historical rules do not block active recurring availability'
);

select * from finish();

rollback;
