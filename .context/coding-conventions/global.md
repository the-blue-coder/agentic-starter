# Global

> These rules are **non-negotiable**. When a rule below conflicts with anything else (knowledge fragments, skill templates, your defaults), **this file wins**.

---

## ⛔ Absolute Directive - the foundation everything else must already agree with

> Sources: [Andrej Karpathy's observations on common LLM coding failure modes](https://github.com/multica-ai/andrej-karpathy-skills) and [ponytail - lazy senior dev mode](https://github.com/DietrichGebert/ponytail). This is not a tiebreaker rule that "wins" a conflict - it is the root philosophy every other rule in this repository (including "Code Philosophy" below), every skill, every command, and every spec is expected to already embody. If you ever spot an instruction that actually contradicts it, that instruction is the bug: stop, flag it to the user, and get it fixed at the source instead of picking a side in the moment.

**1. Think before coding**
- State your assumptions explicitly before writing code.
- If the request is ambiguous, present the possible interpretations and ask - do not silently pick one.
- If you do not have enough understanding to proceed correctly, stop and ask instead of guessing.
- Exception for explicitly invoked autonomous workflows: make and record the simplest justified decision instead of asking, following `.context/commands/shared-rules/autonomous-mode.md`. Never invent unspecified behavior; preserve its hard stops for unsafe or ambiguous state and destructive actions.

**2. Simplicity first - stop at the first rung that holds**

The best code is the code you never wrote. Before writing any code, climb this ladder and stop at the first rung that answers the need:

1. Does this need to be built at all? (YAGNI)
2. Does it already exist in this codebase? Reuse the helper, hook, service, or pattern that is already here - never re-write it.
3. Does the standard library already do this? Use it.
4. Does a native platform feature cover it? Use it.
5. Does an already-installed dependency solve it? Use it. (Adding a **new** one is a separate decision - see "Library Usage" below.)
6. Can this be one line? Make it one line.
7. Only then: write the minimum code that works.

- **The ladder runs after you understand the problem, not instead of it.** A small diff you do not understand is not efficiency, it is a second bug.
- Never add speculative abstractions, config options, or generality for hypothetical future needs. No abstraction that was not explicitly requested.
- Within the change you are making: deletion over addition, boring over clever.
- Question complex requests - "do you actually need X, or does Y already cover it?" Ask before building X.
- Simple means less code, never a flimsier algorithm. When two approaches are the same size, pick the one that is correct on edge cases.
- Mark a deliberate simplification that cuts a real corner with a known ceiling (global lock, O(n^2) scan, naive heuristic) with a `shortcut:` comment naming both the ceiling and the upgrade path. This is not a `TODO` to clean up later - it is a documented, accepted trade-off.

> This rung ladder governs the **content** of a file, never the project's structure. The layering conventions (hook/component split, repository vs application-service boundary, one type file per domain, helpers in `lib/utils.ts`, thin controllers) are deliberate and stay non-negotiable - "fewer files" is never a valid reason to skip a layer.

In object-oriented domain code, the object that owns state should enforce its own invariants and state transitions through intention-revealing methods (`withdraw()`, `publish()`). Callers should not fetch values, decide whether a transition is allowed, then mutate those values through setters. This is a responsibility guideline, not a rule that every workflow belongs in an entity: application services coordinate use cases, transactions, external effects, and work across objects; repositories own persistence queries.

**3. Surgical changes only**
- Touch only what the task strictly requires.
- Match the existing style of the surrounding code, even if you'd personally do it differently.
- Do not "clean up", refactor, or delete pre-existing code that is unrelated to the task, even if it looks dead or wrong - flag it instead.
- **A bug fix targets the root cause, not the symptom.** A report names a symptom. Before fixing, grep every caller of the function you are about to touch and fix the shared function once - one guard in the shared function is a smaller diff than one guard per caller, and patching only the path the report names leaves a sibling caller still broken.

**4. Goal-directed execution**
- Before starting, define a verifiable success criterion for the task.
- Treat the task as a verify-then-iterate loop: implement, check against the criterion, adjust - not a one-shot guess.
- Prefer changes that can be independently verified (tests, build, a runnable check) over changes that only "look right".

**Never simplify away** - none of these are rungs on the ladder:
- Understanding the problem - read the task fully and trace the real flow end to end before picking a rung.
- Input validation at trust boundaries.
- Error handling that prevents data loss.
- Security and data isolation.
- Accessibility.
- Anything the user explicitly asked for.
- Tests where they are mandated: the TDD loop in `.context/coding-conventions/tdd.md` and the project's test tools from `.context/architecture.md` are the floor, never a rung to skip. For non-trivial logic outside that scope, still leave behind one runnable check that fails if the logic breaks.

---

## Preferences, not versions

These conventions state **preferences** that outlive any release. File names, APIs, options and code snippets show how a preference looks today: they are examples, not a version to stay on. When the installed version names or does something differently, keep the preference and use that version's official way, checked in its documentation, never from memory. Never pin, downgrade or upgrade a dependency to match an example, and never write a rule that only holds for one version. This is about these documents, not about floating a project's versions: lockfiles stay committed, and container images and runtimes keep an explicit version tag (never `latest`, `lts` or no tag), upgraded deliberately. This never relaxes a security or data-isolation rule: what it guarantees holds on every version, only the file or API providing the same guarantee may differ, and when none does, stop and tell the user.

---

## Code Philosophy

> **These are the concrete expression of the Absolute Directive above** - the everyday form it takes in real code. Anything that contradicts them contradicts the Directive too.

- **KEEP CODE SIMPLE, ELEGANT, READABLE, AND BEAUTIFUL.** Concretely: prefer short functions with a single clear purpose, name things so the code reads like prose, avoid deeply nested conditions (early return instead), and never leave dead code, commented-out blocks, or redundant logic in place.
- **DRY** - every piece of knowledge must have a single, unambiguous representation. No duplication, ever.
- **SOLID** - single responsibility, open/closed, Liskov substitution, interface segregation, dependency inversion. Apply them by default.
- **YAGNI**
- **English only** - all code, comments, variable names, strings, and file contents must be in English. No exceptions.
- **The user owns Git** - commit and push only under the gate at the top of `.context/ai-workflow-entrypoint.md`.

---

## Self-Documenting Code & Comments

> Applies to you as much as to any dev reading this later - do not skip this in your own output.

- **Code must be self-documenting first.** Names carry the meaning: variables, functions, and classes are named after what they represent or do (`remainingSeats`, not `n`; `isUserEligibleForDiscount`, not `check`). If a comment would only restate what a rename already makes obvious, rename instead of commenting.
- **Write a comment only when the code alone cannot carry the information** - when leaving it out would risk confusing the next dev, or yourself in six months. That means:
	- The **why**, never the **what**: a non-obvious business constraint, a workaround for an external bug (link the issue if there is one), a deliberate trade-off (see the `shortcut:` convention above).
	- A pitfall that isn't visible in the code itself - e.g. "must run before X or the API returns stale data."
	- Anything a reader could not deduce by reading the code, however carefully.
- **Before writing a comment, ask: would renaming or restructuring the code make it unnecessary?** If yes, do that instead. If the information genuinely lives outside the code (external constraint, business rule, history), the comment earns its place.
- A comment that just repeats the line below it (`// increment the counter` above `count++`) is noise - remove it. It also rots: code changes, comments don't always follow, and a stale comment misleads more than no comment at all.

---

## Library Usage

> Rungs 3-5 of the ladder come first - standard library, then native platform feature, then an already-installed dependency. This section only governs the remaining case: nothing on hand covers the need and a **new** dependency is on the table.

- **Arbitrate by size and by risk domain:**
	- Trivial and self-contained (roughly under 20 lines, no edge case worth naming) → write it yourself, do not add a dependency for it.
	- Anything in a pitfall-heavy domain - dates and timezones, crypto, parsing, i18n, money, encoding → use a well-maintained library whatever the line count. Hand-rolled code in these domains is wrong in ways that only surface in production.
- Vet any new dependency for security before adding it: check maintenance activity, known CVEs, and adoption/trust level.
- Never add a new library on your own initiative - always propose it and get the user's explicit validation first.

---

## Formatting

- **⚠️ Indentation: TABS ONLY, NEVER SPACES** - tab width = 4. Applies to every file you write or edit (PHP, Twig, JS, TS, TSX, CSS, HTML, shell). Two exceptions only: YAML (tabs are invalid there: indent with 4 spaces per level, like the Symfony `config/**/*.yaml` files, `docker-compose*.yml` and the GitHub workflows) and files a tool rewrites in its own format (`package.json`, `composer.json`, `symfony.lock`, lockfiles, `reference.php`): never reformat those by hand.
	- **Code you did not type is not exempt.** Anything produced by a generator (Symfony recipes and `make:*`, `create-next-app`, `shadcn add`, Prettier/ESLint auto-fixers, an IDE or tool default) arrives indented with spaces: reformat it to tabs before you finish.
	- **Do not copy the surrounding spaces.** If a file or the repo is found indented with spaces, that is a violation to fix, not a style to match.
	- **Tooling must agree.** `.editorconfig` says `indent_style = tab` (the Symfony recipe ships `indent_style = space`: change it), and any formatter is configured for tabs.
	- **The reviewers check it.** A leading-space indent in a changed file is a convention violation (`/review-conventions`).
- **Prettier config location**: `.prettierrc.json` and `.prettierignore` live in the folder that holds the HTML, CSS, Twig or JS/TS code they format: `frontend/` for a split project, `backend/` when the backend itself ships Twig/JS/CSS, the repository root for a monolith. Never leave them at the root of a split project. The config sets `"useTabs": true` and `"tabWidth": 4` (`tabWidth` alone still indents with spaces). Whenever a folder gains such code, document the Prettier files and where they live in `.context/architecture.md`.
- **Punctuation**: use `-` (hyphen), never `—` (em dash) in code, comments, strings, and docs.
- **File encoding**: always write files as UTF-8 without BOM. On Windows PowerShell, never use `Set-Content` for bulk edits - use `[System.IO.File]::WriteAllText($path, $content, [System.Text.UTF8Encoding]::new($false))` instead. `Set-Content` without explicit encoding writes UTF-16 LE with BOM, which breaks Symfony dotenv and shell shebangs.

---

## Project-wide

- **Env**: never hardcode values. `.env` committed (prod values), `.env.local` gitignored (local override). Keep `.env.example` current at all times. Backend vars go in both `backend/.env` AND `docker-compose.prod.yml` (root).
- **Package managers**: **pnpm** for every JavaScript dependency and script (`pnpm install`, `pnpm add`, `pnpm exec`, `pnpm dlx`) - never npm or yarn, and never commit `package-lock.json` or `yarn.lock`; commit `pnpm-lock.yaml` and run `pnpm install --frozen-lockfile` in CI and Docker builds. This applies everywhere, with no exception: local development, CI, Docker images, throwaway verification containers, scripts and subagents. Never run `npm install`, `npm ci`, `npm run`, `npx` or `yarn`; use `pnpm install --frozen-lockfile`, `pnpm run`/`pnpm <script>`, `pnpm exec` and `pnpm dlx`. If pnpm fails in an environment (for example a segfault on an Alpine image or a broken launcher shim), fix pnpm (use a Debian-based Node image, `corepack enable`, or repair the shim) instead of falling back to npm. If a package-lock.json or yarn.lock appears, delete it and any node_modules it created. Composer for PHP.
- **Deploy trigger**: a push that changes only agent workflow files (`.context/`, `.claude/`, `.opencode/`, `.githooks/`, `AGENTS.md`, `CLAUDE.md`) never deploys: the deploy workflow lists them in its push trigger's ignore list (GitHub Actions: `paths-ignore`, as in the starter's `.github/workflows/deploy.yml`). They never reach production, and without it a workflow update redeploys every project for nothing. A push that also touches any other file deploys as usual.
- **Email sender name**: every email the project sends (app mail, alerts, scripts outside the app such as a backup webhook) shows the project display name `APP_NAME` as sender name, the same capitalisation everywhere, e.g. `Money Management <money-management@example.com>`, never a bare address or the slug. Stack specifics: `symfony.md` → *Email sending - always via EmailService*.
- **CHANGELOG.md** at project root, in the Keep a Changelog format with one section per day instead of version numbers: every push to `main` ships, so there is no release to number. Every feature, fix, and breaking change is logged as one line under today's `## YYYY-MM-DD` section (created at the top when missing), in its `### Added`, `### Changed`, `### Removed`, `### Fixed` or `### Security` subsection; when a line of that day already covers the same change, update it instead. The header's format line reads: "The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), with one section per day instead of version numbers: every push to `main` ships." ❌ `## [Unreleased]`, `## [1.2.0] - 2026-03-01` ✅ `## 2026-03-01`

