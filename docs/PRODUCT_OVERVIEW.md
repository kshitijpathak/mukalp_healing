# Product Overview

## Vision and positioning

Build a dependable, privacy-conscious SaaS platform for independent counselling and wellbeing practices. Mukalp Healing is the first tenant and proving ground, not a special case in the product model. Each organisation runs its own practice and offers clients a branded, search-discoverable path to learn about verified services and book appointments.

The first practice serves individuals through online and in-person sessions. Mukalp Healing Space is positioned as an independent, trustworthy counselling and wellbeing practice. The founding therapist is Namita Dhariwal. Do not infer or invent further practice facts.

## Users and value

- **Practice owners and administrators** configure the organisation, team, practitioners, services, packages, policies and operations, and oversee payments and audit events.
- **Therapists** manage their availability, appointments, administrative client directory and individual calendar connections within each practice they belong to.
- **Clients** use an organisation's branded booking page to review verified offerings, choose a service, mode, therapist and time, provide minimal contact details, consent to relevant policies, and receive updates.
- **Platform operators** support the SaaS service without routine access to tenant or client data.

One account may belong to multiple organisations, and one organisation may have multiple therapists. Organisation membership and role determine access; identity alone never grants access to a practice's records.

## Product surfaces

1. **Public organisation website and booking:** home, about, services, approach, resources/journal, FAQs, contact and booking. Tenant branding and visible facts are organisation-specific and verified.
2. **Practice workspace:** appointment calendar, bookings, administrative client directory, payments, availability, service/package settings and practice analytics.
3. **Administration:** users and roles, practitioners, organisation configuration, payment oversight and audit events.
4. **Future client portal:** booking history, rescheduling, receipts and consent. Any secure document workflow needs a separate privacy and product assessment.

## Product capabilities and delivery scope

The platform direction includes organisation and team administration, therapist-specific scheduling, services and packages, appointment booking, payment workflows, notifications and operational reporting. Each therapist can connect their own Google Calendar; connection ownership, organisation scope, permissions and lifecycle must be respected. These are product capabilities, not claims that every capability is implemented.

The initial delivery should provide:

- Public pages and bookable services with online and in-person modes, using only practice-confirmed details.
- A booking flow for service, mode, therapist, slot, minimal contact details and policy consent.
- Timezone-aware availability, leave/exceptions, buffers, booking lead time, expiring slot holds and prevention of overlapping appointments.
- Authenticated owner/admin/therapist workspaces with role-based permissions.
- Client administrative records only. Do not collect or store therapy notes, diagnoses, detailed presenting concerns or other clinical records in MVP practice tables.
- Server-side payment order creation and verification, authenticated webhook processing and safe retry handling. A client-side success redirect never proves payment.
- Email confirmations and reminders. WhatsApp automation may follow later.
- Reports for bookings, revenue, cancellations/no-shows, new/returning clients and utilisation, using minimised or aggregated data.

## Brand and experience

- Visual direction: organic minimalism inspired by the supplied teal continuous-line logo.
- Starting palette: deep teal `#047567`, warm ivory, muted sage, muted clay and charcoal.
- Tone: calm, human, grounded and contemporary; avoid clinical coldness and overbearing animation.
- Use lightweight organic 3D forms sparingly. Preserve mobile performance and reduced-motion support.
- Build accessible, responsive interactions with keyboard support, visible focus, clear labels, sufficient contrast and useful loading, empty, error and success states.

Never invent qualifications, credentials, clinical specialisms, services, prices, testimonials, locations, outcomes or legal claims. Mark gaps for owner confirmation. A future client-facing portal or clinical-record product requires separate decisions; clinical records are not part of the administrative booking platform.

## Product principles

1. **Tenant autonomy:** each organisation controls its people, catalogue, brand, settings and data.
2. **Privacy by default:** collect only what operations require and keep clinical records out of booking and management workflows.
3. **Trustworthy transactions:** server and database enforce authorisation, booking and payment state; external callbacks are verified and safe to retry.
4. **Human control:** practices approve public facts, mental-health content, communications and policy changes.
5. **Accessible service:** booking and management work across devices, input methods and reduced-motion settings.

