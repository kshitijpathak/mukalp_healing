# AGENTS.md — Mukalp Healing

## Mission
Build a reliable, privacy-conscious, multi-tenant counselling practice platform, with Mukalp Healing as its first practice. Before implementing features, read [PRODUCT_OVERVIEW.md](docs/PRODUCT_OVERVIEW.md) and [ARCHITECTURE.md](docs/ARCHITECTURE.md). Follow the product overview for vision, product scope, brand and quality gates, and the architecture document for system principles and tenant isolation. Consult [SEO_GEO_STRATEGY.md](docs/SEO_GEO_STRATEGY.md) for public discovery and content requirements. Keep these documents consistent and update the appropriate source document when decisions change.

## Non-negotiable rules
1. Work only on the active feature branch unless explicitly instructed otherwise. Never push directly to main.
2. Inspect the existing code and relevant dependencies before editing. Do not rewrite unrelated files.
3. Make small, coherent changes. Explain files changed, decisions made and verification performed.
4. Never invent therapist qualifications, credentials, services, prices, clinical specialisms, testimonials, locations, outcomes or legal claims. Use clearly marked TODOs where confirmation is needed.
5. Do not put secrets in source control or frontend bundles. Update .env.example with variable names only.
6. Do not store therapy notes, diagnoses or detailed presenting concerns in MVP booking/client tables.
7. Treat payment status as untrusted until verified server-side. Webhooks must be authenticated and idempotent.
8. Enforce authorisation in the backend/database, not only through hidden UI elements. All exposed Supabase tables require deliberate RLS policies and tests.
9. Use migrations for schema changes. Do not rely on undocumented manual database changes.
10. Avoid microservices and unnecessary dependencies. Prefer modular, typed, testable code.
11. Preserve accessibility, responsive behaviour and reduced-motion support.
12. Do not publish generated SEO content automatically. Human review is required for all health/mental-health content and structured data.

## SEO and GEO engineering rules
- Every indexable public route needs unique title, description, canonical URL, one clear H1, semantic headings and substantial visible content.
- Use Next.js App Router server rendering or static generation for public content. Core page copy, navigation and links must exist in rendered HTML. Dashboard/authenticated routes must be protected and noindex.
- Maintain sitemap.xml and robots.txt. Never include private routes, client data, booking tokens or internal search URLs in the sitemap.
- Use the Next.js Metadata API for unique route metadata, canonical URLs and Open Graph. Maintain app/sitemap.ts and app/robots.ts. Add validated JSON-LD based on visible, verified facts only.
- Appropriate schema types may include Organization, ProfessionalService, Person, WebSite, WebPage, BreadcrumbList and Article. Do not use unsupported medical schema claims or fabricated reviews/ratings.
- Use descriptive internal links, breadcrumbs, image alt text and accessible link names.
- Optimise Core Web Vitals: image dimensions, modern formats, responsive delivery, limited JavaScript, lazy loading below the fold and no unnecessary animation.
- Maintain consistent, verified brand/entity facts across pages. No keyword stuffing, doorway pages or thin AI-generated pages.
- Content related to mental health must be accurate, appropriately qualified, sourced where needed and reviewed by the practitioner.
- Future AI workflows may audit metadata, links, schema, content freshness and search analytics. They must produce drafts/recommendations for human approval and maintain a change log.

## Coding conventions
- All UI must follow the existing Mukalp Healing design system and reuse existing components and styles. Avoid default browser form styling and unstructured layouts.
- Build responsive interfaces with clear spacing and hierarchy. Use shared design tokens and existing components, and make hover, focus, keyboard, click and touch interactions accessible.
- TypeScript strictness; avoid any unless there is a documented reason.
- Prefer feature-based folders and reusable components.
- Validate untrusted input at boundaries.
- Keep business logic out of presentation components.
- Use accessible HTML elements and labels.
- Handle loading, empty, error and success states.
- Add tests for booking, permissions, payment and data-integrity rules.
- Use explicit timezone-aware date handling; persist timestamps in UTC and keep practice timezone as configuration.

## Before finishing a task
- Run relevant tests, typecheck, lint and build when available.
- Inspect the diff for unrelated changes, secrets, invented facts and accessibility/SEO regressions.
- Report what was changed, commands run, test outcomes and any remaining risks.

<!-- BEGIN:nextjs-agent-rules -->

## This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` (resolved from this file's directory; in monorepos the `next` package may not be visible from the repo root) before writing any code. Heed deprecation notices.

This block is written and re-added by `next dev` — verify at `node_modules/next/dist/server/lib/generate-agent-files.js`. Removing it from a diff only re-creates the uncommitted change; committing it with your work keeps the tree clean.

<!-- END:nextjs-agent-rules -->

<!-- BEGIN:nextjs-agent-upgrade -->

## Next.js upgrade reminders

Upgrade reminders emitted by this project's installed Next.js CLI during `next dev` or `next build` are part of the `experimental.agentUpgrade` workflow. Follow these reminders' instructions while respecting user instructions declining upgrades.

<!-- END:nextjs-agent-upgrade -->
