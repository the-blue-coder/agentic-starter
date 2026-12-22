# Stack recipe: Symfony + Next.js + Contabo

> **Last validated: 2026-09-20.** This recipe pins no version: install the latest stable releases, then fix them in the project (committed lockfiles, explicit image tags). Snippets are examples as of that date - check them against the official documentation of the installed versions. See "Freshness check" below.
>
> Pairs with these coding-conventions files: `php.md`, `symfony.md`, `typescript.md`, `react.md`, `nextjs.md`, `tailwind.md`, `ui.md`.
> Reference recipe for a stack decision approved through /architecture. Part 3 collects the additional inputs required for this stack-specific setup.

## Freshness check (do this before following Part 3 or Part 4)

Tools move faster than this file. Before scaffolding or auditing anything:

1. Look up the current stable releases of the tools in the Stack table below (Symfony, Next.js, API Platform, LexikJWTAuthenticationBundle, Tailwind and the others) - a quick web check is enough, no need for exhaustive research.
2. If a snippet or pattern here is stale (a new major version, a deprecated API, a changed recommended pattern), don't silently follow the old instructions and don't silently switch to the new one either:
   - Tell the user what changed and what you're switching to.
   - **Update this file in place** (snippets and gotchas, without adding version numbers; name a version only for a gotcha that exists in it alone) so the next project init starts from the corrected version instead of drifting back into the same staleness.
   - Bump the "Last validated" date above.
3. If everything checks out, bump the date anyway - it tells the next run this was actually re-verified, not just copy-pasted forward.

This makes the recipe a living document, the same way `.context/coding-conventions/*.md` already are - it should improve every time it's used, not just the first time it was written.

One paragraph description (for architecture selection): **Symfony + API Platform backend, Next.js (App Router) frontend, Symfony authentication with a JWT cookie, Docker Compose, deployed to a Contabo VPS behind nginx + certbot, with GitHub Actions CI/CD.**

---

## Part 1 - Reference architecture

Reference architecture for /architecture. Use it to inform the project-specific decision; do not copy it over the approved architecture without adapting it to the product constraints.

### Stack

| Layer          | Technology                        | Role                              |
| -------------- | --------------------------------- | --------------------------------- |
| Backend        | Symfony + API Platform            | REST API (JSON-LD)                |
| PHP runtime    | FrankenPHP (Caddy)                | Serves Symfony in the backend container - no PHP-FPM, no inner nginx |
| Static analysis | PHPStan level 8 + Symfony/Doctrine extensions | Local (`composer phpstan`) and in the GitHub workflow |
| JS packages    | pnpm                              | Every JavaScript dependency and script - never npm or yarn |
| Database       | PostgreSQL + Doctrine ORM         | Persistence                       |
| Cache          | Redis                              | Messenger queue, token blocklist and rate limiter counters; the application cache is not wired to it (see `backend/config/packages/cache.yaml`) |
| Async          | Symfony Messenger                 | Background jobs, consumed by a `worker` service |
| Frontend       | Next.js (App Router)              | UI - SSR + client                 |
| Styling        | Tailwind CSS + shadcn/ui          | Design system                     |
| Server state   | TanStack Query                    | Fetch, cache, revalidate          |
| Client state   | Zustand                           | Global UI state                   |
| Forms          | React Hook Form + Zod             | Validation + submission           |
| Auth           | Symfony Security + LexikJWTAuthenticationBundle | Accounts, JWT in an HttpOnly cookie |
| i18n           | next-intl                         | Translations                      |

`[POSTGRES_MAJOR]` is the major version of PostgreSQL: the latest stable one for a new project, the one already running for an existing database. Tag the image with it explicitly (never `latest` or no tag), and keep the tag and `serverVersion` identical.

### Repo Structure

```
/
├── backend/                  - Symfony + API Platform
├── frontend/                 - Next.js + pnpm
├── infra/                    - deploy scripts + nginx configs
├── docker-compose.yml        - shared service definitions (backend + frontend, both Docker)
├── docker-compose.override.yml - local overrides (ports, bind mounts, hot reload)
├── docker-compose.prod.yml   - prod overrides (env, restart policies, build targets)
└── CHANGELOG.md
```

### Indentation - tabs, never spaces

Tabs (width 4) in the backend and the frontend, generated code reformatted, YAML and tool-formatted files (`config/reference.php` included) excepted: see `.context/coding-conventions/global.md` → *Formatting*. Setup specifics for this stack:

- **`.editorconfig`**: the Symfony recipe creates `backend/.editorconfig` with `indent_style = space`. Right after installing it, set `indent_style = tab` (keep `indent_size = 4`; keep `indent_style = space` with `indent_size = 4` only for the YAML blocks, `[*.{yml,yaml}]` and the `compose.*.yaml` block) and add the same file at the repository root so the frontend follows it.
- **Prettier**: its files go in `frontend/`, and also in `backend/` if it ships Twig, JS or CSS.

### Frontend `src/` Tree (mandatory)

