# Stack recipe: Symfony + Twig + Stimulus (server-rendered monolith)

> **Last validated: 2026-09-20.** This recipe pins no version: install the latest stable releases (for Symfony, the latest LTS), then fix them in the project (committed lockfiles, explicit image tags). Snippets are examples as of that date - check them against the official documentation of the installed versions. See "Freshness check" below.
>
> Pairs with these coding-conventions files: `php.md`, `symfony.md`, `twig.md`, `stimulus.md`, `javascript.md`, `tailwind.md`.
> Reference recipe for a stack decision approved through /architecture. Part 3 collects the additional inputs required for this stack-specific setup.

One paragraph description (for architecture selection): **Server-rendered Symfony monolith - Twig templates, Stimulus/Turbo for JS interactivity (no Node.js, AssetMapper-managed), Tailwind CSS compiled via a Symfony bundle, EasyAdminBundle back-office, Doctrine/MySQL persistence.** No separate frontend app or build step - contrast with the decoupled `symfony-nextjs-contabo` recipe.

## Freshness check (do this before following Part 3 or Part 4)

Tools move faster than this file. Before scaffolding or auditing anything:

1. Look up the current stable releases of the tools (Symfony LTS, EasyAdminBundle, `symfonycasts/tailwind-bundle`, VichUploaderBundle, Stimulus/Turbo, AssetMapper) - a quick web check is enough, no need for exhaustive research.
2. If a snippet or pattern here is stale (a new major version, a deprecated API, a changed recommended pattern), don't silently follow the old instructions and don't silently switch to the new one either:
   - Tell the user what changed and what you're switching to.
   - **Update this file in place** (snippets and gotchas, without adding version numbers; name a version only for a gotcha that exists in it alone) so the next project init starts from the corrected version instead of drifting back into the same staleness.
   - Bump the "Last validated" date above.
3. If everything checks out, bump the date anyway - it tells the next run this was actually re-verified, not just copy-pasted forward.

This makes the recipe a living document, the same way `.context/coding-conventions/*.md` already are - it should improve every time it's used, not just the first time it was written.

---

## Part 1 - Reference architecture

Reference architecture for /architecture. Use it to inform the project-specific decision; do not copy it over the approved architecture without adapting it to the product constraints.

### Stack