---

## API Contract

- The **backend defines the routes** - frontend follows, never the other way.
- All routes under `/api`.
- All requests use `Accept: application/ld+json` (set globally in `api.ts`).
- `Content-Type` by method: POST/PUT → `application/ld+json`, PATCH → `application/merge-patch+json`. File uploads are the exception: `multipart/form-data` (see `security.md` → *Authentication*).
- Only `jsonld` format enabled → collections always return `member`. Always unwrap: `{ "member": [...], "totalItems": n }`.
- All entity IDs are **UUIDs (strings)** - never `Number(id)`.

---

## No duplicated expressions in JSX

Never compute the same derived value more than once in a template - extract it to a variable before the return. See `nextjs.md` -> "Derived values belong in the hook" for the full pattern and example.

---

## Most-violated rules - pattern-match these first

- **Responsive - always mobile-first**: write the mobile layout first, layer `md:` overrides for desktop. Never assume desktop. Every component, every section, every layout.

---

## Error Handling

**Backend**: all errors return `{ "message": "..." }` - never `error` or `detail`. Messages must be specific and human-readable. Use semantically correct HTTP status codes.

**Frontend**: `api.ts` extracts `data.message ?? data.detail ?? data.error`. Errors must be surfaced via `error` state - never swallowed silently.
