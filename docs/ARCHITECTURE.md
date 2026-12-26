# Architecture

## Direction

Use a modular monolith with clear product boundaries: public organisation pages and booking, identity and access, practice administration, scheduling, payments, notifications, and integrations. Keep one deployable application and a managed PostgreSQL-backed data layer until operational evidence justifies another boundary. The current stack and product scope are recorded in [PRODUCT_OVERVIEW.md](PRODUCT_OVERVIEW.md); this document defines principles, not a claim that all target capabilities exist today.

## Tenant and identity model

- An organisation is the tenant boundary. Mukalp Healing is seeded and operated as an ordinary organisation.
- Users are global identities. Memberships connect users to organisations and carry scoped roles; a user can have multiple memberships.
- Organisation-owned records carry an organisation identifier and are authorised against active membership and role in backend/database policy. Therapist-owned scheduling and calendar records are additionally scoped to the therapist.
- Resolve tenant context from a trusted organisation identifier (such as a validated public slug or authenticated membership), then validate it at every read and write. Never trust a client-supplied tenant ID by itself.
- Public booking exposes only intentionally public organisation and catalogue information. Client contact and appointment data remain private.

The current Supabase migrations provide organisations, profiles, memberships, services, availability and appointments, with RLS and booking overlap constraints. They are the implementation baseline, not proof of complete SaaS isolation. Preserve tenant scoping in every future migration and add explicit cross-tenant denial tests for each exposed table and privileged operation.

## Core domains and boundaries

Keep domain logic separate even when it shares a database and deployment:

- **Practice identity:** organisations, memberships, roles, branding and configuration.
- **Catalogue:** services and packages, with organisation ownership and immutable terms captured where an appointment or purchase needs historical values.
- **Scheduling:** therapist availability, exceptions, appointments, holds and conflict prevention, using UTC instants and each organisation's configured timezone for local rules and display.
- **Calendar integration:** per-therapist Google Calendar connection, narrow OAuth scopes, Vault-backed refresh tokens, incremental two-way sync, minimal event metadata and a transactional outbox for platform appointment changes.
- **Payments:** server-created payment attempts and verified provider events, linked to the correct organisation and booking/package. Browser redirects never establish paid status; webhook processing is authenticated, idempotent and auditable.
- **Notifications:** purpose-specific delivery records and templates, scoped to the organisation and booking, with retry controls and minimal payloads. Do not put sensitive presenting details in messages.
- **Audit and reporting:** record security-relevant administrative actions; use minimised or aggregated operational metrics.

These are logical domains. Add tables, migrations, providers and workflows only when the approved product scope requires them; do not pre-build speculative services.

## Therapist availability and Google Calendar

### Availability rules

Reuse `availability_rules`, `availability_exceptions` and `appointments`. A recurring rule remains scoped to `(organization_id, therapist_user_id)` and keeps its weekday, local start/end times and effective date bounds. Add an exclusion constraint that rejects two rules for the same organisation, therapist and weekday when **both** their effective date ranges and local-time intervals overlap. Use `daterange(effective_from, effective_until, '[]')` and a normalized local-time range for the interval dimensions; the existing `btree_gist` extension supports equality dimensions. Keep the existing `ends_at > starts_at` rule so one rule represents a same-day interval. Add indexes for therapist/date and exception/appointment range lookups.

Availability is calculated from recurring rules and exceptions, then reduced by active appointments and cached external busy intervals. A booking transaction must re-check its candidate interval against all three. Keep the existing appointment exclusion constraint as the final concurrent appointment guard.

### Database foundation

| Relation | Responsibility |
|---|---|
| `public.therapist_calendar_connections` | Tenant- and membership-scoped, non-secret connection metadata: provider, selected calendar ID, connection state, granted scopes, freshness and last safe error code. A therapist can own a connection in each organisation membership; uniqueness is scoped by organisation, therapist and provider/calendar. |
| `vault.secrets` | Google refresh token, encrypted by Supabase Vault. Keep its secret ID in the private connection-secret mapping. Never copy decrypted token values into application tables, logs, client responses or job payloads. Access/decryption is limited to trusted server integration code. Do not persist access tokens; mint short-lived tokens as needed. |
| `private.calendar_connection_secrets` and `private.calendar_sync_state` | Server-only references to Vault secret IDs, incremental sync cursors and push-channel identifiers/tokens. Keep these out of client-readable rows and APIs. |
| `public.calendar_event_mappings` | Minimal mapping between connection/calendar/provider event ID and an optional appointment, plus ETag/version, start/end instants, cancellation state, source/direction, blocking flag and last sync time. Unique `(connection_id, calendar_id, provider_event_id)` makes repeated incremental sync idempotent. Store no summary, description, attendees, location or other personal event details. |
| `public.calendar_sync_outbox` | Durable appointment-to-calendar commands written in the same database transaction as appointment create/update/cancel. Include organisation, therapist, connection, appointment, operation, appointment version, idempotency key, state, attempts, next-attempt time, lease, last safe error code and timestamps. Uniqueness on connection + appointment + version + operation prevents duplicate intent. |

Use composite foreign keys or equivalent constraints to ensure connection, mapping, outbox and appointment tenant/therapist identities agree. Keep provider cursors and watch metadata server-controlled. If these fields are readable by practice members, expose only the status needed for the UI; never expose secret references or decrypted token values.

The schema foundation is in `supabase/migrations/20261226120000_calendar_integration_foundation.sql`; server-only Vault RPCs and owner/therapist membership rules are in `supabase/migrations/20261226150000_google_calendar_vault_operations.sql` and `supabase/migrations/20261226160000_google_calendar_practitioner_membership.sql`. Connect, reconnect, callback state validation, refresh-token persistence and disconnect/revocation are implemented as server route handlers. Appointment-to-outbox transaction wiring, Google event API calls, sync workers and booking-time external-busy checks remain future work.