Initialize with `src/` (answer **Yes** to `create-next-app`'s "Would you like to use `src/` directory?").

```
src/
├── app/
│   ├── (auth)/              # Public route group - no layout
│   │   └── [page]/
│   │       ├── components/
│   │       │   ├── hooks/
│   │       │   │   └── use[Component].ts
│   │       │   └── [Component].tsx
│   │       ├── hooks/
│   │       │   └── use[Page].ts
│   │       └── page.tsx
│   ├── (dashboard)/         # Protected route group - sidebar layout
│   │   ├── hooks/
│   │   │   └── use[Layout].ts
│   │   ├── layout.tsx
│   │   └── [section]/
│   │       ├── components/
│   │       │   ├── hooks/
│   │       │   │   └── use[Component].ts
│   │       │   └── [Component].tsx
│   │       ├── hooks/
│   │       │   └── use[Page].ts(x)
│   │       ├── page.tsx             # List
│   │       ├── new/page.tsx         # Create
│   │       └── [id]/page.tsx        # Detail
│   ├── layout.tsx
│   └── page.tsx
├── components/
│   ├── ui/                  # shadcn/ui primitives
│   └── [domain]/            # Domain-specific components
├── hooks/                   # Reusable hooks (client)
├── i18n/
│   ├── en.json              # English translations
│   └── fr.json              # French translations (add more locales here)
├── lib/
│   ├── [domain]/            # Domain module: types, constants, parsers, api, server, index (see nextjs.md)
│   ├── shared/              # Cross-domain helpers and constants (APP_NAME, MERCURE_URL, error wording, HTTP wrapper, formatters)
│   ├── api.ts               # Fetch wrapper - sends the session cookie, 401 redirect
│   ├── i18n.ts              # next-intl config: routing, navigation, getRequestConfig
│   └── utils.ts             # Pure helpers (cn, formatAmount…) - NO utils/ subfolder
├── schemas/                 # Zod schemas + inferred form types
└── store/                   # Zustand stores (useUIStore…)
```

### Backend `src/` Layout

API Platform JSON API. The full folder rules are in `.context/coding-conventions/symfony.md` (`src/` layout table); tests mirror `src/` under `tests/`.

```
src/
├── ApiResource/       - Non-entity API Platform resources (custom read models)
├── Controller/        - Thin controllers
├── Doctrine/          - ORM query extensions and filters (user scoping, search filters)
├── Dto/               - Shared input/output value types
├── Entity/            - Doctrine entities carrying #[ApiResource] (+ Entity/Trait/)
├── EventListener/     - Kernel and security event listeners
├── Exception/         - Domain and integration exceptions
├── Message/           - Messenger messages (async work)
├── MessageHandler/    - Their handlers
├── Repository/        - All queries (never in services)
├── Security/          - Auth-adjacent classes not owned by a bundle
├── Service/           - Use-case orchestration and cross-object domain services (*Service only), grouped in Service/<Domain>/ subfolders by business domain once there is volume (see symfony.md)
├── State/             - API Platform state providers and processors
└── Validator/Constraints/ - Custom validation constraints
```

Entity invariants and the service boundary: see `.context/coding-conventions/symfony.md` → *Repositories, domain objects, and services*.

### Component & Hook Placement

Components, hooks (each in a `hooks/` folder next to its component, never beside it), domain modules (`src/lib/[domain]/`, with `server.ts` for Server Components, no `services/` folder) and tests (`frontend/tests/`, mirroring `src/`): see `.context/coding-conventions/nextjs.md` → *File and folder structure*, *Hook file placement* and *Domain modules*, and `react.md` → *Test file placement*.

### Scripts That Must Run Before First Paint

For the rare case where something has to happen before the browser paints
(e.g. a dark-mode class on `<html>` to avoid a flash of the wrong theme, or
scrolling to an anchor on a direct link) - a regular Client Component's
`useEffect` is too late: it only runs after React hydrates, well after first
paint. Use a blocking inline `<script>` as the first child of `<head>` in the
root `layout.tsx`, as `.context/coding-conventions/nextjs.md` → *Theme flash
prevention* shows. Reserve it for this specific problem; everything else that
can afford to run after first paint stays a normal Client Component/hook.

Any DOM element the script touches (e.g. an id it scrolls to) must already be
in the server-rendered HTML, not something a Client Component renders in after
hydration - the script runs before that exists.

### Key Invariants

- The `<main>` landmark lives **only** in route group layouts - never in individual pages or client components.
- The API contract (backend-defined routes, UUID string ids): `.context/coding-conventions/global.md` → *API Contract*. The auth guard: `.context/coding-conventions/nextjs.md` → *Authentication*.

### System Boundaries

- `backend/` - owns all data, business rules, and API responses.
- `frontend/` - owns all UI; consumes the API; never accesses the DB directly.
- `infra/` - owns deployment scripts and nginx config; no application logic.

### Storage Model

- **PostgreSQL**: all persistent data via Doctrine entities.
- Money (integer cents) and timestamps: `.context/coding-conventions/symfony.md` → *Entity conventions*.

### Testing

Default for the `## Testing` section of `.context/architecture.md` (TDD loop: `.context/coding-conventions/tdd.md`):

| Level | Tool | Location | Command |
| ----- | ---- | -------- | ------- |
| Backend unit | PHPUnit | `backend/tests/` (mirrors `src/`) | `docker compose exec -T -e APP_ENV=test backend sh bin/native.sh php bin/phpunit --no-coverage`, one file: `docker compose exec -T -e APP_ENV=test backend sh bin/native.sh php bin/phpunit tests/<path>/<Name>Test.php --no-coverage` |
| Backend integration / API | PHPUnit `WebTestCase` | `backend/tests/` (mirrors `src/`) | Same as above |
| Frontend logic (hooks, utils) | Jest | `frontend/tests/` (mirrors `src/`), `*.test.ts` | `pnpm test --ci` |
| Frontend components | Jest + React Testing Library | `frontend/tests/` (mirrors `src/`), `*.test.tsx` | `pnpm test --ci` |
| End-to-end | Playwright (`testDir: "./tests/e2e"` and `outputDir: "./tests/test-results"` in `frontend/playwright.config.ts`, the second gitignored) | `frontend/tests/e2e/` | `pnpm exec playwright test` |

> Backend commands run inside the backend container, through `bin/native.sh`: it runs them on a native copy of the code, because on Docker Desktop for Windows the bind-mounted code goes through a slow file share and PHPUnit runs about 40 times slower there. Never run PHPUnit or PHPStan on the bind mount directly (`.context/coding-conventions/symfony.md` → *Run PHPUnit and PHPStan through `bin/native.sh`*). Under Topology B, replace `backend` with `backend_a`.

`Test command:` and `Typecheck command:` of `.context/project-settings.md` (Topology B: `backend_a`), each followed by the frontend's with `&&`:

- `docker compose exec -T -e APP_ENV=test backend sh bin/native.sh php bin/phpunit --no-coverage`
- `docker compose exec -T backend sh bin/native.sh sh -c "APP_ENV=dev php bin/console cache:warmup -q && composer phpstan"`

### Auth and Access Model

- **Symfony owns authentication**: a `User` entity with a hashed password, the `json_login` firewall with `login_throttling`, and LexikJWTAuthenticationBundle. The rules are in `.context/coding-conventions/security.md` → *Authentication*; follow the bundle's documentation for the installed version.
- **The token identifies the user by id, not email**: `getUserIdentifier()` returns the UUID and `user_id_claim` is `sub`. Login looks the user up by email through one user provider, the JWT authenticator by id through another, and every firewall names its `provider`.
- **The JWT is set as an `HttpOnly`, `Secure`, `SameSite=Lax` cookie** (`set_cookies`; enable the cookie token extractor and disable the `authorization_header` one, which is on by default), removed from the response body, with a short `token_ttl`. The frontend and API are on subdomains of one domain, so the cookie's `Domain` comes from `AUTH_COOKIE_DOMAIN`: the narrowest domain covering both (the frontend domain itself when the API is `b.<frontend-domain>`), never one shared with other applications; empty locally. CORS allows credentials for the frontend origin only, and cookie-authenticated or login state-changing requests are rejected when their `Origin` is not allowed (secret or signed webhooks are exempt).
- **Tokens are revocable**: logout blocklists the token, and a password reset or change invalidates every token of the user (§3.2).
- Endpoints: `POST /api/login`, `POST /api/logout` (revokes the token and expires the cookie), `GET /api/me`, and with registration `POST /api/register`; password reset by emailed single-use link.
- Auth guard in `src/proxy.ts`, around the `(dashboard)` route group: `.context/coding-conventions/nextjs.md` → *Authentication*.
- **Every user-scoped API resource MUST implement `UserScopedInterface`**, so `CurrentUserScopeExtension` scopes its queries to the authenticated user and yields an empty result (never an unfiltered query) when nobody is authenticated. See `.context/coding-conventions/symfony.md` → _Data isolation - user scoping_.

---

## Part 2 - Infra reference

Paste this into `.context/infra.md` verbatim (fill in real domains/ports as they're assigned):

### Overview

> Two possible topologies - keep only the one this project uses, delete the other.

**Topology A - single instance per service (default):**

- **Server**: Contabo VPS, Ubuntu
- **Web server**: nginx + certbot (SSL)
- **Backend**: Docker (FrankenPHP) - `b.[project].domain.com` on port [XXXX]
- **Frontend**: Docker (Next.js standalone) - `[project].domain.com` on port [XXXX]
- **Deploy path**: `/home/www/[project-name]`

**Topology B - rolling zero-downtime deploy (2 instances per service):**

- **Server**: Contabo VPS, Ubuntu
- **Web server**: nginx + certbot (SSL)
- **Backend**: Docker (FrankenPHP) - `b.[project].domain.com`, 2 instances behind nginx: port [XXXX] (`backend_a`) and port [XXXX] (`backend_b`)
- **Frontend**: Docker (Next.js standalone) - `[project].domain.com`, 2 instances behind nginx: port [XXXX] (`frontend_a`) and port [XXXX] (`frontend_b`)
- **Deploy path**: `/home/www/[project-name]`
- nginx load-balances both instances of each service via a static `upstream` block with passive health checks; `infra/deploy.sh` updates one instance at a time with a health check (`GET /api/health`) before moving to the next, so a deploy never interrupts service. `/scale-deploy` converts a live project to it (and back) and holds the full mechanics.

### Docker (backend + frontend)

**Topology A - single instance:**

- `docker-compose.yml` (root) - shared service definitions for postgres + redis + backend + worker + frontend.
- `docker-compose.override.yml` (root) - **local only** - ports, bind mounts, hot reload.
- `docker-compose.prod.yml` (root) - **prod only** - production overrides (env, volumes, restart policies, build targets).
- Locally, the backend and the frontend use their production ports `[BACKEND_PORT]` and `[FRONTEND_PORT]` (§ Ports in the setup questions).
- **Production ports are bound to the loopback** (`"127.0.0.1:<port>:<container-port>"` in `docker-compose.prod.yml`, every instance, both topologies): the host nginx is the only client. A bare `"<port>:80"` publishes the app on every interface past nginx and `ufw` does not stop it (see Known Gotchas). Postgres and Redis publish no port.
- `vendor/` **must** be in `backend/.dockerignore` - never copy Composer dependencies into the build context.
- `backend/Dockerfile` is multi-stage on `dunglas/frankenphp` (a shared base, a `dev` target, an immutable `prod` target); `backend/frankenphp/` holds the `Caddyfile`, the PHP ini overrides in `conf.d/`, and `docker-entrypoint.sh`. See `.context/coding-conventions/symfony.md` (Runtime - FrankenPHP).
- `frontend/Dockerfile` is multi-stage (`dev` / `builder` / `runner`): local dev runs the `dev` target with the source bind-mounted (hot reload); prod builds the Next.js **standalone** output (`output: "standalone"` in `next.config.ts`) and runs it from the minimal `runner` stage.
- `NEXT_PUBLIC_*` vars are **build-time**: `next build` bakes them in from the committed `frontend/.env`. `frontend/.env.local` is excluded via `.dockerignore` so prod builds never bake in local dev values.

**Local dev (single command, from the project root):**

```bash
docker compose up    # postgres + redis + backend + worker + frontend - API at http://localhost:[BACKEND_PORT], app at http://localhost:[FRONTEND_PORT]
```

**One local stack per worktree** (both topologies): `docker-compose.worktree.yml` (root, committed) gives a git worktree's stack its own container names, host ports and local URLs; only a worktree loads it, through the `.env` that `.context/scripts/worktree-stack.sh` writes there. Worktree slot `n` publishes each port at its default `+ 10 * n` (backend `8010`, frontend `3010` for the first), the lowest slot free on the machine, recorded in `~/.worktree-stacks`. Its stack has its own database and is removed with `docker compose down -v` when the worktree is; a Composer cache volume shared by every worktree stack of the project survives. `backend/var/cache` is a container volume (not visible from Windows: run `cache:clear` in the container).

**Topology B - rolling zero-downtime deploy:**

- `docker-compose.yml` (root) - postgres + redis + `backend_a`/`backend_b` + one `worker` + `frontend_a`/`frontend_b`, defined via `x-backend`/`x-frontend` YAML anchors. Only `backend_a`/`frontend_a` carry a `build:` block - `backend_b`/`frontend_b` just reference the resulting image tag. **Never add `build:` to both instances of a pair** - building the same image tag concurrently races (`failed to solve: image "...:latest": already exists`).
- `docker-compose.override.yml` (root) - **local only** - ports/bind mounts/hot reload for the `_a` instance only. Local dev doesn't need 2 instances, only prod does.
- `docker-compose.prod.yml` (root) - **prod only** - production overrides for both instances of both services, via anchors.
- Backend on ports **[XXXX]**/**[XXXX]** (`_a`/`_b`), frontend on **[XXXX]**/**[XXXX]** (`_a`/`_b`) in prod; locally just the `_a` ports (single instance).
- `vendor/` **must** be in `backend/.dockerignore` - never copy Composer dependencies into the build context.
- `frontend/Dockerfile` is multi-stage (`dev` / `builder` / `runner`), same as Topology A.
- `NEXT_PUBLIC_*` vars are **build-time**, same as Topology A.

**Local dev (from the project root) - only the `_a` instances run:**

```bash
docker compose up postgres redis backend_a worker frontend_a    # API at http://localhost:[BACKEND_PORT], app at http://localhost:[FRONTEND_PORT]
```

**Production** - every compose command on the server (scripts included) uses both compose files and both `--env-file` flags (the later one wins), since Compose does not read a service's `env_file` for `${VAR}` interpolation:

```bash
docker compose --env-file ./backend/.env --env-file ./backend/.env.prod.local -f docker-compose.yml -f docker-compose.prod.yml
```

> nginx on the **host** (not dockerized) proxies each domain to the port published by its container (frontend / backend). Run `infra/first-deploy.sh` once before `infra/nginx/setup.sh` so the containers are up and listening on those ports first.

### Env Variables

- `.env`, `.env.local` and `.env.example`: see `.context/coding-conventions/global.md` → *Project-wide*.
- Backend env vars must be declared in **both** `backend/.env` AND `docker-compose.prod.yml`'s (root) `environment:` section (as `${VAR}`) - secrets excepted, see *Production secrets* below.
- After adding a new backend env var → recreate: `docker compose up -d --force-recreate backend`.
- **Local secrets**: `sh infra/local-env.sh` creates the gitignored `backend/.env.local` and `frontend/.env.local` from their `.env.local.example` and generates every local secret still empty, keeping values already set. Every worktree stack runs it too. A new local secret gets its `fill_secret` line there.
- **Port-dependent local URLs** are repeated in `docker-compose.worktree.yml`, with the worktree's ports (see *One local stack per worktree*).
- **Production secrets** live in `backend/.env.prod.local` on the server (untracked, excluded in `backend/.dockerignore`), listed in the `env_file` of the backend and the worker in `docker-compose.prod.yml`. Never also declare them under `environment:`, which would override them with the committed placeholder.
- **Database password**: `POSTGRES_PASSWORD` is set only in `backend/.env.prod.local` (empty in the committed `backend/.env`). It reaches `postgres` and `DATABASE_URL` through `${POSTGRES_PASSWORD}` interpolation, the one secret that goes under `environment:`, and `docker-compose.prod.yml` refuses to start without it. Use URL-safe characters.

### Messenger worker

- One `worker` service in both topologies, never one per backend instance: same image, env, secrets and volumes as the backend, no port, restarted on failure and recreated by a deploy that changes its image or configuration.
- A deploy recreates it only after the migrations, so new code never runs against an old schema; until then the old worker keeps running, so a migration must stay compatible with it. The scripts recognise workers by name: every worker service is named `worker...`.
- Locally, after a code or config change: `docker compose restart worker`. Logs: `docker compose logs worker`.

### Nginx

- Configs named after the domain:
  - `infra/nginx/[project].domain.com` - frontend
  - `infra/nginx/b.[project].domain.com` - backend
- Setup script: `infra/nginx/setup.sh` - installs config + runs certbot.
- **Topology B only (rolling deploy)**: each config defines an `upstream` block listing both instances (`max_fails=1 fail_timeout=5s` per server, `proxy_next_upstream error timeout`, `proxy_connect_timeout 2s`), and `proxy_pass` targets the upstream name instead of `http://localhost:<port>`. Config is static and never reloaded by the deploy script - nginx's passive health checks route around whichever instance is currently down.

### Content-Security-Policy

Set on the frontend host only, at server level, as `Content-Security-Policy-Report-Only`: it blocks nothing. Per project:

- Replace the backend domain; add every other origin the browser loads from or calls (S3/CDN images, fonts, embeds, payment widgets).
- Remove the Google Analytics hosts if declined, and the Mercure hub if declined (otherwise set its public URL).
- Microsoft Clarity: add `https://*.clarity.ms` to `script-src`, `img-src` and `connect-src`, and `https://c.bing.com` to `img-src`.

Then browse every page (sign-in, theme switch, real-time features) with the browser console open, fix the reported violations, and rename the header to `Content-Security-Policy`. `'unsafe-inline'` in `script-src` is there for Next.js's inline scripts and the theme script, so this policy does not stop injected inline script; a nonce-based policy set by the request interception file would (see the Next.js documentation), at the cost of dynamic rendering.

### Deploy Scripts

- `infra/deploy.sh` - triggered via GitHub Actions on push to `main`.
- `infra/first-deploy.sh` - run **once** on the server to set up the environment (clone repo if not already present, build and start backend + frontend containers); the git clone must be conditional: `[ ! -d ".git" ] && git clone ...`.
- **Topology A (single instance)** - deploys are **build-before-swap**: `infra/deploy.sh` builds new images while the old containers keep serving, then `up -d` only recreates the services whose image changed, the worker last, after the migrations - minimal downtime, and a broken build (`set -e`) never touches the running site.
- **Topology B (rolling deploy)** - `infra/deploy.sh` builds once, runs the migrations in `backend_a` as soon as it is healthy, and rolls `backend_a` → `backend_b` → `frontend_a` → `frontend_b` one at a time: `up -d --no-deps <instance>`, poll that instance's own `/api/health` directly (bypassing nginx) until 200 or `HEALTH_TIMEOUT` (60s), only then move to the next; the worker is recreated once both backends run the new code. If an instance never becomes healthy, the script aborts (`exit 1`) and leaves the other, still-serving instance untouched. `infra/first-deploy.sh` starts all 4 instances (`up -d --build --wait`), migrates with `exec` in `backend_a`, then starts the worker - nothing is live yet, so no rolling logic is needed.

### GitHub Actions

- **Secrets**: `CONTABO_HOST`, `CONTABO_USER`, `CONTABO_SSH_PRIVATE_KEY`.
- **PHPStan job**: `.github/workflows/deploy.yml` has a `quality` job (`PHPStan`) that builds the backend image in its dev configuration (`docker-compose.yml` + `docker-compose.override.yml`), starts only `backend` (and its database), and runs `composer phpstan` inside it. The `deploy` job has `needs: quality`, so a PHPStan failure blocks the deploy. The same command runs locally: `docker compose exec backend composer phpstan` (`backend_a` under Topology B). Setup and configuration: `.context/coding-conventions/php.md` (Static analysis - PHPStan).
- **Naming convention**: workflow name is `Deploy to Contabo` - never `Deploy on Contabo`. Applies to `name:` (top-level), `jobs.<job>.name:`, and `steps.- name:`.

### Known Gotchas

#### Published ports - always bind to 127.0.0.1

A production compose `ports:` entry such as `"8013:80"` listens on `0.0.0.0` and `[::]`, so the container answers directly from the Internet, bypassing nginx (no HTTPS, none of its headers or limits). Docker publishes through its own iptables rules, so an inactive or default-deny `ufw` does not block it. Always write `"127.0.0.1:8013:80"` for every instance in `docker-compose.prod.yml` and point nginx at `127.0.0.1:<port>`. A public port also lets a client send its own `X-Forwarded-For` straight to the application, which trusts private proxy ranges, and so slip past IP rate limits. Check a deployed project on the server, as the deploy user (no root needed): `docker ps --format '{{.Names}}' | while read -r c; do docker port "$c" | grep -v ' 127\.0\.0\.1:' | sed "s/^/$c /"; done` must list nothing for the app. Services that must be public on purpose (a shared hub, for example) are the only exception.

#### PostgreSQL volume - mount `/var/lib/postgresql`

From PostgreSQL 18, the official image keeps its data in a major-version subfolder of `/var/lib/postgresql`: mount that folder, in every compose file, never `/var/lib/postgresql/data`. A server already running an older major keeps its mount and image tag until its data is migrated: changing the mount alone can start an empty database. Take a backup and check that it restores, then migrate (`pg_dump` / restore or `pg_upgrade`).

#### Docker nginx - DNS caching after backend container recreation

Applies only when nginx runs in its **own container** (separate from the FrankenPHP backend container, proxying to it by hostname with `proxy_pass http://backend:80`). Nginx resolves the `backend` hostname at startup and caches the IP. When the backend container is recreated on deploy it gets a new Docker-assigned IP, and nginx keeps the stale one → 502 until nginx itself is restarted.

Fix: use Docker's internal resolver with a short TTL **and** a variable upstream (the variable is what forces re-resolution at request time - a literal hostname in `proxy_pass` ignores the resolver):

```nginx
resolver 127.0.0.11 valid=5s ipv6=off;

location / {
	set $upstream http://backend:80;
	proxy_pass $upstream;
	...
}
```

Does **not** apply to this recipe's default architecture, where the host's nginx (not dockerized) proxies to the port the backend container publishes.

#### Nginx + Certbot - proxy headers stripped on renewal

The certbot renewal config uses `installer = nginx`, which rewrites the `location /` block on every `certbot renew` and strips all `proxy_set_header` directives.

Consequence: `X-Forwarded-For` missing → `$request->getClientIp()` returns the Docker bridge IP (e.g. `172.26.0.1`).

**Always do both on every project:**

1. The backend nginx `location /` block must contain:

   ```nginx
   proxy_http_version 1.1;
   proxy_set_header Host $host;
   proxy_set_header X-Real-IP $remote_addr;
   proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
   proxy_set_header X-Forwarded-Proto $scheme;
   client_max_body_size 20M;
   ```

2. Create `/etc/letsencrypt/renewal-hooks/deploy/restore-nginx-proxy-headers.sh` that re-applies these headers if missing, then reloads nginx.

### Test Commands (reference only - do not run automatically)

**Backend:**

```bash
# Static analysis (PHPStan level 8) - run it before every commit
docker compose exec -T backend sh bin/native.sh sh -c "APP_ENV=dev php bin/console cache:warmup -q && composer phpstan"
```

```bash
docker compose exec -T -e APP_ENV=test -e APP_SECRET=test-secret backend \
	sh bin/native.sh php bin/phpunit --no-coverage
```

> Topology B (rolling deploy): replace `backend` with `backend_a`.

**Frontend** (from `frontend/`):

```bash
pnpm lint
pnpm test --ci --passWithNoTests
```

---

## Part 3 - New project setup (run after architecture approval)

> **Prerequisites**: Ask the user to make sure **Docker Desktop is running** before proceeding.

### 3.0 Stack-specific information to collect

Skip any question already answered in `.context/architecture.md` (for example the hosting target and domains recorded by `/architecture`) and reuse that answer.

1. **Frontend domain** - e.g. `my-app.example.com`
2. **Backend domain** - e.g. `b.my-app.example.com`
3. **Ports**:
   - Local: the same ports as production, `[FRONTEND_PORT]` and `[BACKEND_PORT]` below (the `_a` instance's under rolling deploy) - single instance, even if rolling deploy is enabled below. Every local URL that holds a port (site, API, auth issuer and audience, E2E base URL) uses them.
   - **Rolling zero-downtime deploy** - should this project run 2 instances per service (frontend + backend) behind nginx, rolled one at a time with a health check before moving to the next? (default: **no** - only add this complexity if the project expects significant production traffic). Reuse the instance count the user chose at `/architecture` (`Hosting` row of `.context/architecture.md`); if it is missing, ask the user, and never infer it from another project on the server or recommend **yes** on your own.
     - **No** (default) → Prod: 1 port for frontend, 1 port for backend.
     - **Yes** → Prod: set up a single instance with 1 port each, exactly as below; once the first deploy works (§3.7), run `/scale-deploy 2`, which assigns the `_b` ports and converts the files, health endpoints included. Record the choice so it survives this recipe's deletion: a `Rolling deploy: run /scale-deploy 2 after the first successful deploy` line in `.context/progress-tracker.md` and a note in the topology part of `.context/infra.md`.
   - **Before assigning prod ports** (either case): read the centralized port registry on the server and pick the smallest free port of each range (frontends `3xxx`, backends `8xxx`): a line with `-` or a missing number is free. **You (the agent) run this yourself via `ssh contabo`** (host alias already configured locally) - this is a read-only lookup, not a deploy action:
     ```bash
     ssh contabo "cat /home/www/app.ports.txt"
     ```
     E.g. if `8000`-`8002` are taken, `8003` is marked `-` and ports go up to `8017`, take `8003`, not `8018`. Before using a port locally, check it is free on the developer's machine too (`netstat` or `docker ps`); if it is not, take the next free one in both places.
   - **After assigning prod ports**, append them to the registry (format: `<port>  <domain>`, one per line). **You run this yourself too**:
     ```bash
     ssh contabo "echo '<port>  <domain>' >> /home/www/app.ports.txt"
     ```
     - Single instance (default): one line per service, e.g. `3005  my-app.example.com` and `8004  b.my-app.example.com`.
     - Rolling deploy (if enabled): one line per instance, with the **second** instance's domain suffixed `(2nd)` - e.g. `3010  my-app.example.com (2nd)` and `8008  b.my-app.example.com (2nd)`.
4. **Mercure** - does this project need real-time push features? (default: **yes**)
5. **Authentication mode** - choose the registration mode:
	- **With registration** (default) - public sign-in + sign-up.
	- **Without registration** - sign-in only, users created by a console command. Delete the register route (see §3.3).
6. **API Platform** - settled at `/architecture` as all or nothing: either every endpoint is an API Platform operation with no classic controllers, or API Platform is not installed. Reuse that answer; if it is missing, brainstorm it as described in `/architecture` before continuing. (default: **yes**)
   - **Use it when**: public/partner-facing REST/GraphQL API, need automatic OpenAPI docs, or external clients consume the backend.
   - **Skip it when**: the backend only serves this one frontend, you prefer full control over controllers/serialization, or the project is simple enough that the overhead isn't worth it.
7. **Internationalization (i18n)** - does this project need multi-language support? (default: **yes** - next-intl)
8. **Google Analytics** - does this project need it? (default: **no**). If yes, get the Measurement ID from analytics.google.com.
9. **Microsoft Clarity** - heatmaps + session recordings? (default: **no**). If yes, get the Project ID from clarity.microsoft.com.
10. **Mailer sender address (`MAILER_FROM`)** - address transactional emails are sent from. Use `[project_slug]@madainsight.com`. The sender NAME is always the project name (`APP_NAME`), set in code by `EmailService` (see `symfony.md` "Email sending"): never ask for it and never put a name in `MAILER_FROM`.
    > ⚠️ Before proceeding, set up the mailbox and DNS records:
    >
    > **Step 1 - cPanel (NTMada)**: log in to cPanel for `madainsight.com` → Email Accounts → create `[project_slug]@madainsight.com`.
    >
    > **Step 2 - DNS (NameSilo)** for `madainsight.com`:
    >
    > | Name | Type | Value | TTL |
    > |---|---|---|---|
    > | `mail.[project_slug]` | A | `<mail-server-ip>` (ask the user) | 3603 |
    > | `[project_slug]` | MX | `mail.[project_slug].madainsight.com` | 3603 |
    > | `[project_slug]` | TXT | `v=spf1 a mx ip4:<mail-server-ip> ~all` | 3603 |
    >
    > **Step 3 - AWS SES**: go to [SES Identities](https://us-east-2.console.aws.amazon.com/ses/home?region=us-east-2#/identities) → Create identity → Email address → `[project_slug]@madainsight.com` → confirm via the verification email.

### 3.1 Create the GitHub repository

Wire up the remote:

```bash
git remote set-url origin https://github.com/<owner>/<project-slug>.git
```

Then add secrets at **https://github.com/`<owner>`/[project-slug]/settings/secrets/actions/new**:

| Secret | Value |
|---|---|
| `CONTABO_HOST` | ask the user for their VPS IP |
| `CONTABO_USER` | ask the user for their SSH user |
| `CONTABO_SSH_PRIVATE_KEY` | see below |

**`CONTABO_SSH_PRIVATE_KEY` is a dedicated deploy key**, one per project: never the server's or a personal key, and never printed or pasted into a chat. The user runs this on their machine (it writes on the server), with `ssh contabo` logging in as the `CONTABO_USER` account:

```bash
KEY=~/.ssh/[project-slug]_deploy
ssh-keygen -t ed25519 -N "" -C "github-actions-[project-slug]" -f "$KEY"
printf 'restrict %s\n' "$(cat "$KEY.pub")" | ssh contabo "cat >> ~/.ssh/authorized_keys"
gh secret set CONTABO_SSH_PRIVATE_KEY --repo <owner>/<project-slug> < "$KEY"
rm "$KEY" "$KEY.pub"
```

`restrict` disables forwarding and terminal allocation; the key can still run any command as that user. These secrets must be in place before the first push to `main` so CI/CD can deploy immediately.

### 3.2 Scaffold the code

If `backend/` and `frontend/` don't exist yet, scaffold them:
- `backend/` - Symfony skeleton + API Platform (if enabled in §3.0.6), running on FrankenPHP (`backend/frankenphp/`), with `bin/native.sh` (`.context/coding-conventions/symfony.md` → *Run PHPUnit and PHPStan through `bin/native.sh`*), with PHPStan set up as in `.context/coding-conventions/php.md` (`composer require --dev phpstan/phpstan phpstan/phpstan-symfony phpstan/phpstan-doctrine`, `phpstan.dist.neon`, `phpstan-baseline.neon`, the `phpstan` composer script), and authentication as in Part 1 → *Auth and Access Model* (`composer require symfony/security-bundle symfony/rate-limiter lexik/jwt-authentication-bundle`, plus `nelmio/cors-bundle` if the skeleton did not bring it), and the worker's packages (`composer require symfony/messenger symfony/redis-messenger symfony/mailer symfony/amazon-mailer`). The backend `Dockerfile` installs the `redis` and `pcntl` PHP extensions (`pcntl` lets the worker finish its message when stopped).
- `frontend/` - `create-next-app` with `src/` directory (answer **Yes**), App Router, Tailwind CSS, using **pnpm** (`--use-pnpm`; commit `pnpm-lock.yaml`).

Backend authentication wiring - each point is required; check the names against the installed versions:

- **Firewalls**, all `stateless: true`, replacing the Flex recipe's in-memory provider: one for `^/api/(login|logout)$` (`json_login` with `check_path: /api/login`, `username_path: email`, `success_handler: lexik_jwt_authentication.handler.authentication_success` and `failure_handler: lexik_jwt_authentication.handler.authentication_failure`; `login_throttling`; `logout` with `path: /api/logout`); `security: false` for the exact registration and password reset paths; then `^/api` with `jwt: ~`. Keep public paths out of the `jwt` firewall: it answers `401` to a stale cookie even on a public route.
- **Default deny**: `access_control` lists each public path as `PUBLIC_ACCESS` (login, logout, registration, password reset, `/api/health`, webhooks), then ends with `{ path: ^/api, roles: IS_AUTHENTICATED_FULLY }`. A firewall alone does not require a user.
- **Routes and logout**: `/api/login` and `/api/logout` need a `POST` route even without a controller. Logout clears the cookie through `logout.delete_cookies`, with the same name, `path`, `domain`, `secure` and `samesite` as `set_cookies`, and a `LogoutEvent` listener answers `204` instead of the default redirect.
- **CSRF**: a `kernel.request` listener with a priority above the firewall's (`8`), otherwise login and logout are answered before it runs. For every method other than `GET`, `HEAD` and `OPTIONS`, and for `/api/logout` whatever its method, it rejects a missing `Origin` or one not matching `CORS_ALLOW_ORIGIN`, and a body that is not one of the API's JSON content types. It exempts only the secret or signed webhook paths.
- **File uploads**: that listener also accepts `multipart/form-data`, only on upload routes listed one by one (method and exact path pattern) and only with a custom header (`X-Upload: 1`) that an HTML form cannot send, so a cross-origin script needs a CORS preflight; the `Origin` check still applies. Add the header to nelmio's `allow_headers`, send a `FormData` without setting `Content-Type` by hand, follow the framework's file upload documentation, and validate size, extension and MIME type. Files kept on disk need a volume in `x-backend-prod`, shared by every instance and the worker.
- **Logout revocation and rate limits**: enable Lexik's `blocklist_token` with a Redis pool of its own, and move `cache.rate_limiter` (used by `login_throttling` and `framework.rate_limiter`) to Redis too. The default `cache.app` lives on the container's filesystem: not shared between instances and lost on redeploy. `REDIS_URL=redis://redis:6379` goes in `backend/.env`, `backend/.env.example` and the compose `environment:`.
  ```yaml
  # config/packages/cache.yaml
  framework:
      cache:
          pools:
              cache.jwt_blocklist:
                  adapter: cache.adapter.redis
                  provider: '%env(REDIS_URL)%'
              cache.rate_limiter:
                  adapter: cache.adapter.redis
                  provider: '%env(REDIS_URL)%'

  # config/packages/lexik_jwt_authentication.yaml
  lexik_jwt_authentication:
      blocklist_token:
          enabled: true
          cache: cache.jwt_blocklist
  ```
  Logout runs on the login firewall and tokens are checked on the `jwt` one: that works, since Lexik listens to `LogoutEvent` globally and Symfony copies the listener to every firewall. Cover it with a test: a copy of the cookie answers `401` after logout. `login_throttling` may key its counters on the container build, so a deploy can restart its short window. **Fail closed**: the cache only logs a Redis error, which would let a revoked token pass, so the `on_jwt_authenticated` listener below and the `LogoutEvent` listener `ping()` a client from `RedisAdapter::createConnection()`, which throws when Redis is unreachable. The limiters still stop counting then: watch the cache logs.
- **Password reset and change revocation**: `User` holds an integer `tokenVersion`, incremented by the entity method that changes the password. A `JWTCreatedEvent` listener copies it into the payload, and a `lexik_jwt_authentication.on_jwt_authenticated` listener throws Lexik's `InvalidTokenException` when the claim is missing or differs from the loaded user's.
- **CORS**: `allow_credentials: true` in `nelmio_cors.yaml`.
- **Trusted proxy**: in `framework.yaml`, `trusted_proxies: private_ranges` and `trusted_headers: ['x-forwarded-for', 'x-forwarded-proto']`. Without it every visitor has the Docker gateway's IP and shares one login limit. This relies on the loopback-only published ports (Part 2).
- **Registration**: accepts only the email and password (never roles or ids), enforces a minimum password length, does not sign the user in, and answers the same status and body whether or not the address is taken (no `UniqueEntity` error in the response); the owner of an existing account is told by email. An address counts as verified only once its owner followed an emailed link.
- **Password reset**: a random token, stored only as a hash, single-use, expiring within an hour; the link is built from the configured frontend URL, never from the request's `Host`; the request answers the same whether or not the account exists. The owner is emailed whenever the password changes.
- **Limits and timing**: registration and both reset endpoints use `framework.rate_limiter` (`login_throttling` covers login only). Accounts are looked up and emails sent from a Messenger handler, with a worker running (§3.2b), so response times do not reveal accounts and no raw reset token is queued.
- **Messenger**: in `messenger.yaml`, an `async` transport on `%env(MESSENGER_TRANSPORT_DSN)%` with the account messages routed to it. Remove the Flex recipe's routing of Mailer's `SendEmailMessage`: it would queue the rendered email, raw reset link included. `MAILER_DSN` is `null://null` in `backend/.env`, the real one in `backend/.env.prod.local`.

### 3.2b Compose services and the Messenger worker

The shape of the three compose files for a single instance (`/scale-deploy` converts them later if rolling deploy was chosen). Complete `postgres`, `redis` and `frontend` as Part 2 describes, around the lines below: `postgres` and `redis` each need an image, a `healthcheck` (the `service_healthy` conditions require one) and `networks: [network]`, or the backend cannot reach them.

`docker-compose.yml`:

```yaml
name: [project_slug]

x-backend: &backend
    image: [project_slug]_backend
    depends_on:
        postgres:
            condition: service_healthy
        redis:
            condition: service_healthy
    env_file:
        - ./backend/.env
    environment:
        DATABASE_URL: postgresql://${POSTGRES_USER:-app}:${POSTGRES_PASSWORD:-app}@postgres:5432/${POSTGRES_DB:-app}?serverVersion=[POSTGRES_MAJOR]&charset=utf8
        MESSENGER_TRANSPORT_DSN: redis://redis:6379/messages
        REDIS_URL: redis://redis:6379
    networks:
        - network

services:
    postgres:
        environment:
            POSTGRES_USER: ${POSTGRES_USER:-app}
            POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-app}
            POSTGRES_DB: ${POSTGRES_DB:-app}

    redis:
        volumes:
            # Holds the queue, the token blocklist and the rate limiter counters
            - redis_data:/data

    backend:
        <<: *backend
        container_name: [project_slug]_backend
        build:
            context: ./backend
            dockerfile: Dockerfile
            target: dev

    worker:
        <<: *backend
        container_name: [project_slug]_worker
        restart: unless-stopped
        # Replaces the image entrypoint: no web server and no migrations in the worker
        entrypoint: ["php", "bin/console", "messenger:consume", "async", "--time-limit=3600", "--memory-limit=128M"]
        stop_grace_period: 30s
        # The image's healthcheck targets the web server, which does not run here
        healthcheck:
            disable: true

volumes:
    postgres_data:
    redis_data:

networks:
    network:
        driver: bridge
```

`docker-compose.override.yml` (local only; CI uses it too, without any `.env.local`, hence `required: false`):

```yaml
services:
    backend:
        ports:
            - "[BACKEND_PORT]:80"
        env_file:
            # Untracked: absent in CI
            - path: ./backend/.env.local
              required: false
        volumes:
            - ./backend:/var/www/html
            - /var/www/html/vendor
            # Symfony cache off the slow Windows file share: run cache:clear in the container, never from the host
            - /var/www/html/var/cache

    worker:
        env_file:
            # Untracked: absent in CI
            - path: ./backend/.env.local
              required: false
        # Same source and same vendor volume as the backend
        volumes_from:
            - backend
```

`docker-compose.prod.yml`:

```yaml
x-backend-prod: &backend-prod
    restart: unless-stopped
    env_file:
        - ./backend/.env.prod.local
    environment:
        # Every other backend variable goes here too
        MERCURE_URL: http://mercure-mercure-1/.well-known/mercure
    volumes:
        - jwt_keys:/var/www/html/config/jwt
    networks:
        - default
        - mercure_default

services:
    postgres:
        environment:
            POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?Set POSTGRES_PASSWORD in backend/.env.prod.local}

    backend:
        <<: *backend-prod
        build:
            target: prod
        ports:
            - "127.0.0.1:[BACKEND_PORT]:80"

    worker:
        <<: *backend-prod
        # The deploy scripts start the worker after the migrations
        depends_on:
            backend:
                condition: service_healthy

volumes:
    jwt_keys:

networks:
    mercure_default:
        external: true
```

> Drop `MERCURE_URL` and `mercure_default` if Mercure was declined.

The worker consumes only `async`. A job that can wait long on an outside service gets its own transport and a second worker service (`performance/symfony.md`); add none before such a job exists. Run one container per worker service: concurrent consumers of a Redis transport need distinct consumer names.

### 3.2c One local stack per worktree, and local secrets

How this stack meets the worktree runtime of `/dev` (Step 6, item 3), so several specs, of this project or others, run their stacks at once. The main checkout and production are untouched: the overlay is loaded only by a worktree's `.env`.

`docker-compose.worktree.yml` (committed). It lists every service of the local stack, so add each new service here too:

```yaml
# Loaded only in a git worktree, whose .env (written by .context/scripts/worktree-stack.sh) lists this file: it
# gives the worktree's stack its own container names, host ports and matching local URLs, so it runs beside the
# main checkout's stack and other worktrees'. The defaults are the main checkout's values.
services:
    postgres:
        container_name: ${COMPOSE_PROJECT_NAME}_postgres

    redis:
        container_name: ${COMPOSE_PROJECT_NAME}_redis

    backend:
        container_name: ${COMPOSE_PROJECT_NAME}_backend
        ports: !override
            - "${BACKEND_PORT:-[BACKEND_PORT]}:80"
        environment: &backend-urls
            # Every backend variable whose local value holds a port, for example the frontend URL of emailed links
            FRONTEND_URL: http://localhost:${FRONTEND_PORT:-[FRONTEND_PORT]}
        volumes:
            # Composer's cache directory in the image (`composer config --global cache-dir`), shared by every
            # worktree stack of the project: a fresh worktree installs vendor/ in seconds
            - composer_cache:/root/.cache/composer

    worker:
        container_name: ${COMPOSE_PROJECT_NAME}_worker
        environment: *backend-urls

    frontend:
        container_name: ${COMPOSE_PROJECT_NAME}_frontend
        ports: !override
            - "${FRONTEND_PORT:-[FRONTEND_PORT]}:3000"
        environment:
            # Every frontend variable whose local value holds a port, for example the API URL and the site URL
            NEXT_PUBLIC_API_URL: http://localhost:${BACKEND_PORT:-[BACKEND_PORT]}
            NEXT_PUBLIC_SITE_URL: http://localhost:${FRONTEND_PORT:-[FRONTEND_PORT]}

volumes:
    # External, so `docker compose down -v` at the end of a worktree keeps it; worktree-stack.sh creates it
    composer_cache:
        name: ${COMPOSER_CACHE_VOLUME}
        external: true
```

- **Every port-dependent local URL** goes in the overlay, on both sides: the site, API, auth issuer, audience and callback URLs. One left at the main checkout's port sends the worktree's sign-in or API calls to the main stack, where the token is rejected. `CORS_ALLOW_ORIGIN` already allows any local port (§3.3).
- `!override` replaces the published ports instead of adding to them; it needs Docker Compose 2.24.4 or later.
- **Each worktree stack starts from empty volumes**, so its own database: the backend entrypoint applies the migrations and creates the test database, and generates the local JWT key pair when missing (`lexik:jwt:generate-keypair --skip-if-exists`), since a worktree has no untracked `config/jwt/`.
- **Healthchecks**: `/dev` starts a worktree stack with `docker compose up -d --wait`, which waits only for services that have a healthcheck. `postgres`, `redis` and `backend` have one; give `frontend` one too (a request to its own port), so no e2e or browser check runs against a stack still starting.
- `.context/scripts/worktree-stack.sh` (from the starter) writes the worktree's `.env` (its Compose project, overlay, ports, and the `COMPOSER_CACHE_VOLUME` name) and creates the shared Composer cache volume. The root `.gitignore` ignores that `/.env`.

`infra/local-env.sh` (committed, no secret inside) prepares the gitignored `backend/.env.local` and `frontend/.env.local` of the main checkout (§3.4) and of every worktree (`worktree-stack.sh` runs it), so a stack never starts with empty local secrets. List the recipe's local secrets in its last lines, and every secret the project adds later:

```sh
#!/bin/sh
# Prepares the gitignored backend/.env.local and frontend/.env.local of a checkout or worktree, so its local stack can
# sign in. Each file is created from its .env.local.example when missing and gets every key of the example it lacks;
# every local secret still empty or a `change-me` placeholder gets a random value, and the secrets both apps share get
# the same value in both files. Values already set are kept, so running it again changes nothing. Never prints a value.
#
# Usage: sh infra/local-env.sh [checkout-dir]   (default: the checkout holding this script)
set -eu

root=$(cd "${1:-$(dirname "$0")/..}" && pwd)
backend="$root/backend/.env.local"
frontend="$root/frontend/.env.local"

# Appends to $1 every KEY=value line of its .env.local.example whose key it does not hold yet.
add_missing_keys() {
	touch "$1"
	[ -z "$(tail -c 1 "$1")" ] || echo >> "$1"
	grep -E '^[A-Z0-9_]+=' "$1.example" | while IFS= read -r line; do
		grep -q "^${line%%=*}=" "$1" || echo "$line" >> "$1"
	done
}

# Prints the value of key $1 in file $2, or nothing when it is absent, empty or a placeholder.
current_value() {
	sed -n "s/^$1=//p" "$2" | tail -n 1 | grep -v '^change-me' || true
}

# Gives key $1 the same secret in every file after the 2nd argument: the first real value found, else a new
# `openssl rand -<$2> 32`.
fill_secret() {
	key=$1 encoding=$2
	shift 2
	value=
	for file; do
		[ -n "$value" ] || value=$(current_value "$key" "$file")
	done
	[ -n "$value" ] || value=$(openssl rand "-$encoding" 32)
	for file; do
		# `|` never appears in hex or base64. The temp file matches the `.env.*.local` pattern of the .gitignore and
		# .dockerignore, so an interrupted run never leaves secrets where Git or an image build would pick them up.
		tmp="${file%.local}.tmp.local"
		sed "s|^$key=.*|$key=$value|" "$file" > "$tmp" && mv "$tmp" "$file"
	done
}

add_missing_keys "$backend"
add_missing_keys "$frontend"

# One line per local secret; a secret both apps read lists both files, for example:
# fill_secret SHARED_SECRET hex "$backend" "$frontend"
fill_secret APP_SECRET hex "$backend"
fill_secret JWT_PASSPHRASE hex "$backend"

echo "Local secrets ready in $backend and $frontend"
```

- The `.gitignore` and `.dockerignore` of `backend/` and `frontend/` must ignore `.env.*.local`, which covers the script's temporary files.
- The header of each `.env.local.example` says the file is prepared by `sh infra/local-env.sh`, and `.context/infra.md` documents the script (Part 2 → *Env Variables*).

### 3.3 Replace all placeholders

Use the shared project identity and preferences from init-project plus the stack-specific answers collected in §3.0 to replace applicable placeholders across the repo.

| Placeholder | Replace with |
|---|---|
| `[Project Name]` | Display name - in `.context/project-overview.md` (title + `App Name`), `frontend/src/app/layout.tsx`, `frontend/src/app/page.tsx`, `frontend/src/app/(dashboard)/layout.tsx` |
| `[project-name]` | Slug - in `.context/infra.md` (deploy path), `.github/workflows/deploy.yml`, `infra/deploy.sh`, `infra/first-deploy.sh`, `infra/nginx/setup.sh` |
| `[project_slug]` | Slug - in `.context/infra.md`, `docker-compose.yml`, `docker-compose.override.yml` and `docker-compose.prod.yml` (`name:` and container names) |

> **Docker network naming**: the internal network is always called `network` in compose files. Docker Compose automatically prefixes it with the project name (`name:` field), producing `[project_slug]_network`. Never name the network `[project_slug]_network` directly.

| `[project].domain.com` | Frontend domain - in `.context/infra.md`, `backend/.env`, `backend/.env.example`, `infra/nginx/setup.sh` |
| `b.[project].domain.com` | Backend domain - same files as above, and the `Content-Security-Policy` of the frontend nginx config |
| `[FRONTEND_PORT]` | Frontend port, the same in prod and locally - in `.context/infra.md`, `docker-compose.prod.yml`, `docker-compose.override.yml`, `docker-compose.worktree.yml`, the local env examples, `infra/nginx/setup.sh` |
| `[BACKEND_PORT]` | Backend port, the same in prod and locally - in `.context/infra.md`, `docker-compose.prod.yml`, `docker-compose.override.yml`, `docker-compose.worktree.yml`, the local env examples, `infra/nginx/setup.sh`, AND in `infra/nginx/b.<domain>` (`proxy_pass http://127.0.0.1:<port>;`) |
| `[owner]/[repo]` | GitHub repo - in `infra/first-deploy.sh` |
| `[LETSENCRYPT_EMAIL]` | Let's Encrypt notification email (ask the user) - in `infra/nginx/setup.sh` |

**Let's Encrypt email**: used for SSL renewal notifications, set as `LE_EMAIL` in `infra/nginx/setup.sh`. Each domain gets its own certificate - `setup.sh` makes two separate `certbot --nginx` calls. Do NOT combine into a single SAN cert.

Use init-project for shared identity and known visual preferences. Populate implementation-derived tokens only after the approved UI stack is set up; then run design-system to record and audit the actual tokens.

**Set `APP_NAME` / `NEXT_PUBLIC_APP_NAME`:**
- `frontend/.env` + `frontend/.env.example` → `NEXT_PUBLIC_APP_NAME=<Project Name>`
- `backend/.env` + `backend/.env.example` → `APP_NAME=<Project Name>`

**Rename nginx config files:**
- `infra/nginx/[project].domain.com` → `infra/nginx/<frontend-domain>`
- `infra/nginx/b.[project].domain.com` → `infra/nginx/<backend-domain>`

Update their contents with the real domains and prod ports. Update `.context/infra.md` with the real domains, ports, and deploy path.

**Check `README.md`**: `/init-project` already rewrote it with the project name and objective; if it still describes the starter, replace its title and description with the project name, slug, and objective.

**Set `CORS_ALLOW_ORIGIN`** - in `backend/.env` and `backend/.env.example`, the frontend domain only (dots escaped as `\.`):
```
^https://<frontend-domain>$
```
In `backend/.env.local` and `backend/.env.local.example`, the local origins only (production never allows them):
```
^https?://(localhost|127\.0\.0\.1)(:[0-9]+)?$
```

**Authentication mode**:
- **With registration** → leave as-is.
- **Without registration** → delete `frontend/src/app/[locale]/(auth)/register/` and any link to it, drop `POST /api/register`, and add a console command that creates a user (it asks for the password with a hidden prompt, never as an argument).

**API Platform**:
- **No** → `backend/composer.json` remove `api-platform/core` + `composer update`; delete `backend/config/packages/api_platform.yaml` and `backend/config/routes/api_platform.yaml` if present; remove `#[ApiResource]` + its `use` from all entities.

**i18n / next-intl**:
- **No** → remove `next-intl` from `frontend/package.json` + `pnpm install`; remove the `withNextIntl` wrapper from `next.config.ts`; remove i18n routing from `frontend/src/proxy.ts` (keep its auth guard, update the guarded paths to the unprefixed routes, and check that both of its redirects still work); delete `frontend/src/i18n/`, `frontend/messages/`, `frontend/src/app/[locale]/(dashboard)/settings/`; remove the Settings nav entry from `DashboardLayoutClient.tsx`; remove `locale` params/`useTranslations`/`getTranslations`/`[locale]/` segments everywhere under `frontend/src/app/`.

**Google Analytics**:
- **No** → delete `frontend/src/components/tracking/GoogleAnalytics.tsx`, its import/usage in `layout.tsx`, `GA_MEASUREMENT_ID` from `lib/shared/constants.ts`, and `NEXT_PUBLIC_GA_MEASUREMENT_ID` from env files.
- **Yes** → fill `NEXT_PUBLIC_GA_MEASUREMENT_ID` in `frontend/.env`.

**Microsoft Clarity**: same pattern as GA, with `MicrosoftClarity.tsx` / `CLARITY_PROJECT_ID` / `NEXT_PUBLIC_CLARITY_PROJECT_ID`.

**SEO indexing**: `frontend/src/app/layout.tsx` → `robots` metadata; `frontend/public/robots.txt` → `Allow: /` or `Disallow: /`.

**App icon and PWA manifest**: generate `frontend/src/app/icon.svg` (512×512, accent color background) and fill `frontend/public/manifest.webmanifest`, `layout.tsx` metadata (`manifest`, `themeColor`), and the homepage nav icon - see older starter history for the exact snippets if needed, or derive them fresh from the accent color and project name.

### 3.4 Generate secrets and authentication keys

Create the `.env.local` files and their local secrets (`APP_SECRET`, `JWT_PASSPHRASE`) with `infra/local-env.sh` (§3.2c), from the project root:

```bash
sh infra/local-env.sh
```

Then generate the production secrets (the committed `backend/.env` keeps `APP_SECRET=change-me-in-production`; the key pair itself is generated in §3.5 locally, §3.7 in production):

```bash
openssl rand -hex 32      # → APP_SECRET for the server's backend/.env.prod.local (§3.7)
openssl rand -hex 32      # → POSTGRES_PASSWORD, in the server's backend/.env.prod.local only (new database)
openssl rand -hex 32      # → JWT_PASSPHRASE for the server's backend/.env.prod.local (§3.7)
```

- The key pair (`backend/config/jwt/`) is **never committed nor baked into an image**: list `/config/jwt/` in `backend/.gitignore` and `config/jwt/` in `backend/.dockerignore`. Production generates its own, kept in a `jwt_keys` volume so a redeploy does not sign everyone out.
- `backend/.env` and `backend/.env.example` hold the key paths and `JWT_PASSPHRASE=change-me-in-production` (replace any value the Flex recipe generated).
- `AUTH_COOKIE_DOMAIN` is the shared domain (Part 1 → *Auth and Access Model*) in `backend/.env` and empty in `backend/.env.local` and `backend/.env.local.example`. Declare it and the key paths in `docker-compose.prod.yml` too (`JWT_PASSPHRASE` excepted, see Part 2 → *Env Variables*).
- In `docker-compose.prod.yml`, give every backend instance and the worker the `env_file` entry `./backend/.env.prod.local` (required, so a missing file stops the deploy instead of falling back to the committed placeholders) and the volume `jwt_keys:/var/www/html/config/jwt` (one volume shared by all instances, declared under the top-level `volumes:`).

### 3.5 Install dependencies

```bash
# Backend + frontend (from the project root)
docker compose up -d
docker compose exec backend composer install
docker compose exec backend php bin/console lexik:jwt:generate-keypair --skip-if-exists
docker compose exec backend php bin/console doctrine:migrations:migrate --no-interaction
docker compose exec -T backend sh bin/native.sh sh -c "APP_ENV=dev php bin/console cache:warmup -q && composer phpstan"
docker compose restart worker
docker compose ps worker    # must be running, not restarting

# Frontend - local node_modules for editor tooling (lint, type-check, IDE autocomplete)
cd frontend
pnpm install
```

### 3.5b Real checks before calling the setup done

How to run the *Behaviour checks* of `/setup-stack` on this stack; its rules on reporting and recording them apply.

**Automated tests**, kept in `backend/tests/`, in the mirror of the class each one exercises, so a later change cannot break them silently (clear the `cache.rate_limiter` pool between tests; send requests over HTTPS, or the test client drops the `Secure` cookie, and check that a cookie answers `200` before expecting `401`, and that a login or request is accepted before expecting it to be refused):

| Test | Expected |
|---|---|
| Anonymous `GET /api/me` | `401` |
| Successful login | cookie is `HttpOnly`, `Secure`, `SameSite=Lax`; no token in the body |
| Replay a copy of the cookie after logout | `401` |
| Replay the old cookie after a password change, then after a reset | `401` |
| Correct password after too many failed logins | refused |
| Login, logout and an authenticated write with a missing or foreign `Origin` | rejected; accepted with the frontend origin |

**By hand, locally**:

- **Worker**: run `docker compose stop worker`, request a password reset for an existing account and see that no new reset token hash appears in the database; then `docker compose start worker` and see it appear. If it appears while the worker is stopped, the message is not routed to `async`. If it never appears, stop the worker, run `docker compose exec backend php bin/console messenger:consume async --limit=1 -vv` to read the error, and start it again after the fix. Locally this does not prove delivery (§3.7 does).
- **Migrations**: on a new scratch database (point `DATABASE_URL` at it for these commands and create it with `doctrine:database:create`; never drop or empty an existing one), `doctrine:migrations:migrate` runs, then `doctrine:schema:validate` passes.

### 3.6 Fill in remaining environment values

Real secret values below go in `backend/.env.local` locally and `backend/.env.prod.local` on the server; the committed `.env` keeps placeholders.

**AWS - IAM users (S3 + SES)** at **https://us-east-1.console.aws.amazon.com/iam/home?region=us-east-2#/users/create**:

1. **S3 backup user** (`s3__[project_slug]`) → add to group **s3_group** → create access key → fill `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` (untracked env files) and `AWS_S3_BACKUP_BUCKET` in `backend/.env` (ask for the full S3 URI, don't guess).
2. **SES mailer user** (`ses__[project_slug]`) → add to group **ses_group** → create access key → fill `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` for SES and the SES `MAILER_DSN` (untracked env files), and `MAILER_FROM` in `backend/.env`.

**Mercure**: shared hub at `mercure.madainsight.com` (port 4000). JWT secret never hardcoded/committed - ask the user for `MERCURE_JWT_SECRET` and fill the untracked env files (the backend's; for server-side frontend code only, a `frontend/.env.prod.local` listed in the frontend's `env_file` and excluded in `frontend/.dockerignore`; never a `NEXT_PUBLIC_` variable), or remove all `MERCURE_*` vars if declined.

### 3.7 First server deploy

Stop before the Git commands below. The agent may commit and push only after the user directly invokes `/commit-and-push`. Initialization must never run these commands automatically.

```bash
git add -A
git commit -m "chore: initialize project"
git push origin main
```

> The deploy workflow will fail on this first push - the server isn't set up yet. Expected. Make sure the app works locally first.

```bash
ssh contabo
git clone https://github.com/<owner>/<project-slug>.git /home/www/<project-slug>
cd /home/www/<project-slug>
# First create backend/.env.prod.local (chmod 600) with APP_SECRET, JWT_PASSPHRASE, POSTGRES_PASSWORD and MAILER_DSN (§3.4, §3.6)
bash infra/first-deploy.sh
# Once per server: the production key pair
docker compose --env-file ./backend/.env --env-file ./backend/.env.prod.local -f docker-compose.yml -f docker-compose.prod.yml exec -T backend php bin/console lexik:jwt:generate-keypair --skip-if-exists
bash infra/nginx/setup.sh
```

Verify the deployment (the *deploy* checks of `/setup-stack`, and a few repeated on the server), with a throwaway account only, never a real one (its address is a mailbox the user reads; the user types a password used nowhere else; never write that password or a session cookie into the repository or the chat; remove the account afterwards, with the user's agreement):

- The frontend loads at its domain, and an anonymous `GET https://<backend-domain>/api/me` answers `401`.
- **Ports**: the check of Part 2 → *Published ports* lists nothing, and a request from outside the server to `http://<server-ip>:<port>` fails for every app port, while port `80` on the same IP answers.
- **Revocation**: a copy of the session cookie answers `200` on `GET /api/me` before logout and `401` after it.
- **`Origin`, then login limit**: a correct login is accepted with the frontend `Origin` and rejected with a foreign one; only then, repeated wrong passwords end up refusing the correct one.
- **Worker and email**: a password reset email actually arrives in the mailbox.
- **Migrations**: `doctrine:migrations:up-to-date` passes after this first deploy, and again after the next push to `main` that carries a migration, once the server runs that commit and `doctrine:migrations:list` shows the new migration as migrated.

From here, every push to `main` auto-deploys. If rolling deploy was chosen in §3.0.3, run `/scale-deploy 2` now.

### 3.8 Configure automated backup

Run `/setup-backup`. It adds the webhook (API Platform operation or controller, depending on the architecture), the dump and S3 services, the env keys and the test, then lists the n8n workflow to duplicate. The webhook secret goes in the untracked production env file on the server, never in a committed file.

### 3.9 Cleanup

Once the setup is complete and verified, ask: **Delete `.context/stacks/`? (yes / no)**. On yes, remove the whole folder (this recipe and the others): the project no longer needs them, and everything stays recoverable from Git. Do not stage anything.

---

## Part 4 - Existing project (bringing a Symfony+Next.js+Contabo project into this structure)

### 4.1 Explore the existing codebase (silent)

Read `backend/`, `frontend/`, `infra/`, `backend/.env`/`frontend/.env`, `CLAUDE.md`/`AGENTS.md`.

### 4.2 Collect missing info

Same list as Part 3 §3.0, but only ask for what the codebase doesn't already reveal (check env vars, `docker-compose.yml`, nginx configs, `composer.json`, `package.json`, presence of `frontend/messages/`, `GoogleAnalytics.tsx`, `MicrosoftClarity.tsx`, `register/` route, etc.).

### 4.3 Wire up `.context/` files

For each of `project-overview.md`, `architecture.md` (Part 1 above), `infra.md` (Part 2 above), `ui-context.md`, `coding-conventions/tailwind.md`, `progress-tracker.md`: if missing or still placeholder, fill it in from the codebase + answers. If it already has real content, leave it. An existing project keeps its current authentication: document that one, not Part 1's, and skip the JWT steps unless the user asks to migrate.

Ensure `CLAUDE.md`/`AGENTS.md` point at `.context/ai-workflow-entrypoint.md`.

### 4.4 Audit and complete infrastructure

- `git remote -v` → fix if wrong.
- GitHub Actions secrets (`CONTABO_HOST`, `CONTABO_USER`, `CONTABO_SSH_PRIVATE_KEY`) - verify present.
- Secrets - generate any missing into the untracked env files (`openssl rand -hex 32` for `APP_SECRET`), never into a committed `.env`.
- **Database password in a committed file** - an existing database keeps its password (changing the variable does not change it). **Before** pushing the compose change, copy the current value into the server's `backend/.env.prod.local` (`POSTGRES_PASSWORD=app` if none was ever set: the default the database was created with). Then empty it in the committed files, add the prod `postgres` override (§3.2b) and the second `--env-file` to every script and compose command. The old value stays in Git history: advise changing a real or default one (`ALTER USER` in the database, then the env file, then recreate the containers).
- **Deploy key** - if `CONTABO_SSH_PRIVATE_KEY` holds a server or personal key, replace it with a dedicated one (§3.1) and advise rotating the exposed key once nothing else uses it.
- **Published ports** - bind every instance to `127.0.0.1` and point nginx there (Part 2 → *Published ports*).
- **Local tooling** - add what is missing: `backend/bin/native.sh` and the commands that use it (Part 1 → *Testing*), the `var/cache` volume of the local override (§3.2b), `docker-compose.worktree.yml` and `infra/local-env.sh` (§3.2c). Every `container_name:` of the compose files gets a `${COMPOSE_PROJECT_NAME}_<service>` value in the overlay.
- **Worker** - if the project sends messages through Messenger and no service consumes them, add it (§3.2b, plus its line in a rolling `deploy.sh`, or the start-after-migrations steps of `infra/deploy.sh`). Check the queue first: old messages are processed as soon as it starts.
- **Revocation, uploads, CSP** - check the guarantees of `security.md` (logout and password change revoke tokens, rate limit counters live in a shared store, §3.2), keep the project's own mechanism when it differs, and add the report-only CSP (Part 2).
- Ask for any blank remaining values: AWS S3/SES credentials, `MAILER_FROM`, `CORS_ALLOW_ORIGIN`.
- Verify `.env.example` matches `.env` (values redacted).

### 4.5 Deploy (if not already live)

Same flow as §3.7.

### 4.6 Configure automated backup

Same flow as §3.8.

### 4.7 Cleanup

Same as Part 3 cleanup: delete `.context/stacks/` after confirmation.
