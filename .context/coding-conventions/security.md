# Security

> Cross-cutting - read this whenever you touch auth, an API route, a webhook, an env var, or the web server.
>
> Security and data isolation are listed under **Never simplify away** in `global.md`'s Absolute Directive. The decision ladder never applies to the rules below: "the minimum that works" is not a valid argument against any of them.
>
> A rule that names a tool (Symfony, LexikJWTAuthenticationBundle, Next.js, nginx) applies when the project uses it. With another tool, provide the same guarantee its way.

---

## Trust boundaries

Untrusted input enters at a few known places. Validate at the boundary, not deeper, and keep this table matching the project's real entry points.

| Boundary | Entry point (example) | Guard |
| --- | --- | --- |
| Browser → frontend | the request interception file (Next.js proxy) | Redirects visitors without a session cookie away from the signed-in route group |
| Browser → API | the API firewall (Symfony `security.yaml`) | An authenticator that verifies the token signature and expiry |
| Third-party service → API | its webhook route | Signature check on the raw body |
| Internal job → API | its webhook route (for example the backup runner) | Shared secret header check |

**A webhook route excluded from the firewall (`security: false`) has only its own check between the internet and your database.** Never add such a route without a signature or secret check.

---

## Authentication

The backend owns authentication (Symfony with LexikJWTAuthenticationBundle). A project whose `.context/architecture.md` records another provider keeps it and provides the same guarantees its way.

- **Passwords are stored with the framework's password hasher** and never compared in plain text, logged, or returned.
- **Login, registration, and password reset are rate limited** (Symfony `login_throttling` and the rate limiter), and their errors never reveal whether an account exists.
- **The JWT travels only in an `HttpOnly`, `Secure`, `SameSite=Lax` cookie** set by the backend: never in a response body, a URL, `localStorage`, or a cookie readable by JavaScript. Logout expires the cookie.
- **Tokens are short-lived** (hours, not months) and signed with a key pair kept out of Git.
- **Tokens are revocable.** Expiring the cookie does not stop a copied token: logout revokes it server-side (Lexik `blocklist_token`), in a store shared by every instance that survives a deploy. A password reset or change invalidates every token of that user (for example a token version stored on the user, copied into the token and compared on each request).
- **Cookie authentication needs CSRF protection**: `SameSite=Lax` does not stop a sibling subdomain, so every state-changing request that uses or sets the session cookie (login included) checks that its `Origin` is an allowed one and accepts only the API's JSON content types. A file upload is the one exception: `multipart/form-data` on explicitly listed routes only, with the same `Origin` check plus a required custom header that an HTML form cannot send. A webhook authenticated by its own secret or signature is exempt: it sends no `Origin`.
- **A password-reset link is single-use, expires quickly**, and only its hash is stored.

---

## Token authentication - what is verified, and what is not

Verify the **signature** (with the public key, or the provider's JWKS for a third-party token) and the **expiry** (`exp` / `nbf`) of every token, and treat everything you did not explicitly verify as untrusted.

- **Never make an authorization decision from a token claim.** Only the subject (`sub`) is trusted, and only to look up the local user. Revocation claims (`jti`, a token version) may only reject a token, never grant anything.
- **An email claim in a token is not verified.** The stored, verified address is the source of truth - never branch on a token's email.
- **The user identifier is the user's id (or the external provider's), never the email.** Emails change and can be re-registered. Never key a user, a permission, or a user scope check on one.
- **When a valid token auto-provisions the local user**, no code may assume "the user row exists ⇒ the webhook ran".
- When one auth instance serves more than one application, verify the `azp` claim against the frontend origin (or the audience claim) before trusting the token.

---

## Data isolation - the last line of defense

Every user-scoped resource MUST be scoped to the current user at the **data layer**, not only by the firewall. The firewall is configuration and can be misconfigured; a data-layer scope cannot be bypassed by a routing mistake. With no authenticated user, the scope yields an empty result, never an unfiltered query.

