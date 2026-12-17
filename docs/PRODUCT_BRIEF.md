# Mukalp Healing — Product & Architecture Brief

## Product vision
Build Mukalp Healing as a therapist-led counselling practice platform: a public, search-discoverable website plus a secure practice-management application. The initial practice serves individuals through online and in-person sessions. Mukalp is the brand; Namita Dhariwal is its founding therapist.

## Brand direction
- Brand: Mukalp Healing Space
- Positioning: independent, trustworthy counselling and wellbeing practice
- Audience: individuals seeking counselling, emotional support, self-understanding and personal growth
- Visual direction: organic minimalism, inspired by the supplied teal continuous-line logo
- Palette starting point: deep teal #047567, warm ivory, muted sage, muted clay and charcoal
- Visual tone: calm, human, grounded, contemporary; avoid clinical coldness and overbearing animation
- 3D: meaningful and lightweight organic forms, used sparingly; respect reduced-motion preferences and mobile performance
- Do not invent therapist qualifications, credentials, clinical specialisms, client testimonials, locations, pricing or outcomes. Mark content gaps for owner confirmation.

## Product surfaces
1. Public website: Home, About, Services, Approach, Resources/Journal, FAQs, Contact, Book.
2. Therapist workspace: appointment calendar, bookings, client administrative directory, payments, availability, service settings and practice analytics.
3. Admin workspace: users/roles, practitioners, services, practice configuration, payment oversight and audit events.
4. Future client portal: booking history, rescheduling, receipts, consent and carefully assessed secure document workflows.

## MVP scope
- Public pages with online and in-person service modes, with factual service details confirmed by the practice.
- Booking flow with service, mode, slot, minimal contact details and policy consent.
- Scheduling rules: timezone-aware availability, exceptions/leave, buffers, booking lead time, slot hold expiry and prevention of overlapping appointments.
- Payment integration designed for server-side order creation, signature verification and authenticated webhook processing. Never trust a client-side success redirect.
- Therapist/admin authenticated dashboard with role-based permissions.
- Client administrative records only. Do not collect or store therapy notes, diagnoses, detailed presenting concerns or other clinical records in the MVP.
- Email confirmations and reminders; WhatsApp automation can follow later.
- Reports: bookings, revenue, cancellations/no-shows, new/returning clients and utilisation using minimised/aggregated data.

## Suggested architecture
- Frontend: Next.js App Router + React + TypeScript, Tailwind CSS and accessible reusable UI components. Prefer Server Components for public content and metadata; use client components only for genuinely interactive experiences.
- Backend MVP: Supabase PostgreSQL, Supabase Auth, RLS and server-side Edge Functions for privileged workflows.
- Payments: Razorpay (subject to merchant onboarding and current integration requirements).
- Hosting: choose a Next.js-compatible production host after a deployment proof-of-concept. Evaluate Vercel and Cloudflare Workers (Cloudflare currently documents vinext as its recommended Next.js path) for compatibility, cost, operational maturity and region/privacy requirements. Do not assume a static Pages deployment supports the required server features.
- Database: organisation-aware schema, even when initially one practice and one therapist.
- Store timestamps in UTC; configure practice timezone explicitly (initially Asia/Kolkata, subject to confirmation).
- Keep development and production projects/environment variables separate.
- Avoid microservices until there is a demonstrated need. Prefer a modular monolith and explicit feature boundaries.

## Core data domains
Organisations, profiles, roles, therapists, clients, services, availability rules, availability exceptions, appointments, payment attempts/transactions, refunds, consent records, notifications, audit logs and organisation settings.

