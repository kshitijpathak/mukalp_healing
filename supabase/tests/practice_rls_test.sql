begin;

create extension if not exists pgtap with schema extensions;

set local search_path = public, extensions;

select plan(22);

-- Deterministic test identities. Supabase's auth.users trigger creates profiles.
insert into auth.users (id, email) values
  ('10000000-0000-4000-8000-000000000001', 'owner@mukalp.test'),
  ('10000000-0000-4000-8000-000000000002', 'admin@mukalp.test'),
  ('10000000-0000-4000-8000-000000000003', 'therapist-one@mukalp.test'),
  ('10000000-0000-4000-8000-000000000004', 'therapist-two@mukalp.test'),
  ('10000000-0000-4000-8000-000000000005', 'outside-user@mukalp.test');

insert into public.organizations (id, name, slug)
values ('20000000-0000-4000-8000-000000000001', 'Mukalp Test Practice', 'mukalp-test-practice');

insert into public.organization_memberships (organization_id, user_id, role)
values
  ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'owner'),
  ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002', 'admin'),
  ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000003', 'therapist'),
  ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000004', 'therapist');

insert into public.services (
  id, organization_id, name, slug, session_mode, duration_minutes,
  price_amount, currency, is_active, is_publicly_bookable
)
values
  ('30000000-0000-4000-8000-000000000001',
   '20000000-0000-4000-8000-000000000001',
   'Public Session', 'public-session', 'both', 50, 1000, 'INR', true, true),
  ('30000000-0000-4000-8000-000000000002',
   '20000000-0000-4000-8000-000000000001',
   'Draft Session', 'draft-session', 'online', 50, 1200, 'INR', true, false);

insert into public.appointments (
  id, organization_id, service_id, therapist_user_id,
  client_name, client_email, session_mode, starts_at, ends_at,
  status, consented_at, consent_policy_version,
  service_name_snapshot, duration_minutes, price_amount, currency
)
values
  ('40000000-0000-4000-8000-000000000001',
   '20000000-0000-4000-8000-000000000001',
   '30000000-0000-4000-8000-000000000001',
   '10000000-0000-4000-8000-000000000003',
   'Test Client One', 'client-one@mukalp.test', 'online',
   '2030-01-08 09:00:00+00', '2030-01-08 09:50:00+00',
   'requested', now(), 'test-v1',
   'Public Session', 50, 1000, 'INR'),
  ('40000000-0000-4000-8000-000000000002',
   '20000000-0000-4000-8000-000000000001',
   '30000000-0000-4000-8000-000000000001',
   '10000000-0000-4000-8000-000000000004',
   'Test Client Two', 'client-two@mukalp.test', 'online',
   '2030-01-08 09:00:00+00', '2030-01-08 09:50:00+00',
   'confirmed', now(), 'test-v1',
   'Public Session', 50, 1000, 'INR');

-- RLS is enabled on every application table.
select ok(
  (
    select bool_and(c.relrowsecurity)
    from pg_class as c
    join pg_namespace as n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname = any(array[
        'organizations', 'profiles', 'organization_memberships', 'services',
        'availability_rules', 'availability_exceptions', 'appointments'
      ])
  ),
  'RLS is enabled on all application tables'
);

select ok(
  not has_table_privilege('anon', 'public.appointments', 'SELECT'),
  'anonymous visitors have no SELECT privilege on appointments'
);

select ok(
  has_table_privilege('anon', 'public.services', 'SELECT'),
  'anonymous visitors can query the services listing'
);

set local role anon;

select results_eq(
  $$select name::text from public.services order by name$$,
  array['Public Session']::text[],
  'anonymous visitors see only publicly bookable services'
);

reset role;

set local role authenticated;
set local request.jwt.claim.sub = '10000000-0000-4000-8000-000000000002';
select lives_ok($$insert into public.services (organization_id,name,slug,session_mode,duration_minutes,is_active,is_publicly_bookable) values ('20000000-0000-4000-8000-000000000001','Admin Test Service','admin-test-service','online',45,true,false)$$, 'an admin can create a private service');
select lives_ok($$update public.services set description = 'Updated description', is_publicly_bookable = true where slug = 'admin-test-service'$$, 'an admin can edit service details and visibility');
select is((select description from public.services where slug = 'admin-test-service'), 'Updated description'::text, 'service description persists');
select lives_ok($$update public.services set is_active = false where slug = 'admin-test-service'$$, 'an admin can deactivate a service');
reset role;
set local role anon;
select is_empty($$select id from public.services where slug = 'admin-test-service'$$, 'anonymous visitors cannot see an inactive service');
reset role;

select ok(
  not exists (
    select 1
    from pg_proc as p
    join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('is_org_member', 'is_org_admin', 'is_org_owner', 'is_org_therapist')
  ),
  'authorization helper functions are not exposed in the public schema'
);

select ok(
  not has_function_privilege('anon', 'public.expire_appointment_holds(uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.expire_appointment_holds(uuid)', 'EXECUTE'),
  'only the server-side service role can expire booking holds'
);

