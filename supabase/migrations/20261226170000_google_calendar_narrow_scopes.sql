-- Require the exact narrow scope pair used by the therapist-owned calendar flow.
begin;

create or replace function public.save_google_calendar_connection(
  p_organization_id uuid,
  p_therapist_user_id uuid,
  p_calendar_id text,
  p_granted_scopes text[],
  p_refresh_token text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_connection_id uuid;
  v_secret_id uuid;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only the server may manage calendar credentials.'
      using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.organization_memberships as membership
    join public.organizations as organization
      on organization.id = membership.organization_id
    where membership.organization_id = p_organization_id
      and membership.user_id = p_therapist_user_id
      and membership.role in ('owner', 'therapist')
      and membership.is_active
      and organization.is_active
  ) then
    raise exception 'Active owner or therapist membership is required.'
      using errcode = '42501';
  end if;

  if p_calendar_id is null or length(trim(p_calendar_id)) not between 1 and 512 then
    raise exception 'A valid calendar ID is required.' using errcode = '22023';
  end if;

  if not coalesce(
    p_granted_scopes @> array[
      'https://www.googleapis.com/auth/calendar.freebusy',
      'https://www.googleapis.com/auth/calendar.events.owned'
    ]::text[],
    false
  ) then
    raise exception 'The required Google Calendar scopes were not granted.'
      using errcode = '22023';
  end if;

  insert into public.therapist_calendar_connections (
    organization_id,
    therapist_user_id,
    provider,
    calendar_id,
    granted_scopes,
    status,
    last_error_code
  ) values (
    p_organization_id,
    p_therapist_user_id,
    'google',
    p_calendar_id,
    p_granted_scopes,
    'connected',
    null
  )
  on conflict (organization_id, therapist_user_id, provider)
  do update set
    calendar_id = excluded.calendar_id,
    granted_scopes = excluded.granted_scopes,
    status = 'connected',
    last_error_code = null
  returning id into v_connection_id;

  select secret_mapping.vault_secret_id
  into v_secret_id
  from private.calendar_connection_secrets as secret_mapping
  where secret_mapping.connection_id = v_connection_id
  for update;

  if nullif(trim(p_refresh_token), '') is not null then
    if v_secret_id is null then
      v_secret_id := vault.create_secret(
        p_refresh_token,
        'google-calendar-refresh-' || v_connection_id::text,
        'Google Calendar refresh token for a therapist connection'
      );

      insert into private.calendar_connection_secrets (connection_id, vault_secret_id)
      values (v_connection_id, v_secret_id);
    else
      perform vault.update_secret(v_secret_id, p_refresh_token);
    end if;
  elsif v_secret_id is null then
    raise exception 'Google did not return a refresh token for this connection.'
      using errcode = '22023';
  end if;

  return v_connection_id;
end;
$function$;

commit;
