# Mukalp Healing

A public counselling and wellbeing website with a roadmap toward a secure practice-management platform.

## Product and engineering documentation
- docs/PRODUCT_OVERVIEW.md
- docs/ARCHITECTURE.md
- docs/SEO_GEO_STRATEGY.md
- AGENTS.md
- supabase/README.md

## Current implementation
The public website uses Next.js App Router, React, TypeScript and a handcrafted responsive CSS design system. Supabase database schema, security policies, migrations and SSR client utilities are maintained in this repository.

## Requirements
- Node.js 20.9 or newer
- npm

## Local development
1. Copy .env.example to .env.local when Supabase configuration is available.
2. Install dependencies with npm install.
3. Start the development server with npm run dev.
4. Open http://localhost:3000.

## Available scripts
- npm run dev
- npm run build
- npm run start
- npm run typecheck

## Database
See supabase/README.md for creating a Supabase project, linking the CLI, applying migrations and running database security tests. Never commit credentials or real client data.

## Branch strategy
Develop on redesign/platform-mvp. Keep main unchanged until the new application has passed review and release checks.