## Security and privacy requirements
- Enforce least privilege and database Row Level Security on all exposed tables.
- Never expose service-role keys, payment secrets or privileged credentials in browser code.
- Verify payment signatures and webhooks server-side; handle retries idempotently.
- Use database constraints/transactions to prevent double booking and invalid state transitions.
- Require MFA for privileged accounts where supported.
- Collect the minimum personal information needed for bookings.
- Separate administrative booking data from any future clinical record system.
- Do not store card credentials.
- Define consent, privacy notice, retention/deletion and incident-response procedures before production.
- Confirm applicable Indian privacy, healthcare/professional and consumer requirements with qualified advisers. Do not claim legal compliance based solely on implementation.
- Free-tier infrastructure is for development/testing only until backups, restoration, availability, region, access controls and support are appropriate for real client data.

## SEO and GEO requirements from day one
GEO means Generative Engine Optimisation / AI-answer discoverability, alongside conventional search optimisation.
- Use Next.js App Router with server-rendered or statically generated public content. Keep core text, navigation and links present in rendered HTML. Use client-side JavaScript only where interaction requires it.
- Give every indexable public route a unique, accurate title, meta description, canonical URL, H1 and useful visible copy.
- Use descriptive URLs, breadcrumbs and consistent internal links.
- Generate XML sitemap and robots.txt; exclude dashboards, auth routes, booking tokens, private/client routes and query-based private content.
- Add Open Graph and social metadata.
- Use Next.js metadata APIs, metadataBase, route-specific metadata, sitemap.ts and robots.ts. Add accurate JSON-LD only where supported by visible content: Organization, Person for the therapist, WebSite, WebPage, BreadcrumbList and Article. Use LocalBusiness/ProfessionalService only if the public practice details genuinely support it. Validate schema; never fabricate ratings, reviews, credentials, medical claims or availability.
- NAP/contact/location details must be consistent where a public practice address is genuinely provided. Do not publish a private home address.
- Each service page should have distinct, useful content describing audience, format, process, fees/duration where confirmed, suitability and booking steps.
- Resource articles should identify the author/reviewer accurately, show dates where useful, cite reputable sources for health claims and avoid diagnosis/treatment promises.
- Use descriptive alt text for informative images; decorative imagery gets empty alt.
- Optimise images (responsive sizes, modern formats, compression, dimensions), fonts and scripts; lazy-load below-fold media; avoid layout shifts.
- Accessibility: keyboard support, visible focus, labels, contrast, reduced motion and clear error states.
- Add Google Search Console and Bing Webmaster Tools verification after domain control is available; submit the sitemap and monitor indexing, Core Web Vitals, crawl errors and search queries.
- GEO: provide clear entity identity, therapist credentials (verified), service definitions, location/service area (confirmed), contact channels, author information, FAQs and factual, quotable explanations. Maintain consistency across website and legitimate business profiles.
- Do not create mass-produced thin pages, fake FAQs, doorway location pages, keyword stuffing or fabricated citations/reviews.
- Future AI SEO workflow must be human-reviewed, source-grounded and auditable. AI may suggest topic clusters, content briefs, schema checks, broken-link checks, metadata gaps and performance summaries. It must not autonomously publish medical/mental-health claims, alter credentials, fabricate evidence or create location pages without approval.

## Routes (initial proposal)
- /
- /about
- /services
- /services/:slug (only for real, distinct services with substantive content)
- /approach
- /resources
- /resources/:slug
- /faqs
- /contact
- /book (booking entry/redirect)
- /login, /dashboard and admin routes (noindex; protected by server/database authorisation)

## Quality gates
- Typecheck, lint and production build pass.
- Automated tests cover booking constraints, permissions and payment state transitions.
- RLS tests prove cross-client and unauthorised access is denied.
- Payment webhook replay does not duplicate bookings or transactions.
- Responsive and accessibility checks pass.
- SEO metadata, canonical, sitemap, robots and structured data validate.
- No secrets or sensitive client data appear in source control, browser bundles or logs.
- Backups and a restore drill completed before production use.

## Working approach
Build incrementally in small reviewable commits. Preserve the original main branch. Develop on redesign/platform-mvp. Do not delete legacy assets/content until reviewed. Prefer migrations and documented decisions over manual production database edits.