## Platform and operating constraints

Follow [ARCHITECTURE.md](ARCHITECTURE.md) for system boundaries, tenant isolation and integration principles. The selected MVP direction is Next.js App Router, React, TypeScript, Tailwind CSS and accessible reusable UI components, with Supabase PostgreSQL, Auth, RLS and server-side privileged workflows (server routes or Edge Functions as appropriate). Prefer server-rendered/static public content and use client-side code only for interactions that need it. Keep privileged workflows server-side.

Keep the architecture a modular monolith with explicit feature boundaries. Avoid microservices and unnecessary dependencies until there is demonstrated need. Use an organisation-aware data model from the start. Store instants in UTC and configure each organisation's timezone; the initial Mukalp timezone is `Asia/Kolkata`, subject to confirmation. Keep development and production projects and credentials separate.

Razorpay is the proposed initial payment provider, subject to merchant onboarding and current integration requirements. Select production hosting after a deployment proof of concept evaluating framework compatibility, cost, operational maturity, region and privacy requirements. Do not assume a static hosting product supports required server features. Free-tier infrastructure is for development/testing until backup, restore, availability, region, access-control and support needs are appropriate for real client data.

The product domain includes organisations, profiles and memberships/roles; therapists and administrative client records; services and packages; availability rules and exceptions; appointments and booking consent; payment attempts/transactions and refunds; notifications; organisation settings; and audit events. This is a logical product inventory, not a requirement to create all tables before their workflows are approved.

## Security, privacy and quality gates

- Apply least privilege and deliberate database RLS policies to every exposed table. Never expose service-role keys, payment secrets or privileged credentials in browser code.
- Use database constraints and transactions for double-booking and invalid state prevention. Verify payment signatures and webhooks server-side; make webhook replays idempotent. Do not store card credentials.
- Require MFA for privileged accounts where supported. Collect the minimum personal information needed for a booking.
- Separate administrative booking data from any future clinical-record system. Define consent, privacy notice, retention/deletion and incident-response procedures before production.
- Confirm applicable Indian privacy, healthcare/professional and consumer requirements with qualified advisers. Do not claim legal compliance based only on implementation.
- Before production, verify booking constraints, permissions, payment state transitions and webhook replay behaviour with automated tests; prove cross-tenant and unauthorised access is denied with RLS tests.
- Before release, typecheck, lint and build; verify responsive/accessibility behaviour, SEO metadata/canonicals/sitemap/robots/schema, and that secrets or sensitive client data do not appear in source, browser bundles or logs.
- Complete backups and a restore drill before production use.

## Public discovery and content

Every indexable public route needs unique accurate metadata, a canonical URL, one clear H1 and useful visible content. Keep private/authenticated routes protected and noindex; never include dashboards, booking tokens or client data in the sitemap. Structured data must match visible, verified facts. Mental-health content needs qualified sourcing where appropriate and practitioner review. AI may create audit findings and content drafts, but must not publish them or alter clinical claims, credentials, evidence or location facts without human approval.

See [SEO_GEO_STRATEGY.md](SEO_GEO_STRATEGY.md) for route, metadata, structured-data, content review, GEO and launch details.

## Initial route proposal

- `/`, `/about`, `/services`, `/services/:slug`, `/approach`, `/resources`, `/resources/:slug`, `/faqs`, `/contact`, `/book`
- `/login`, `/dashboard` and administration routes are protected and noindex.

Create a service detail route only for a real, distinct service with substantive confirmed information. Do not create thin pages for conditions, specialisms or locations the practice does not serve.

## Documentation map

- [ARCHITECTURE.md](ARCHITECTURE.md): system boundaries, tenant isolation and integration principles.
- [SEO_GEO_STRATEGY.md](SEO_GEO_STRATEGY.md): public discovery and content rules.
- [../supabase/README.md](../supabase/README.md): current database setup and migrations.
- [../AGENTS.md](../AGENTS.md): development instructions and non-negotiable safeguards.
