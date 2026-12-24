insert into public.organizations (name, slug)
values ('Mukalp Healing', 'mukalp-healing')
on conflict (slug) do nothing;

insert into public.organization_memberships
    (organization_id, user_id, role)
select id, '7f405104-b1e3-4fec-8364-2de277ce1ff2'::uuid, 'owner'
from public.organizations
where slug = 'mukalp-healing'
on conflict (organization_id, user_id)
do update set role = 'owner', is_active = true;