With Symfony, the full rule, including the mandatory empty result when no user is authenticated, lives in `coding-conventions/symfony.md` → *Data isolation - user scoping*. Read it before adding any entity that belongs to a user: implement the shared scoping interface on it, never re-author the extension, and never hand-write an `andWhere()` for user scoping.

- Never expose a raw entity or record whose serialization leaks another user's data - check the exposed groups or fields on every new property.
- Never accept a user id or a tenant id from the request body. Derive it from the authenticated token, always.

---

## Webhooks

- **Compare secrets and signatures in constant time** (PHP `hash_equals()`, Node `crypto.timingSafeEqual()`), never with `===` - a plain comparison leaks the secret through timing.
- **Verify the signature before parsing the body**, and before any side effect. Answer `401` before decoding anything.
- **Reject stale timestamps.** A signature alone does not stop a replay - a captured request stays valid forever without a freshness check. Enforce a ±5 minute window on every signed webhook.
- **Signature verification belongs in a service, not the controller or route handler**, unit-tested against replay, tampering, and header stripping.
- Sign over the **raw body**, never over a re-encoded structure - re-encoding changes bytes and breaks the signature.
- A webhook that triggers a non-repeatable side effect must also be idempotent (with Symfony, see `symfony.md` → *Idempotent endpoints*).

---

## Secrets and env vars

`.env` files are **committed**. That single fact drives every rule here.

- **A committed `.env` never holds a real secret value.** Placeholders only (`change-me-in-production`, `whsec_change-me`, `CHANGE_ME`, or empty). Real values go in `.env.local` (gitignored) locally, and in the server's environment in production.
- **A variable with a public prefix (`NEXT_PUBLIC_`, `GATSBY_`) is baked into the client bundle at build time and is public.** Never put a secret behind such a prefix.
- **Dev-grade placeholders (application secret, database password) must be replaced with generated values before production** - this is a deploy checklist item, not an optional hardening step.
- Never log, never echo, and never put in an error message: tokens, secrets, `DATABASE_URL`, or anything derived from them.
- Never write a real secret into `.context/`, `CHANGELOG.md`, a spec, or a commit message.

---

## CORS

Know whether the CORS origin setting is a literal or a **regular expression** (`nelmio_cors.yaml` with `origin_regex: true` makes `CORS_ALLOW_ORIGIN` a regex).

- **A regex origin is anchored with `^` and `$`, with every dot escaped.** A safe local default:
	```
	CORS_ALLOW_ORIGIN=^https?://(localhost|127\.0\.0\.1)(:[0-9]+)?$
	```
- Never `.*`, never `*`, never an unanchored fragment - `^https://app\.example\.com$` matches one origin; `https://app.example.com` matches `https://app-example-com.attacker.test` too.
- Never widen it to a whole domain (`^https://.*\.example\.com$`) unless every subdomain is under your control - one forgotten DNS record is a full CORS bypass.
- Allow only the headers real requests need (typically `Content-Type` and `Authorization`).

---

## Error responses - never leak internals

The contract is `{ "message": "..." }` (see `global.md` → *Error Handling*). The message is user-facing.

- **Never return an exception message straight to the client.** A database dump or storage failure message carries the database host, the database user, or a bucket path. Return a generic message (for example `Backup failed.`) and keep the detail server-side.
- Never return a stack trace, a file path, a SQL fragment, or a class name.
- Authentication failures stay generic - a token reason (`Token has expired.`) is acceptable, but it must never grow into "no user with that email".
- Do not let the response distinguish "does not exist" from "not yours" for a user-scoped resource - both are `404`.

---

## Rate limiting

Check whether the project has a limiter (framework or web server) and never assume it does. Anything that can be brute-forced or that costs money needs one before it ships:

- Webhook endpoints (unauthenticated by design).
- Any endpoint that sends an email, triggers a backup, calls a paid third-party API, or writes a file.
- Any endpoint accepting a user-supplied identifier that could be enumerated.

Use the framework's limiter (Symfony `framework.rate_limiter`), keyed on the authenticated user where there is one, on the client IP otherwise. A client IP behind a reverse proxy is only trustworthy when the proxy sets `X-Forwarded-For` and the application trusts that proxy only. A certbot renewal can strip that header (see `infra.md`).