### OAuth and sync behaviour

Request only `https://www.googleapis.com/auth/calendar.freebusy` and `https://www.googleapis.com/auth/calendar.events.owned`, assuming each therapist connects a calendar they own. The first scope supports free/busy checks; the second supports reading and managing events the user owns. Do not request broad calendar, contacts, profile or calendar-list scopes. Use `access_type=offline` and `prompt=consent` so Google can issue a refresh token on connect and a replacement on reconnect. A signed, short-lived, HttpOnly, SameSite=Lax cookie binds OAuth state to the current user and organisation; the callback rechecks active owner/therapist membership before saving and requires both scopes. Owners may connect only their own calendar, and therapists may connect only their own. Refresh-token exchange, Vault persistence and revocation happen server-side. Only safe connection status is returned to the client. If Google omits a refresh token during reconnect, the existing Vault token is retained. Required server environment values are documented in `.env.example`.

Support event reads, event creation, updates and cancellation. Store inbound external events as minimal busy-time mappings, not event content. For outbound events, create/update/cancel the corresponding Google event and retain only the provider event ID and sync metadata needed to reconcile it. Use Google incremental sync tokens; process pagination fully, persist a new cursor only after the page set is successfully applied, and recover expired/invalid cursors with a bounded full resync. Renew push notification channels before expiry; notifications merely trigger incremental sync and are deduplicated.

The worker claims outbox rows with a lease, processes them at least once, and uses a stable idempotency key plus mapping lookup to safely retry create/update/cancel operations. Apply bounded exponential backoff with jitter, classify permanent versus transient errors, and expose a safe `pending`/`failed` connection or operation status for recovery. A dead-letter/manual-retry path must retain no provider payload or token. Appointment transactions commit independently of Google availability: a remote API failure must not lose the appointment or its queued intent.

### Booking races and consistency

Google Calendar cannot participate in the PostgreSQL transaction, so no design can atomically reserve a slot in both systems. Treat PostgreSQL appointments as authoritative for platform bookings. Before committing a booking, lock the organisation/therapist scheduling key, require a sufficiently fresh successful incremental sync, and re-check recurring availability, exceptions, appointments and active external busy mappings inside the booking transaction. The existing exclusion constraint resolves concurrent platform booking races; the lock serializes booking checks with local sync-window updates.

The outbox closes the database-to-worker lost-update gap but does not make Google writes atomic. If an external calendar change races after the last sync, record/refresh the conflict, preserve the platform appointment, surface a clear calendar-sync conflict for therapist resolution, and resync. If sync freshness is beyond the configured threshold or the calendar is disconnected, fail closed for online booking on that therapist until availability can be trusted. Do not silently advertise stale availability. Choose and document the freshness threshold and therapist remediation workflow before launch.

### Security policies

- Enable RLS on exposed connection and mapping tables. Therapists may read their own connection metadata and initiate connect/disconnect through a server operation; organisation owners/admins may view organisation-scoped connection and sync status. OAuth lifecycle mutations remain server-controlled. Every policy checks active membership and matching organisation/therapist IDs.
- Keep connection secrets in Vault; deny direct client access and do not create a public function/view that returns decrypted values. Restrict secret read/write/delete and token lifecycle to trusted server credentials and narrowly scoped database functions if required.
- Enable RLS on the outbox if it resides in `public`; grant no browser roles and provide no user-facing mutation policy. Only the trusted worker can claim or mutate jobs. Keep provider request bodies and client content out of the outbox.
- Validate tenant and therapist membership on every server-side operation. Use service credentials only in server environments, never in browser bundles. Record operational IDs and safe error codes, not OAuth tokens or event contents.

## Security and data handling

- Enforce least privilege in server operations and database RLS. UI visibility is not authorisation.
- Keep provider secrets and OAuth refresh tokens server-side; encrypt tokens at rest and restrict access to the integration workflow that needs them.
- Validate inputs at boundaries, use database constraints/transactions for invariants, and make externally retried operations idempotent.
- Keep booking/client administration separate from clinical records. Do not store therapy notes, diagnoses or detailed presenting concerns in MVP practice tables, logs, payment metadata or notifications.
- Define retention, deletion, consent and incident procedures before production use. Confirm legal and professional obligations with qualified advisers; do not infer compliance from technical controls.
- Log identifiers and outcomes needed for operations, not secrets, access tokens, payment credentials or unnecessary client content.

## Public pages and tenant branding

Render public organisation pages with verified organisation-provided content and crawlable core copy. Keep tenant-specific metadata and canonicals correct, and prevent private booking state, dashboards and client data from entering indexes or sitemaps. Branding must be configurable within safe platform bounds; one tenant's assets, content or settings must never leak into another tenant's page or cache entry. Follow [SEO_GEO_STRATEGY.md](SEO_GEO_STRATEGY.md) for publishing and search requirements.

## Change and verification rules

Use versioned migrations as the database source of truth; no undocumented production-only schema edits. For every new tenant-owned table or integration, document ownership and lifecycle, apply deliberate grants/RLS, and test authorised access plus cross-tenant denial. Test booking conflicts and retries, payment verification and replay, calendar reconnect/revocation, and notification retries at their relevant boundaries. Keep provider adapters replaceable and credentials/environment configuration separate between development and production.

See [supabase/README.md](../supabase/README.md) for the current migration and database workflow. Update this document when a material architectural decision changes.