set local role authenticated;
set local request.jwt.claim.sub = '10000000-0000-4000-8000-000000000002';

select results_eq(
  $$select count(*)::bigint from public.appointments$$,
  array[2::bigint],
  'an organisation admin can see all appointments in their practice'
);

select is_empty(
  $$
    update public.organization_memberships
    set role = 'owner'
    where organization_id = '20000000-0000-4000-8000-000000000001'
      and user_id = '10000000-0000-4000-8000-000000000002'
    returning role
  $$,
  'an admin cannot promote themselves to owner'
);

select lives_ok(
  $$insert into public.services (organization_id, name, slug, session_mode, duration_minutes) values ('20000000-0000-4000-8000-000000000001', 'Admin Navigation Check', 'admin-navigation-check', 'online', 45)$$,
  'admin can perform service management actions'
);

select throws_ok(
  $$
    insert into public.organization_memberships (organization_id, user_id, role)
    values (
      '20000000-0000-4000-8000-000000000001',
      '10000000-0000-4000-8000-000000000005',
      'owner'
    )
  $$,
  '42501',
  'new row violates row-level security policy for table "organization_memberships"',
  'an admin cannot grant an owner role to another user'
);

reset role;
set local role authenticated;
set local request.jwt.claim.sub = '10000000-0000-4000-8000-000000000003';

select throws_ok(
  $$insert into public.services (organization_id, name, slug, session_mode, duration_minutes) values ('20000000-0000-4000-8000-000000000001', 'Therapist Navigation Check', 'therapist-navigation-check', 'online', 45)$$,
  '42501', 'new row violates row-level security policy for table "services"',
  'therapist cannot perform admin-only service management actions'
);

select results_eq(
  $$select count(*)::bigint from public.appointments$$,
  array[1::bigint],
  'a therapist can see only appointments assigned to them'
);

reset role;
set local role authenticated;
set local request.jwt.claim.sub = '10000000-0000-4000-8000-000000000001';

select is_empty(
  $$
    update public.organization_memberships
    set role = 'admin'
    where organization_id = '20000000-0000-4000-8000-000000000001'
      and user_id = '10000000-0000-4000-8000-000000000001'
    returning role
  $$,
  'an owner cannot accidentally demote their own account through the membership UI'
);

reset role;

select throws_ok(
  $test$
    update public.organization_memberships
    set is_active = false
    where organization_id = '20000000-0000-4000-8000-000000000001'
      and user_id = '10000000-0000-4000-8000-000000000001'
  $test$,
  '23514',
  'An organisation must retain at least one active owner.',
  'the database prevents removal of the final active owner'
);

update public.services
set buffer_after_minutes = 10
where id = '30000000-0000-4000-8000-000000000001';

insert into public.appointments (
  id, organization_id, service_id, therapist_user_id,
  client_name, client_email, session_mode, starts_at, ends_at,
  status, consented_at, consent_policy_version
)
values (
  '40000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000001',
  '30000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000003',
  'Snapshot Client', 'snapshot@mukalp.test', 'online',
  '2030-01-08 11:00:00+00', '2030-01-08 11:01:00+00',
  'requested', now(), 'test-v1'
);

select results_eq(
  $test$
    select service_name_snapshot || ':' ||
      duration_minutes::text || ':' ||
      price_amount::text || ':' ||
      currency || ':' ||
      extract(epoch from (ends_at - starts_at))::integer::text
    from public.appointments
    where id = '40000000-0000-4000-8000-000000000003'
  $test$,
  array['Public Session:50:1000.00:INR:3000']::text[],
  'new appointments automatically snapshot service details and calculate duration'
);

select results_eq(
  $test$
    select extract(epoch from (reservation_ends_at - reservation_starts_at))::integer::text
    from public.appointments
    where id = '40000000-0000-4000-8000-000000000003'
  $test$,
  array['3600']::text[],
  'the reservation window includes the ten-minute service buffer'
);

update public.services
set price_amount = 2500
where id = '30000000-0000-4000-8000-000000000001';

select results_eq(
  $test$
    select price_amount::text
    from public.appointments
    where id = '40000000-0000-4000-8000-000000000003'
  $test$,
  array['1000.00']::text[],
  'later service price changes do not rewrite historical appointment prices'
);

select throws_ok(
  $test$
    insert into public.appointments (
      organization_id, service_id, therapist_user_id,
      client_name, client_email, session_mode, starts_at, ends_at,
      status, consented_at, consent_policy_version
    )
    values (
      '20000000-0000-4000-8000-000000000001',
      '30000000-0000-4000-8000-000000000001',
      '10000000-0000-4000-8000-000000000003',
      'Overlapping Client', 'overlap@mukalp.test', 'online',
      '2030-01-08 09:30:00+00', '2030-01-08 10:20:00+00',
      'requested', now(), 'test-v1'
    )
  $test$,
  '23P01',
  'conflicting key value violates exclusion constraint "appointments_no_overlapping_reservations"',
  'the database rejects overlapping reservations for the same therapist'
);

select * from finish();

rollback;