| Layer | Technology | Role |
| --- | --- | --- |
| Framework | Symfony (latest LTS) | HTTP kernel, DI, routing, Twig |
| PHP runtime | FrankenPHP (Caddy) | Serves Symfony - no PHP-FPM, no Apache |
| Static analysis | PHPStan level 8 + Symfony/Doctrine extensions | Local (`composer phpstan`) and in the GitHub workflow |
| Database | MySQL + Doctrine ORM | Persistence |
| Admin UI | EasyAdminBundle | CRUD back-office |
| Public UI | Twig + Tailwind CSS + Stimulus | Server-rendered public portal |
| JS interactivity | Stimulus + Turbo (AssetMapper) | SPA-like navigation, controllers |
| CSS | Tailwind CSS via `symfonycasts/tailwind-bundle` | Compiled to `public/styles/app.css` (not committed) |
| File uploads | VichUploaderBundle | Files in `public/uploads/` |
| Rich text | EditorJS (custom form type) | Editorial content fields, only if the project needs one |
| Email | SendGrid (or the project's mailer of choice) | Transactional emails |

### Repo Structure

```
/
├── assets/
│   ├── controllers/          # Stimulus controllers, grouped by concern into subfolders (subfolder = `--` namespace)
│   ├── utils/                 # Non-controller helper modules extracted from controllers, mirroring controllers/ subfolders
│   ├── early/                 # Classic (non-module) *.js, loaded via a plain <script src>, never through importmap.php
│   ├── styles/
│   │   ├── app.css           # Main Tailwind entry (public site)
│   │   └── admin.css         # Admin-specific styles
│   ├── app.js                # Public JS entry
│   └── admin.js              # Admin JS entry
├── config/                   # Symfony config (packages, routes, services)
├── migrations/               # Doctrine migrations
├── src/                      # Folder rules: .context/coding-conventions/symfony.md (`src/` layout table); tests mirror it
│   ├── Command/              # Thin console commands
│   ├── Component/            # Custom HTTP components (optional)
│   ├── Contract/             # Shared interfaces (optional)
│   ├── Controller/
│   │   ├── Admin/            # EasyAdmin CRUD controllers + custom fields
│   │   ├── Api/              # JSON endpoints, when any
│   │   └── MainController.php
│   ├── Dto/                  # Shared value types
│   ├── Entity/               # Doctrine entities
│   │   └── Trait/            # Shared entity traits (TimestampableTrait)
│   ├── Enum/                 # Backed enums
│   ├── EventListener/        # Kernel and security event listeners
│   ├── Exception/            # Domain and integration exceptions
│   ├── Exporter/             # File exports (optional)
│   ├── Form/Type/            # Custom form types
│   ├── Repository/           # All Doctrine queries
│   ├── Security/             # AppAuthenticator
│   ├── Serializer/           # Normalizers (optional)
│   ├── Service/              # Use-case orchestration and cross-object domain services (*Service only), in Service/<Domain>/ subfolders once there is volume
│   ├── Twig/                 # Twig extensions
│   └── Validator/Constraints/ # Custom validation constraints
├── templates/
│   ├── admin/                # EasyAdmin custom templates
│   ├── common/                # Header + footer partials
│   ├── main/                  # Public page templates
│   ├── partials/              # Shared UI partials, grouped by component type (buttons/, badges/, cards/, ...)
│   └── base.html.twig         # Base layout
└── importmap.php              # JS/CSS dependency map (AssetMapper - no Node.js)
```

### JS / CSS - No Node.js

- **No npm/pnpm/Node.js for the app** - JS dependencies managed via Symfony AssetMapper (`importmap.php`). Tooling that does need Node (Playwright, Vitest) uses **pnpm**, never npm or yarn.
- Stimulus controllers in `assets/controllers/`, grouped into subfolders by concern; the subfolder path becomes a `--` namespace prefix on the identifier (e.g. `media/lightbox_controller.js` → `media--lightbox`). Custom event names stay stable strings, decoupled from identifiers.
- Turbo for SPA-like navigation.
- Tailwind CSS compiled to `public/styles/app.css` - **not committed**. Run `php bin/console tailwind:build --watch` during development.
- `assets/early/` - for the rare script that must run before first paint (e.g. scroll-to-anchor on a direct link, a dark-mode class on `<html>` to avoid a flash of the wrong theme). Controllers registered via `importmap.php` load as deferred ES modules, so they always run after the page has already rendered - too late for this. Reference the file with a classic `<script src="{{ asset('early/<file>.js') }}"></script>` in the template that needs it instead, which blocks and executes in place during HTML parsing. Everything else stays a Stimulus controller in `assets/controllers/`.
  **Placement matters as much as the script being blocking** - browsers paint progressively, so a blocking `<script>` still lets everything above it render first. Put the tag immediately after the element(s) it depends on, never at the bottom of the page; a script with no DOM dependency (e.g. the dark-mode one, which only touches `<html>`/`localStorage`) belongs as early as possible in `<head>`.

### File Uploads

- VichUploaderBundle - config: `config/packages/vich_uploader.yaml`.
- Files stored in `public/uploads/`.
- Upload paths defined as Symfony parameters in `config/services.yaml`.

### Published Status & 404 Enforcement

Any entity with a published/`actif` boolean field must return HTTP 404 for unpublished records on public-facing routes. Two valid patterns:

- **Repository-level filter** (preferred): add `andWhere('e.actif = true')` in a named repository method (e.g. `findOneActiveByAlias`), then do a simple null check in the controller. Fail-safe and reusable.
- **Controller check** (fallback when using a param converter): explicitly check `if (!$entity->isActif()) throw $this->createNotFoundException()`.

Never return a 200 for an unpublished record on a public route.

### Key Invariants

- All Doctrine queries in repositories - never in services.
- Entity methods own invariants and state transitions over their own data; callers do not duplicate them with getter/check/setter sequences.
- Services coordinate use cases, multiple objects, external systems, and transaction boundaries; they are not a catch-all for rules owned by one entity.
- `persist()` and `flush()` stay in application services (transaction orchestration).
- All classes in `src/Service/` are named `*Service`, and grouped in `Service/<Domain>/` subfolders by business domain once there is volume (about 15 services, or 3 sharing a domain; see `symfony.md`, "Services - group them by domain").
- Inject repositories via constructor - never `$em->getRepository(Foo::class)`.
- Never use FQN inline - always `use` statements at the top of the file.
- The `--color-theme` CSS variable drives the theme system - never use `--theme-color` (or whichever token name the project actually settles on - keep this row's spirit, not necessarily the literal name).

### System Boundaries

- `src/` - all data, business rules, HTTP responses.
- `templates/` - all HTML output.
- `assets/` - CSS and client-side JS behavior.
- `public/uploads/` - managed by VichUploaderBundle (not committed).
- `public/styles/app.css` - compiled Tailwind output (not committed).

### Testing

Default for the `## Testing` section of `.context/architecture.md` (TDD loop: `.context/coding-conventions/tdd.md`):

| Level | Tool | Location | Command |
| ----- | ---- | -------- | ------- |
| Backend unit | PHPUnit | `tests/` (mirrors `src/`) | `php bin/phpunit --no-coverage`, one file: `php bin/phpunit tests/<path>/<Name>Test.php` |
| Backend integration / pages | PHPUnit `WebTestCase` (renders Twig, asserts HTML and redirects) | `tests/` (mirrors `src/`) | Same as above |
| Frontend logic (Stimulus controllers) | `None` by default; Vitest when a controller holds non-trivial logic (requires explicit validation) | `tests/assets/` (mirrors `assets/`), `*.test.js` | `pnpm exec vitest run` |
| Frontend components | `None` (server-rendered templates are covered by `WebTestCase`) | - | - |
| End-to-end | Playwright (`testDir: "./tests/e2e"` and `outputDir: "./tests/test-results"` in `playwright.config.ts`, the second gitignored) | `tests/e2e/` | `pnpm exec playwright test` |

> When the app runs in a container with the code bind-mounted (the local dev pattern of Part 2), run PHPUnit and PHPStan through `bin/native.sh` inside it, for example `docker compose exec -T -e APP_ENV=test php sh bin/native.sh php bin/phpunit --no-coverage` (`.context/coding-conventions/symfony.md` → *Run PHPUnit and PHPStan through `bin/native.sh`*), and use that form in the `Command` column and in `Test command:` / `Typecheck command:`. To run several worktrees at once, give the stack a `docker-compose.worktree.yml` as `symfony-nextjs-contabo.md` §3.2c shows, adapted to this stack's services and ports.

### Auth and Access Model

- Form login at `/login`.
- The controllers of the entry pages (`.context/coding-conventions/ui.md` → *Account navigation*) start with `if ($this->getUser()) { return $this->redirectToRoute(...); }`, to `/admin`.
- Roles: `ROLE_ADMIN`, `ROLE_SUPERADMIN` (adjust per project).
- All `/admin` routes require at least `ROLE_ADMIN`.

---

## Part 2 - Infra reference

Unlike `symfony-nextjs-contabo`, this recipe has **no single validated hosting topology** across projects built from it - client projects on this stack have shipped with different hosts and even different local dev setups. Paste into `.context/infra.md` and fill in the specifics for *this* project rather than assuming the below is universal:

### Local dev (typical pattern seen across projects - verify per project)

A single FrankenPHP container plus a database container is the common shape. The `Dockerfile` is multi-stage on `dunglas/frankenphp` (see `.context/coding-conventions/symfony.md`, Runtime - FrankenPHP):

```yaml
services:
    php:
        build:
            context: .
            dockerfile: Dockerfile
            target: frankenphp_dev
        volumes:
            - .:/app
        environment:
            SERVER_NAME: ":80"
        ports:
            - "8080:80"
        depends_on:
            mysql:
                condition: service_healthy

    mysql:
        image: mysql:[MYSQL_VERSION]
        environment:
            MYSQL_ROOT_PASSWORD: root
            MYSQL_DATABASE: symfony_db
            MYSQL_USER: symfony_user
            MYSQL_PASSWORD: symfony_pass
        ports:
            - "3306:3306"
        volumes:
            - mysql_data:/var/lib/mysql
        healthcheck:
            test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
            interval: 10s
            timeout: 5s
            retries: 5

volumes:
    mysql_data:
```

`[MYSQL_VERSION]` is the current LTS series when the project is created, written as an explicit number, never `lts` or `latest`: a floating tag would upgrade the data volume on a later pull, with no way back. An existing database keeps its own version until it is backed up and deliberately migrated.

Add other services (e.g. Elasticsearch, Redis) only if the specific project actually needs them - don't carry them over by default.

### Production hosting

Not standardized - ask the user what's available (shared hosting/cPanel, a VPS, a PaaS) and fill in `.context/infra.md` accordingly. If it's a Contabo VPS with Docker + nginx like `symfony-nextjs-contabo`, that recipe's Part 2 (Docker/nginx/deploy-script shape) is a reasonable template to adapt - just remember there's no separate frontend service here, only `php` on FrankenPHP (+ MySQL, + whatever else the project needs). Whatever the host, add a PHPStan job to the GitHub workflow that runs `composer phpstan` inside the dev container before any deploy job, as in `symfony-nextjs-contabo`'s GitHub Actions section.

### AssetMapper build step

No `npm run build` / `pnpm build` equivalent - `php bin/console tailwind:build` (prod: without `--watch`, and typically with `--minify`) is the only build step needed before deploying, alongside the usual `composer install --no-dev` and `doctrine:migrations:migrate`.

---

## Part 3 - New project setup (run after architecture approval)

### 3.0 Stack-specific information to collect

Skip any question already answered in `.context/architecture.md` (for example the hosting target and domains recorded by `/architecture`) and reuse that answer.

1. **Database**: MySQL (default for this recipe) or another engine the user prefers.
2. **Admin back-office**: EasyAdminBundle (default) - ask which entities need CRUD screens, and what the two admin roles (`ROLE_ADMIN` / `ROLE_SUPERADMIN`, or the project's actual naming) should be able to do differently.
3. **File uploads**: does the project need them? (VichUploaderBundle if yes)
4. **Rich text editing**: does any entity need a WYSIWYG/rich-text field? (EditorJS via a custom form type if yes)
5. **Transactional email provider**: SendGrid (seen most often on this recipe) or another Symfony Mailer-supported provider.
6. **Hosting target**: see Part 2 - there's no default here, ask.

### 3.1 Scaffold

```bash
symfony new <project> --version=lts --webapp
cd <project>
composer require symfony/asset-mapper symfony/stimulus-bundle symfony/ux-turbo
composer require symfonycasts/tailwind-bundle --dev
php bin/console tailwind:init
composer require easycorp/easyadmin-bundle
composer require vich/uploader-bundle          # only if file uploads are needed
composer require symfony/mailer
```

Install PHPStan as in `.context/coding-conventions/php.md` (`composer require --dev phpstan/phpstan phpstan/phpstan-symfony phpstan/phpstan-doctrine`, `phpstan.dist.neon`, `phpstan-baseline.neon`, the `phpstan` composer script). Wire up `docker-compose.yml` and a FrankenPHP `Dockerfile` from Part 2's local-dev pattern, adjusted to the project's actual DB choice and any extra services.

Monolith: put `.prettierrc.json` (`"useTabs": true`, `"tabWidth": 4`) and `.prettierignore` at the repository root, since `templates/` and `assets/` live there, and document them in `.context/architecture.md`.

### 3.2 Replace placeholders and fill `.context/` files

- `.context/project-overview.md` and `.context/ui-context.md` use the shared identity and known visual preferences collected by init-project.
- `.context/architecture.md` - Part 1 above, with the Domain Model section filled in once entities are known.
- `.context/infra.md` - Part 2 above, with the actual hosting target filled in per §3.0.6.
- Security roles in `config/packages/security.yaml` and `.context/architecture.md`'s Auth section, per §3.0.2.

### 3.3 Verify locally

`docker compose up`, confirm `/` and `/admin` both load, `php bin/console tailwind:build --watch` runs without error, and `docker compose exec php composer phpstan` passes.

### 3.4 Cleanup

Once the setup is complete and verified, ask: **Delete `.context/stacks/`? (yes / no)**. On yes, remove the whole folder (this recipe and the others): the project no longer needs them, and everything stays recoverable from Git. Do not stage anything.

---

## Part 4 - Existing project

### 4.1 Explore the existing codebase (silent)

Read `src/`, `templates/`, `assets/`, `config/packages/security.yaml`, `composer.json`, `importmap.php`, and any `docker-compose.yml`/deploy scripts present.

### 4.2 Collect missing info

Same list as Part 3 §3.0, but only ask for what the codebase doesn't already reveal (check `composer.json` for EasyAdmin/Vich/mailer packages, `config/packages/security.yaml` for roles, `docker-compose.yml` for the DB engine and any extra services).

### 4.3 Wire up `.context/` files

Same as any recipe's Path B: fill `project-overview.md`, `architecture.md` (Part 1, adapted to what's actually there), `infra.md` (Part 2, filled from the actual deploy setup found), `ui-context.md`, `progress-tracker.md` - only where missing or still placeholder.

### 4.4 Audit and complete infrastructure

Check `.env`/`.env.local` for missing values (DB credentials, mailer DSN, any upload/storage config), and whatever CI/CD is already in place (or note that none exists yet, and ask the user whether to set one up).

### 4.5 Cleanup

Same as Part 3 cleanup: delete `.context/stacks/` after confirmation.
