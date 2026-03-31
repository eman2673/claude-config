---
name: conventions
description: >
  Boom monorepo coding conventions — style, TypeScript rules, package manager, and monorepo
  boundaries. Preloaded into all writing agents as a shared knowledge module.
user-invocable: false
---

# Boom Coding Conventions

## Package Manager

Always use **pnpm**. Never npm or yarn.

```bash
pnpm install
pnpm -F <package> <script>
```

## Code Style

- **Quotes**: single quotes
- **Semicolons**: yes
- **Indent**: 2 spaces
- **Line width**: 100 characters (Prettier), 120 (ESLint max-len, with URL/string ignores)
- **Trailing commas**: yes (all)
- **Line endings**: LF

These are enforced by Prettier — `pnpm format` auto-fixes all of them.

## TypeScript

- Strict mode is enabled — no implicit `any`
- `no-explicit-any` is currently shimmed off globally while type debt is resolved — avoid
  introducing new `any` even though ESLint won't block it
- Explicit return types are not enforced by ESLint (`explicit-function-return-type: off`) —
  add them on public API boundaries as good practice, but don't stress over private helpers
- Non-null assertions (`!`) are a warning — avoid them; prefer proper null checks
- Floating promises are an error — always `await` or explicitly `void` a promise
- **No nested ternaries** — not enforced by ESLint but strictly avoided; use `if/else`,
  an early return, or an IIFE (`(() => { ... })()`) instead

## Monorepo Boundaries

- **Shared types** between `core` and `quill` go in `packages/common/src/types/` with barrel exports
- **Shared utilities** go in `packages/common/src/utils/` — but only if they are truly
  isomorphic (safe to run in both Node and the browser). Before moving something to `common`, ask:
  - Does it use Node-only APIs (`fs`, `path`, `process`, `crypto`, `Buffer`)? → keep it in `core`
  - Does it use browser-only APIs (`window`, `document`, `localStorage`, `fetch` polyfills)? → keep it in `quill`
  - Is it pure logic with no runtime dependencies? → safe for `common`
- **`@boom/tsoa-client`** is auto-generated from `swagger.json` — never edit it manually.
  If API contracts change, rebuild with: `pnpm -F tsoa-client build`
- **Never install new packages** without explicit approval from the user

## Package Scripts

```bash
pnpm build          # Build all
pnpm test           # All unit tests
pnpm lint           # ESLint across all .ts/.tsx
pnpm format         # Prettier across all files
pnpm -r exec tsc --noEmit  # Full type check
```
