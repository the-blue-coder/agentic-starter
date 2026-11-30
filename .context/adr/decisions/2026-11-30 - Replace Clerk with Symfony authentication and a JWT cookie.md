---
type: decision
status: accepted
date: 2026-11-30
tags: [auth, security, stack]
affects: [[Symfony + Next.js + Contabo recipe]]
---

## Context

The starter's Next.js conventions, security rules, and Symfony + Next.js recipe made Clerk the only authentication option. The owner no longer wants Clerk, and recent projects already use LexikJWTAuthenticationBundle.

## Decision

Symfony owns authentication with LexikJWTAuthenticationBundle, and the JWT travels only in an `HttpOnly`, `Secure`, `SameSite=Lax` cookie with a short lifetime.

## Why not something else

- **Keep Clerk**: rejected by the owner.
- **No default authentication, chosen at `/architecture`**: rejected because the recipe would lose its ready-made authentication.
- **JWT in `localStorage` or a script-readable cookie with a long lifetime**, as an earlier project does: rejected because any script injection would steal a long-lived session.

## Consequences

- Positive: no third-party auth service, webhook, or user synchronisation.
- Negative / risk: each project must build login, registration, password reset, rate limiting, and CSRF protection itself; the recipe describes them but has not been run on a real install.
- Generates: existing projects keep their current authentication; `/update-workflow` does not migrate it.
