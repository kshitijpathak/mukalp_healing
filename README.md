# Mukalp Healing

A public counselling and wellbeing website with a roadmap toward a secure practice-management platform.

## Product and engineering documentation
- docs/PRODUCT_BRIEF.md
- docs/SEO_GEO_STRATEGY.md
- AGENTS.md

## Current implementation
The new public website uses Next.js App Router, React, TypeScript and Tailwind CSS. The original Vite implementation is retained in the repository as a reference while the redesign is developed.

## Requirements
- Node.js 20.9 or newer
- npm

## Local development
1. Copy .env.example to .env.local when environment configuration is needed.
2. Install dependencies with npm install.
3. Start the development server with npm run dev.
4. Open http://localhost:3000.

## Available scripts
- npm run dev
- npm run build
- npm run start
- npm run typecheck

## Branch strategy
Develop on redesign/platform-mvp. Keep main unchanged until the new application has passed review and release checks.
