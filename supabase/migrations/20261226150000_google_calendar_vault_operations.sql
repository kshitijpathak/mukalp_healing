-- Server-only operations for Google Calendar connection lifecycle.
-- The refresh token is accepted and returned only to a service_role caller.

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
      and membership.role = 'therapist'
      and membership.is_active
      and organization.is_active
  ) then
    raise exception 'Active therapist membership is required.'
      using errcode = '42501';
  end if;

  if p_calendar_id is null or length(trim(p_calendar_id)) not between 1 and 512 then
    raise exception 'A valid calendar ID is required.' using errcode = '22023';
  end if;

  if not coalesce(
    p_granted_scopes @> array['https://www.googleapis.com/auth/calendar.events']::text[],
    false
  ) then
    raise exception 'The required Google Calendar scope was not granted.'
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

create or replace function public.get_google_calendar_refresh_token(p_connection_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_refresh_token text;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only the server may access calendar credentials.'
      using errcode = '42501';
  end if;

  select decrypted.decrypted_secret
  into v_refresh_token
  from private.calendar_connection_secrets as secret_mapping
  join vault.decrypted_secrets as decrypted
    on decrypted.id = secret_mapping.vault_secret_id
  join public.therapist_calendar_connections as connection
    on connection.id = secret_mapping.connection_id
  where connection.id = p_connection_id
    and connection.provider = 'google'
    and connection.status <> 'disconnected';

  return v_refresh_token;
end;
$function$;

create or replace function public.disconnect_google_calendar_connection(p_connection_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_connection_id uuid;
  v_secret_id uuid;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only the server may disconnect calendar credentials.'
      using errcode = '42501';
  end if;

  select connection.id, secret_mapping.vault_secret_id
  into v_connection_id, v_secret_id
  from public.therapist_calendar_connections as connection
  left join private.calendar_connection_secrets as secret_mapping
    on secret_mapping.connection_id = connection.id
  where connection.id = p_connection_id
    and connection.provider = 'google'
  for update of connection;

  if v_connection_id is null then
    return;
  end if;

  if v_secret_id is not null then
    delete from vault.secrets where id = v_secret_id;
  end if;

  delete from private.calendar_sync_state where connection_id = v_connection_id;
  delete from public.calendar_event_mappings where connection_id = v_connection_id;

  update public.therapist_calendar_connections
  set
    status = 'disconnected',
    granted_scopes = array[]::text[],
    last_error_code = null
  where id = v_connection_id;
end;
$function$;

revoke all on function public.save_google_calendar_connection(uuid, uuid, text, text[], text)
  from public, anon, authenticated;
revoke all on function public.get_google_calendar_refresh_token(uuid)
  from public, anon, authenticated;
revoke all on function public.disconnect_google_calendar_connection(uuid)
  from public, anon, authenticated;

grant execute on function public.save_google_calendar_connection(uuid, uuid, text, text[], text)
  to service_role;
grant execute on function public.get_google_calendar_refresh_token(uuid)
  to service_role;
grant execute on function public.disconnect_google_calendar_connection(uuid)
  to service_role;

commit;