---

## Transport and HTTP headers

Redirect `80 → 443`, terminate TLS, and set these at **server** level (nginx example):

```nginx
add_header Strict-Transport-Security "max-age=2592000" always;
add_header X-Content-Type-Options "nosniff" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
server_tokens off;
```

- **Server level, not inside `location /`.** Certbot rewrites that block on every renewal and would drop them - the same trap that strips the proxy headers (see `infra.md`).
- **`add_header` does not merge.** Adding one `add_header` inside a `location` block silently discards every header inherited from the server block. If you add one there, re-declare all of them.
- **Start HSTS at 30 days.** Raise it to `max-age=31536000` once the domain is confirmed HTTPS-only for good, and add `includeSubDomains` only when every subdomain is HTTPS too - a wrong HSTS value cannot be taken back for the length of its max-age.
- `X-Frame-Options: SAMEORIGIN` and the CSP go on the host that serves the UI - an API host has no UI to frame.
- **Roll a CSP out as `Content-Security-Policy-Report-Only`**, fix what the browser console reports, then enforce it. List the origins the project really uses, never a bare `*` or `https:` source.
- A web server upload limit (`client_max_body_size`) is set only where uploads are expected. Any upload endpoint still enforces its own size, extension, and MIME limits in the application - the server limit is a guardrail, not validation.

---

## Frontend

- **The route guard lives in one place, the request interception file, and nowhere else.** Never re-implement an auth check in a page, a layout, or a hook - see `ai-workflow-rules.md` → *Protected Files*.
- That guard protects **navigation**, not data. The API re-authenticates every request independently; never rely on the frontend having hidden a button.
- Never put a secret in a client component or in any public-prefixed variable.
- Raw HTML injection (`dangerouslySetInnerHTML`, Twig `raw`) is allowed only for the blocking theme script (see `nextjs.md`) and, in a CMS-fed site, reviewed CMS-authored content (see `gatsby.md`). Never use it with a value that comes from the API, the URL, or user input.
- Never build a redirect target from unvalidated user input - validate it against a known list (for example the supported locales) before redirecting.

---

## Dependencies

See `global.md` → *Library Usage* for when a new dependency is justified. Security-specific:

- Never hand-roll crypto, token parsing, signature verification, or password handling. Use the library.
- Vet maintenance activity and known CVEs before proposing a dependency, and never add one without the user's explicit approval.

---

## Quick Reference

| You're about to... | Instead |
|---|---|
| Compare a secret with `===` or `==` | A constant-time comparison (`hash_equals()`, `timingSafeEqual()`) |
| Add a webhook route outside the firewall | Verify a signature or secret in its handler |
| Trust `email` (or any claim) from a token | Only `sub` is trusted; email comes from the stored, verified address |
| Key a user or a user scope check on email | The user's id |
| Treat an expired cookie as a logout | Revoke the token server-side; revoke all of them on a password change |
| Store the JWT in `localStorage` or a script-readable cookie | `HttpOnly`, `Secure`, `SameSite=Lax` cookie set by the backend |
| Take a user id from the request body | Derive it from the authenticated token |
| Add a user-scoped entity | Scope it at the data layer (Symfony: `UserScopedInterface`, creating the interface and extension if absent) |
| Return an exception message to the client | Generic `{ "message": ... }`, log the detail server-side |
| `404` vs `403` on someone else's record | Always `404` - do not confirm it exists |
| Put a real secret in a committed `.env` | Placeholder in `.env`, real value in `.env.local` / server env |
| Put a secret behind a public prefix | Drop the prefix - it ships to the browser |
| Set `CORS_ALLOW_ORIGIN` to `.*` or an unanchored value | Anchored regex with escaped dots: `^https://app\.example\.com$` |
| Ship an email / payment / backup endpoint with no limiter | Add a rate limiter first |
| Re-check auth in a page or hook | It belongs in the request interception file |
