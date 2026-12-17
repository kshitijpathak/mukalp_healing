# SEO & GEO Strategy — Mukalp Healing

## Goal
Build durable organic discovery for the Mukalp Healing brand and its verified counselling services, and make public information easy for search engines and AI answer systems to understand and cite. SEO and GEO improve eligibility and clarity; neither can guarantee rankings, AI citations, traffic or leads.

GEO means Generative Engine Optimisation. Treat it as an extension of sound technical SEO, clear entity information and genuinely useful, expert-reviewed content—not a separate set of ranking tricks.

## 1. Rendering and URL architecture
- Use Next.js App Router. Public pages should use Server Components and static generation or server rendering where appropriate.
- Keep the meaningful page text, headings, navigation and internal links in initial HTML. Client components should be used for booking widgets, calendars, animations and other interactive elements only.
- Keep dashboard, login, client-only and transactional routes authenticated as appropriate and marked noindex. Never rely on robots.txt to protect private content.
- Use short, stable, descriptive URLs. Avoid indexing search filters, tracking parameters, booking-session URLs or duplicate query variants.
- Use redirects when URLs change. Maintain canonical URLs and avoid multiple versions of the same content.

## 2. Technical SEO implementation checklist
- Configure a single canonical production origin, initially https://mukalphealing.com after domain control is confirmed.
- Set metadataBase and route-level title/description metadata using Next.js Metadata API.
- Add canonical URLs, Open Graph and social preview metadata.
- Generate sitemap.xml from the public route/content registry; include only canonical, indexable public pages.
- Generate robots.txt; allow crawling of public pages and disallow crawling of private app areas where appropriate. Use authentication and noindex for privacy, not robots.txt.
- Add custom 404 and error pages with appropriate HTTP status codes.
- Use semantic HTML, one clear primary H1, logical heading hierarchy, descriptive link text and breadcrumbs where helpful.
- Use JSON-LD that accurately reflects the visible page. Validate it with Schema.org Validator and Google's Rich Results Test where relevant.
- Use Organization and Person information consistently. Consider LocalBusiness/ProfessionalService only after confirming an actual public business location/service-area setup and details. Never publish a private home address.
- Set descriptive image filenames and alt text for informative images; empty alt for decorative images.
- Optimise image sizes/formats, specify dimensions, lazy-load below-the-fold media, preload only critical assets and avoid layout shifts.
- Keep fonts lean; use local or reliable font delivery and sensible fallbacks.
- Respect reduced-motion preferences. Load 3D experiences lazily and provide a static poster/fallback so the hero remains useful without WebGL.
- Ensure booking controls are keyboard accessible and booking information is not conveyed through animation alone.
- Add Search Console and Bing Webmaster Tools verification after DNS/domain access is available. Submit sitemap and monitor indexing.

## 3. Information architecture and search intent
Initial public routes:
- / — clear brand and practice overview.
- /about — Mukalp's purpose and founding therapist's verified profile.
- /services — available service categories and formats.
- /services/[slug] — only for distinct services with complete, useful information.
- /approach — explain the therapeutic approach without promising outcomes.
- /resources — reviewed educational content.
- /resources/[slug] — each article with author, review information and publication/update dates where appropriate.
- /faqs — accurate answers to real pre-booking questions.
- /contact — verified contact methods and actual service location/area.
- /book — clear booking entry point.

Do not create pages for locations, conditions, specialisms or services the practice does not genuinely serve. Don't make thin keyword-targeted pages.

For each service page, answer in plain language:
- What the service is and who it may be suitable for.
- Whether it is online, in person or both.
- What a client can expect from a session.
- Duration, price and booking steps, once confirmed.
- Relevant qualifications/scope and any important suitability limitations.
- How to contact the practice.

## 4. GEO / answer-engine discoverability
- State who Mukalp is, who provides the service, what is offered, how sessions work and where/how the practice operates. All facts must be verified.
- Make pages self-contained and understandable without relying on images, animation or hidden tabs.
- Use descriptive headings and direct, complete answers to genuine user questions. Avoid artificial FAQ stuffing.
- Identify article authors and practitioner reviewers accurately. Include sources for factual mental-health claims and explain uncertainty where relevant.
- Keep business name, approved description, phone/email and legitimate public location/service-area information consistent across the website and eligible business profiles.
- Build genuine reputation through useful resources, professional profiles and legitimate relevant mentions. Never buy links, manufacture reviews or create fake citations.
- Do not add llms.txt, special GEO schema, keyword stuffing or content chunking on the assumption these improve Google AI visibility. Google says no special AI schema is required and llms.txt does not affect Google Search visibility.
- Never guarantee ChatGPT, Gemini, Copilot or Google AI visibility. Track available analytics and periodic citation/brand-mention observations as directional signals only.

## 5. Mental-health content quality and review
- The therapist/practice owner must approve clinical and mental-health content before publication.
- AI may support research, outlines, plain-language editing and technical checks, but must not invent or independently assert diagnosis, treatment efficacy, credentials, testimonials or professional scope.
- Cite reliable primary or authoritative sources for medical/psychological claims. Distinguish general education from personalised clinical advice.
- Avoid sensational language, fear-based conversion, guaranteed healing claims and implying that the website replaces therapy or emergency services.
- Clearly state that online booking and messages are not emergency support. Provide verified local emergency/crisis guidance where appropriate.
- Keep a record of reviewer, approval date, source references and content revision history.

## 6. Future AI-assisted SEO workflow
Build this only after the site has stable public pages and Search Console/Bing data.

1. Data collection: retrieve Search Console/Bing query, page, indexing and performance data using authorised APIs.
2. Technical audit: crawl public routes for broken links, status codes, duplicate titles/descriptions, missing canonicals, sitemap drift, robots/noindex mistakes, schema errors and image accessibility issues.
3. Opportunity analysis: identify queries with relevant impressions, weak CTR, content gaps and pages needing refresh. Avoid making decisions solely from estimated third-party scores.
4. Content brief: generate a proposal containing target audience/question, intent, page purpose, outline, trusted sources, internal links and facts requiring therapist verification.
5. Drafting: AI creates a draft from approved brand/practice facts and reputable sources. Preserve source URLs and distinguish sourced facts from proposed copy.
6. Review gate: human reviewer approves all clinical claims, credentials, fees, locations, testimonials and final copy.
7. Publishing: create a pull request or CMS draft; never auto-publish clinical content in the initial automation.
8. Validation: run link, metadata, schema, accessibility and build checks; preview the page.
9. Release and measurement: publish after approval, update sitemap, inspect indexing and measure performance over time.
10. Audit trail: retain draft, sources, model/workflow version, reviewer, approvals and published revision.

Potential tools later: Google Search Console API, Bing Webmaster API, a controlled crawler, schema validators, GitHub Actions, n8n and an approved LLM API. Keep credentials in server-side secrets and request only required scopes.

## 7. Launch acceptance criteria
- Each public route has unique title, description, canonical, H1 and meaningful visible content.
- Public copy is present in server-rendered/prerendered HTML.
- Sitemap contains only canonical public routes.
- Robots and noindex settings do not accidentally block useful public pages or expose private data.
- JSON-LD validates and matches visible verified facts.
- Open Graph previews work.
- Images have appropriate alt text, dimensions and optimised formats.
- Important content remains usable without 3D/WebGL and with reduced motion enabled.
- Search Console and Bing Webmaster verification are completed after domain setup.
- Clinical/mental-health content has documented practitioner review.
