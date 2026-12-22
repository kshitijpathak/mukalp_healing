# Supabase setup

This project keeps database changes in SQL migrations under `supabase/migrations`. Do not create production schema changes only by clicking around in the Dashboard; keep the migration files in GitHub as the source of truth.

## 1. Create a development project

1. Create a Supabase project in the Supabase Dashboard.
2. Choose **Mumbai (ap-south-1)** for the development database region.
3. Save the database password somewhere secure.
4. In the project dashboard, open **Connect** and copy:
   - Project URL
   - Publishable key (the key beginning with `sb_publishable_`)
5. Keep this as a development/test project. Do not put real counselling notes, diagnoses or clinical records in this MVP database.

## 2. Apply the migration

From the repository root, open a terminal. If the Supabase CLI has not been initialized in this repo yet, run:

```powershell
npx supabase init
```

This creates `supabase/config.toml`. Do not run it again if that file already exists.

Then authenticate and link the local repository to the development project:

```powershell
npx supabase login
npx supabase link --project-ref YOUR_PROJECT_REF
npx supabase db push --dry-run
npx supabase db push
```

The project ref is the identifier in the Supabase Dashboard URL:
`https://supabase.com/dashboard/project/YOUR_PROJECT_REF`.

Review the dry-run output before running the final `db push`. The migration creates the initial tables, indexes, triggers, overlap constraint and Row Level Security policies.

## 3. Create the first owner account

Do not enable unrestricted public sign-up for the therapist dashboard.

1. In Supabase Dashboard, open **Authentication → Users** and create/invite the therapist's account.
2. Copy the new user's UUID from the Users screen.
3. Open **SQL Editor** and run the following, replacing the UUID.

```sql
insert into public.organizations (name, slug)
values ('Mukalp Healing', 'mukalp-healing')
on conflict (slug) do nothing;

insert into public.organization_memberships (organization_id, user_id, role)
select id, 'REPLACE_WITH_AUTH_USER_UUID'::uuid, 'owner'
from public.organizations
where slug = 'mukalp-healing'
on conflict (organization_id, user_id)
do update set role = 'owner', is_active = true;
```

The database trigger creates the matching basic profile automatically when the Auth user is created. The membership row grants owner-level access within this organisation.

## 4. Add services and availability

Use the Supabase Table Editor to add services only after the practice confirms their exact names, format, duration and price. Set `is_publicly_bookable = true` only when a service is ready to appear on the public booking page.

Add weekly availability rules for the owner/therapist. `day_of_week` uses PostgreSQL/JavaScript numbering: 0 = Sunday, 1 = Monday, ... 6 = Saturday. Times are interpreted in the organisation's configured timezone by the application; appointment instants are stored as UTC `timestamptz`.

## 5. Configure Next.js locally

In the project root, copy `.env.example` to `.env.local` and fill in the values:

```dotenv
NEXT_PUBLIC_SITE_URL=http://localhost:3000
NEXT_PUBLIC_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=YOUR_SB_PUBLISHABLE_KEY
```

Then install dependencies and restart the development server:

```powershell
npm install
npm run dev
```

The `.env.local` file is ignored by Git. Never commit it.

## Credential rules

- The Supabase **publishable key** is designed for browser use. It is safe only when Row Level Security and grants are correctly configured.
- Never put a Supabase secret key or legacy `service_role` key in a `NEXT_PUBLIC_*` variable or browser code.
- We are deliberately not adding a service-role client yet. Public appointment creation will be implemented as a validated server-side operation with atomic slot checks.
- Do not add Supabase credentials to Vercel until we decide which Supabase project belongs to Preview and which belongs to Production. Never point the live site at a throwaway development database.

## Initial tables

| Table | Purpose |
| --- | --- |
| `organizations` | Practice identity and timezone |
| `profiles` | Basic account profile linked to Supabase Auth |
| `organization_memberships` | Owner/admin/therapist roles per practice |
| `services` | Publicly bookable services and pricing configuration |
| `availability_rules` | Recurring weekly therapist availability |
| `availability_exceptions` | Blocked time or extra availability |
| `appointments` | Administrative booking and client contact data |

Appointment rows intentionally do not contain clinical notes, diagnoses or presenting concerns. Public users cannot read appointment records or insert directly into the table. The exclusion constraint prevents overlapping requested/confirmed appointments for the same therapist, including configured service buffers.
