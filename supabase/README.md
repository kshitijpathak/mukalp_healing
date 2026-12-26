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

## 2. Apply the migrations

From the repository root, initialize the Supabase CLI if `supabase/config.jsonc` does not exist yet:

```powershell
npx supabase init
```

This creates local Supabase configuration. Do not run it again if the config file already exists.

Then authenticate and link the local repository to the development project:

```powershell
npx supabase login
npx supabase link --project-ref YOUR_PROJECT_REF
npx supabase db push --dry-run
```

Review the dry-run output before applying migrations:

```powershell
npx supabase db push
```

The migrations create the application tables, indexes, triggers, overlap constraints, Row Level Security policies, private authorization helpers, booking-hold fields, price snapshots and calendar integration foundation. Google OAuth connection management is implemented; Google event API calls, appointment-to-outbox wiring and background workers are not included yet.

## 3. Run database security tests before pushing

Start the local Supabase stack (Docker Desktop must be running):

```powershell
npx supabase start
npx supabase test db
```

The pgTAP tests check public service visibility, appointment privacy, therapist scoping, owner-only role administration, protection of the final owner, automatic appointment snapshots, historical price preservation, buffer-aware reservation windows and overlap prevention. Calendar tests cover tenant-scoped connection/event access, server-only outbox and Vault boundaries, duplicate event mapping rejection, outbox idempotency and recurring availability overlap constraints.

These tests run in transactions and roll back their fixture data. They should be run against the local database before linking/pushing changes to the cloud project.

## 4. Create the first owner account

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

The database trigger creates the matching basic profile automatically when the Auth user is created. The membership row grants owner-level access within this organisation. This bootstrap SQL is intended for the Supabase SQL Editor, not for public website code.

## 5. Add services and availability

Use the Supabase Table Editor to add services only after the practice confirms their exact names, format, duration and price. Set `is_publicly_bookable = true` only when a service is ready to appear on the public booking page.

Add weekly availability rules for the owner/therapist. `day_of_week` uses PostgreSQL numbering: 0 = Sunday, 1 = Monday, ... 6 = Saturday. Times are interpreted in the organisation's configured timezone by the application; appointment instants are stored as UTC `timestamptz`.

## 6. Configure Next.js locally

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

## Google Calendar OAuth server credentials

Google OAuth credentials are server-only. Add `SUPABASE_SERVICE_ROLE_KEY`, `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `GOOGLE_OAUTH_REDIRECT_URI` and a random `GOOGLE_OAUTH_STATE_SECRET` (at least 32 characters) to `.env.local` and the deployment's server environment. Register the redirect URI exactly as configured; for local development it is `http://localhost:3000/api/calendar/google/callback`. Never add these values to `NEXT_PUBLIC_*` variables or browser code. OAuth refresh tokens are stored in Supabase Vault and accessed through RPCs executable only by `service_role`.

The dashboard Calendar page supports connect, reconnect and disconnect for the current owner/therapist's own primary calendar. The server endpoints support connect at `/api/calendar/google/connect?organizationSlug=...`, reconnect with `&mode=reconnect`, callback at the configured redirect URI, and disconnect through an authenticated server action. OAuth requests `calendar.freebusy` and `calendar.events.owned`, assuming the therapist owns the connected calendar; no calendar-list scope is requested, so the primary calendar is used. Callback validation requires both scopes. Reconnect preserves the existing Vault refresh token if Google omits a replacement.

## Credential rules

- The Supabase **publishable key** is designed for browser use. It is safe only when Row Level Security and grants are correctly configured.
- Never put a Supabase secret key or legacy `service_role` key in a `NEXT_PUBLIC_*` variable or browser code.
- A server-only service-role key will be needed only for carefully scoped administrative server workflows. It must remain outside the browser bundle and outside Git.
- Public appointment creation will be implemented as a validated server-side operation with atomic slot checks.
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

Appointment rows intentionally do not contain clinical notes, diagnoses or presenting concerns. Public users cannot read appointment records or insert directly into the table. The exclusion constraint prevents overlapping held/requested/confirmed appointments for the same therapist, including configured service buffers.

## Follow-up migration

`20261222180000_security_and_booking_hardening.sql`:
- Moves RLS authorization helpers and trigger functions into a non-exposed `private` schema.
- Restricts membership creation and role changes to owners, blocks self-promotion, and protects the last active owner.
- Automatically snapshots service name, duration, price and currency on new appointments; later catalogue edits do not change historical booking prices.
- Adds temporary slot-hold and expiry fields. The server booking workflow must expire stale holds before checking availability or creating a new hold.
- Adds a server-only function for expiring stale holds.

The database schema is only the foundation. Availability calculations and the atomic public booking operation will be implemented and tested in the Next.js booking feature before real bookings are accepted.
