# AI Development workflow

Context and conventions live in `.context/` - start with `.context/ai-workflow-entrypoint.md` (also linked from `AGENTS.md`/`CLAUDE.md`).

The command names below use slash notation for readability. Claude Code and OpenCode both use slash commands (for example, `/spec`, `/implement`, and `/commit-and-push`) and follow the same canonical instructions in `.context/commands/`.

## Framing (once)

Run `/init-project` to populate shared project context and workflow settings without choosing a stack. It also settles the SEO question as one of three values stored in `.context/project-settings.md`: **yes** (the whole user-facing product is SEO-friendly), **no** (nothing is indexed), or **hybrid** (a public part is SEO-friendly and the rest, typically an authenticated dashboard, is not, with the public scope listed in `SEO public scope:`). `yes` and `hybrid` turn on `.context/coding-conventions/seo.md` and `/review-seo`, and `/spec` then flags each spec with `seo: true` or `false` so the review is launched, and mentioned, only for work that touches the SEO-relevant part; `html.md` applies to all markup either way. Then run `/prd` and `/architecture` manually, one at a time. For a new project, run `/setup-stack` to apply the approved stack-specific setup, then `/setup-backup` when the project has a database; run `/design-system` for UI projects once the UI stack and its tokens exist. `/spec` is blocked until shared initialization, the product framing, architecture, and (for UI projects) the design system are complete. Repeat framing later only if the documented product or architecture has drifted.

```mermaid
flowchart LR
  init["/init-project<br/>shared setup + SEO decision"] --> prd["/prd<br/>once"]
  prd --> architecture["/architecture<br/>choose or document"]
  architecture --> setup["/setup-stack<br/>apply the approved stack"]
  setup --> backup["/setup-backup<br/>strongly recommended if there is a database"]
  backup --> ui{"User-facing UI?"}
  ui -- no --> firstSpec["Ready for the first /spec"]
  ui -- yes --> design["/design-system<br/>once"]
  design --> firstSpec
```

Each command is described in [Every command](commands.md).

## Day-to-day work: two paths

**Features** (the main path): once framing is done, the per-spec pipeline repeats for every feature:

```
/init-project → /prd → /architecture → /setup-stack (if needed) → /setup-backup (strongly recommended if there is a database) → /design-system (UI projects) → /spec
/spec → /implement                     (repeats, once per feature)
```

Use `/implement-queue <spec-id-or-file> <spec-id-or-file> [...]` when at least two already planned specs are ready and should run one after another (put dependencies first), or `/implement-swarm <spec-id-or-file> <spec-id-or-file> [...]` when they are independent and can run concurrently. Both run autonomously and never commit. You can pass exact IDs or drag and drop the `.md` spec files into any of these commands; their local `file:///...` URLs are resolved and checked against the current checkout. `/dev` and `/implement` accept the same file selectors, along with their existing name-fragment lookup.

**Quick fixes** (bugs, typos, small corrections - ≤ 3 files, no new feature): the agent pulls the branch, then writes code directly, no pipeline needed. Once the code is written, the agent runs `/review-conventions`, `/review-performance` and `/review-accessibility`, plus `/review-seo` on SEO-flagged work, in parallel and report-only, applies all their findings itself in one pass, then runs `/review-security` last, which fixes in place. `/review-performance` reports "Not applicable" on its own when the diff has no query or network call, loop, UI rendering, dependency change, or file handling, `/review-accessibility` stays silent when the diff has no markup, interactive behavior, visual style, client-side update or media, and `/review-seo` is launched only when the project is `SEO: yes` or `hybrid` (silent when the diff leaves the public scope). With `SEO: no` it is not launched or mentioned at all.

When a change is too small to deserve those reviews (a typo, a label, a value), invoke `/no-reviews <change>` instead: same quick-path limits, no reviews, only the tests of the touched files. Only you can start it; the agent never skips the reviews on its own.

```mermaid
flowchart LR
  fix["Quick fix<br/>≤ 3 files, no new feature"] --> pull["git pull --ff-only"]
  pull --> code["Write code directly"]
  code --> changes["/review-conventions"]
  code --> perf{"Query, loop, UI rendering,<br/>dependency or file handling<br/>in the diff?"}
  perf -- yes --> performance["/review-performance"]
  perf -- no --> na["/review-performance<br/>reports Not applicable"]
  code --> a11y{"Markup, interaction, visual style,<br/>client-side update or media<br/>in the diff?"}
  a11y -- yes --> a11yreview["/review-accessibility"]
  a11y -- no --> a11yna["/review-accessibility<br/>silent Not applicable"]
  code --> seo{"SEO: yes or hybrid<br/>and public scope touched?"}
  seo -- yes --> seoreview["/review-seo"]
  seo -- no --> seona["Nothing runs<br/>not launched, not mentioned"]
  changes --> apply["The agent applies<br/>every finding in one pass"]
  performance --> apply
  na --> apply
  a11yreview --> apply
  a11yna --> apply
  seoreview --> apply
  seona --> apply
  apply --> security["/review-security<br/>always last, fixes in place"]
  security --> handoff["Hand off the reviewed changes<br/>user invokes /commit-and-push"]
```

## Per-spec cycle

Each new spec uses a UTC ID in `yyyy_mm_dd_hh_ii_ss-spec-title` format (for example, `2026_09_27_15_42_31-add-search`). It gets its own temporary worktree, `.worktrees/<spec-id>/`, on a local branch `feature/<spec-id>` - one spec, one worktree, one branch, no PR. Existing numeric spec IDs remain supported. `/dev` creates the worktree and brings the spec and its design handoff into it; later commands resolve that worktree rather than assuming the session is already sitting inside it. Once implementation, spec verification, convention review, performance review, accessibility review, SEO review, and security review pass, the verified changes are transferred to the configured local target branch as uncommitted, unstaged changes. The worktree and feature branch are removed after the transfer is verified.

```mermaid
flowchart TD
  spec["/spec<br/>clarify and define one feature"] --> ui{"User-facing UI?"}
  ui -- yes --> designTool["Use any design tool<br/>(e.g. OpenDesign)"]
  designTool --> export["Review brief.md and add visual references to<br/>.context/feature-specs/design/{spec-id}/"]
  ui -- no --> dev["/dev<br/>create feature/{spec-id} worktree"]
  export --> dev
  export --> batch["/implement-queue or /implement-swarm<br/>several specs, autonomous"]
  ui -- no --> batch
  batch --> dev

  subgraph reviewLoop["Implementation and review: /implement, /implement-queue, /implement-swarm, or individual commands"]
    dev --> verify["/review-spec-implementation"]
    verify --> conventions["/review-conventions<br/>report-only"]
    verify --> performance["/review-performance<br/>report-only"]
    verify --> accessibility["/review-accessibility<br/>report-only"]
    verify --> seo["/review-seo, report-only<br/>only when the spec has seo: true"]
    conventions --> apply["The developer applies<br/>every finding in one pass"]
    performance --> apply
    accessibility --> apply
    seo --> apply
    apply --> security["/review-security<br/>last, on the final code, fixes in place"]
    security --> recheck["/review-spec-implementation again<br/>only if code changed after it,<br/>scoped to the changed files"]
    recheck --> clean{"All checks pass?"}
    clean -- no --> dev
    clean -- yes --> done["Spec marked done"]
  end

  done --> handoff["Transfer verified changes to local target branch<br/>remove temporary worktree and branch"]
  handoff --> localReview["User reviews on local target branch<br/>in VS Code or terminal"]
  localReview --> gate["Manual authorization<br/>only the user invokes commit-and-push"]
  gate --> ship["/commit-and-push"]
  ship --> pushed["Commit and push the target branch"]
  pushed --> deploy{"Active GitHub workflow:<br/>run succeeds?"}
  deploy -- yes --> live["Deployed"]
  deploy -- "no, fixable in the repository" --> fix["Developer fixes, reviews run<br/>fix left uncommitted"]
  fix --> localReview
  deploy -- "no, otherwise" --> report["Cause reported to the user"]
```

`/implement` is the recommended entry point for a feature - it's `/dev`, `/review-spec-implementation`, `/review-conventions`, `/review-performance`, `/review-accessibility`, `/review-security`, and, for specs with `seo: true`, `/review-seo` wired together into one self-correcting loop. The developer runs only the tests of the files it changed (never the tests that merely import them), and the verifier then runs the full suites once. The convention, performance, accessibility and SEO reviewers run in parallel on the same diff in report-only mode: they edit nothing and return their findings (file, line, rule, problem, expected fix). The developer then applies all of them in one pass: it knows the spec and the code, settles findings that conflict (a convention and an accessibility finding on the same component, for example), gives its reason for any finding it rejects, and is the only writer in the worktree, so no two edits collide. The security reviewer runs last on that final code and still fixes in place. Every fixer runs only the tests of the files it changed (rule: "Run scope per step" in `.context/coding-conventions/tdd.md`); a review run alone fixes in place as before. When the developer or the security reviewer edits code after the spec verification, the verifier runs again at the end of the iteration (in `/implement-queue` and `/implement-swarm` too, per spec and again on the integrated result); that re-verification reruns only what the changed files touch, their tests and the tests that import them (no tests for a documentation-only change, the full suite when a shared file changed or in doubt), and a failure there sends the loop back to `/dev`, where the same developer resumes with the fixes instead of a fresh one re-reading everything. It never commits or pushes: `/commit-and-push` is always a separate, manual step after `/implement` hands off. Each of the seven stays available individually for a narrower job (e.g. running `/review-security` alone after a manual edit).

Specs live in `.context/feature-specs/` as Markdown files with `status: todo / in-progress / done`, `ui:` and `seo:` frontmatter flags, and a `## Test map` at the end. `/spec` pulls the branch before planning, so the spec describes the current code, and explicitly classifies whether the feature has user-facing UI; non-UI specs skip design. New UI specs persist a design brief at `.context/feature-specs/design/<spec-id>/brief.md`; reviewed visual references and relevant assets live alongside it and travel with the spec worktree. The brief alone does not count as a reviewed visual reference; the user may explicitly approve a prose-only design. After review, the handoff places the changes on the local `Target branch` for manual inspection. `/commit-and-push` pulls, commits and pushes that target branch only after the user directly invokes it. Run `/status` at any point to see framing, design handoff, worktree, verification, and local-branch state.

After the user has reviewed and committed/pushed the local target-branch changes, the normal spec worktree is already gone and the target checkout is ready for the next spec. No second invocation or post-merge pull is needed. A queue or swarm batch normally removes the worktrees of every spec it transferred before handoff; if cleanup is interrupted, `/status` reports the manifest and `resume <batch-id>` on the command that started it (`/implement-queue` or `/implement-swarm`) safely resumes it before more implementation starts.

## Local stacks and fast backend tests

**One Docker stack per worktree.** Every stack publishes fixed host ports and container names, so two worktrees could not run their stacks at once. A project that commits a `docker-compose.worktree.yml` overlay lifts that limit: for each spec worktree, `/dev` runs `.context/scripts/worktree-stack.sh <worktree>`, which writes the worktree's ignored `.env` (its own Compose project name, so its own containers, network and database; the overlay; and its ports), then starts the stack from the worktree. The overlay gives every service a `${COMPOSE_PROJECT_NAME}_<service>` container name, publishes every port as `${NAME_PORT:-default}`, and repeats every port-dependent local URL (site, API, auth issuer and audience) with those ports. Worktree slot `n` gets each default port `+ 10 * n` (`8010` and `3010` for the first), the lowest slot whose ports are free on the machine: not published by a running container and not claimed in the `~/.worktree-stacks` registry, which forgets worktrees that no longer exist; a lock serializes allocations between agents. The main checkout and production never load the overlay. The handoff runs `docker compose down -v` from the worktree before removing it, so its containers, network and volumes go too. `/implement-swarm` gives each worker's worktree its stack, so parallel workers are safe for Docker projects that have the overlay; workers never start or stop a stack. These infrastructure files must be committed before an implementation starts: a worktree is created from the committed target branch.

**Faster starts.** The script gives every service whose `vendor/` is a volume one Composer cache, shared by all the worktree stacks of the machine (an external volume, so `down -v` keeps it), so a fresh worktree unpacks its PHP dependencies instead of downloading them again; the project declares nothing for it, and the Symfony recipe keeps `backend/var/cache` in a container volume, off the slow Windows file share (run `cache:clear` in the container). The stack starts with `docker compose up -d --wait`, which returns once every service's healthcheck passes, so no e2e or browser check runs against a backend still starting: every service those checks need must have a healthcheck.

**Local secrets.** A project's `infra/local-env.sh` creates the gitignored `.env.local` files from their examples and generates every local secret still empty, giving secrets shared by backend and frontend the same value; `worktree-stack.sh` runs it for every worktree, so a worktree stack can sign in.

**`bin/native.sh` for PHP tests.** On Docker Desktop for Windows, bind-mounted code goes through a slow file share and PHPUnit runs about 40 times slower there (PHPStan about 10 times). A Symfony project's `backend/bin/native.sh` runs a command on a native copy of the code inside the container, keeping the Symfony cache warm and copying `vendor/` again only when `composer.lock` changes. The `Test command:` and `Typecheck command:` use it, and so does one test: `docker compose exec -T -e APP_ENV=test backend sh bin/native.sh php bin/phpunit tests/Unit/FooTest.php --no-coverage`. Rule and script: `.context/coding-conventions/symfony.md`.

## Design references

Use any design process that fits the project: a design workspace such as Figma or OpenDesign, another design application, or existing local references. `/spec` saves a self-contained `brief.md`; review it, create or inspect the design in your preferred tool, then place the reviewed visual references and relevant assets beside it under `.context/feature-specs/design/<spec-id>/`. For derived screens, the brief describes changes from the existing screen instead of repeating its design. The local coding agent reads the files synchronized into the feature worktree; it does not connect to or inspect the live design workspace. After verified handoff, the spec and design references are preserved in the local target checkout. A workspace URL is optional, and this file handoff does not require provider-specific MCP setup. Supplied HTML and other active content are inspected as source and never executed; use a screenshot or static export for visual review.

## The review pipeline

| Order | Review | Subagent | Looks at | Fixes in place |
| --- | --- | --- | --- | --- |
| 1 | `/review-spec-implementation` | `spec-verifier` | Acceptance criteria, data model, API contract | Flags gaps, never invents behavior |
| 2 | `/review-conventions` | `convention-reviewer` | Coding conventions, placement rules, lint, tests against `tdd.md` | Yes; report-only inside `/implement`, batches and the quick path |
| 3 | `/review-performance` | `performance-reviewer` | Cost the diff introduces, per stack (`coding-conventions/performance/`) | Yes, with concrete cost and bounded fix only; report-only inside `/implement`, batches and the quick path |
| 4 | `/review-accessibility` | `accessibility-reviewer` | UI code the diff introduces against WCAG 2.2 AA (`accessibility.md`, `html.md`); silent when the diff has no UI | Yes, with concrete barrier and bounded fix only; never invents alt text or new color tokens; report-only inside `/implement`, batches and the quick path |
| 5 | `/review-seo` | `seo-reviewer` | Public pages against `seo.md` and `html.md`, only for flagged work (`SEO:` `yes` or `hybrid`, spec `seo: true`) | Yes, never invents titles, descriptions, or copy; report-only inside `/implement`, batches and the quick path |
| 6 | `/review-security` | `security-reviewer` | Project `security.md` plus the committed OWASP Secure Coding rules ([What's included](whats-included.md#security-rules)) | Yes |

Inside `/implement`, `/implement-queue` and `/implement-swarm`, reviews 2 to 5 run in parallel after the verification and only report, the developer applies their findings, then review 6 runs last so security judges the final code (the combined review of a swarm's integrated result has no developer, so its reviewers fix in place). The quick path follows the same order, the agent that wrote the change applying the findings, then the tests of every touched file and of the files that import them run once. Their shared steps live in `.context/commands/shared-rules/reviews.md`.

`/review-seo` runs only on flagged work: with `SEO: no`, or a spec whose `seo:` flag is `false` (set by `/spec`, like `ui:`, and `true` for `hybrid` only when the spec touches the public scope), it is neither launched nor mentioned in any report, handoff message, or status suggestion. When launched and nothing in the public scope changed, it returns "Not applicable" silently. Other subagents: `developer` (builds from precise instructions) and `codebase-researcher` (grounds a spec in analog features and best practices).

## Test-driven development

Every agent that writes code follows the red-green-refactor loop in `.context/coding-conventions/tdd.md`, one acceptance criterion at a time: the tests that pin the criterion, the minimum code to pass them, refactor, next criterion. This is deliberately not "write all the tests first", which lets an AI anticipate and over-build. It is mandatory for business logic (services, domain rules, state processors, security filters, hooks and schemas carrying business rules) and for bug fixes. UI components get component tests only when they carry behavior, and Playwright e2e tests cover only the journeys the spec marks as critical; simple CRUD, serialization groups, trivial utilities, config, generated files, pure markup/styling, and migrations are verified by running them.

- **Tools are chosen per stack.** `/architecture` fills a mandatory `## Testing` table in `.context/architecture.md` (backend unit and integration, frontend logic, components, e2e), and `/spec` is blocked until it is complete. Stack recipes under `.context/stacks/` provide defaults.
- **Acceptance criteria drive the cycles.** Each criterion that touches business logic becomes one red-green cycle with one to three test cases, worked from simplest to richest; a criterion that is pure UI, markup, styling, copy, or configuration is marked "verified manually" with the method used.
- **Evidence.** The implementing agent records a `## Test map` (one row per criterion: its tests, or "verified manually" and how) at the end of the spec. `/review-spec-implementation` checks that every criterion is mapped or verified and can run a neutralization check on criteria guarding security or data integrity (break the logic, confirm its test goes red, restore); `/review-conventions` checks that tests assert behavior rather than mirror the implementation.
- **Browser verification.** After UI work the agent checks the result in a real browser, using Claude in Chrome under Claude Code and Playwright elsewhere. That is inspection only; committed e2e tests use Playwright.

## Autonomous spec batches

```mermaid
flowchart TD
  specs["Several planned specs<br/>todo"] --> mode{"Dependent specs?"}

  mode -- "yes: run in the given order" --> queue["/implement-queue"]
  queue --> q1["Spec 1<br/>worktree + subagent + reviews"]
  q1 --> q2["Spec 2, built on spec 1's verified result<br/>worktree + subagent + reviews"]
  q2 --> qn["Spec N ..."]
  qn --> final["Final checks on the combined result<br/>tests, typecheck, convention, performance and security reviews, plus SEO when a spec is flagged"]

  mode -- "no: independent" --> swarm["/implement-swarm"]
  swarm --> w1["Worker 1<br/>worktree + reviews"]
  swarm --> w2["Worker 2<br/>worktree + reviews"]
  swarm --> wn["Worker N ..."]
  w1 --> integrate["Integrate diffs in a temporary worktree<br/>resolve overlaps, aggregate checks"]
  w2 --> integrate
  wn --> integrate
  integrate --> final

  q1 -. "fails after 5 review rounds" .-> excluded["Spec set aside<br/>worktree kept, resume with /dev"]
  w1 -. "fails after 5 review rounds" .-> excluded

  final --> transfer["Transfer to local target branch<br/>uncommitted, unstaged"]
  transfer --> report["Final report<br/>decisions made, excluded specs, checks"]
  report --> review["User reviews with git diff HEAD"]
  review --> ship["/commit-and-push<br/>direct user invocation only"]
```

`/implement-queue` and `/implement-swarm` are for unattended runs. Start one, walk away, and read the final report. Neither ever commits or pushes: the result lands uncommitted on the local target branch, and only your later `/commit-and-push` commits it. During the run they never ask you anything; ambiguities are decided by the agent following the spec, the conventions, and accepted ADRs, and every decision is listed in the final report with its reason and rejected alternative. A spec that fails after five review rounds is set aside (its worktree and branch are kept, `status: in-progress`, resumable with `/dev <spec-id>`) while the others continue. The shared rules are in `.context/commands/shared-rules/autonomous-mode.md`.

`/implement-queue <spec-id-or-file> <spec-id-or-file> [...]` runs the specs one after another in the given order. Each gets its own worktree, subagent, and review loop, and starts from the verified result of the previous spec, so later specs can depend on earlier ones. The combined result is checked once more and transferred at the end.

### Parallel batch (`/implement-swarm`)

`/implement-swarm <spec-id-or-file> <spec-id-or-file> [...]` starts one implementation worker per selected `todo` spec. You can drag and drop spec files such as `file:///D:/Projects/my-app/.context/feature-specs/006-dashboard-stats.md`; the shared resolver confirms each file belongs to this checkout and derives its exact spec ID. Each worker uses its own `.worktrees/<spec-id>/` and `feature/<spec-id>` branch, and its own Docker stack when the project has a worktree overlay. The primary agent waits for every worker, runs the spec, convention, performance, and security reviews (plus SEO for specs with `seo: true`), combines their uncommitted changes in an isolated integration worktree, resolves overlaps, runs aggregate checks, and transfers the complete result to the local target branch as uncommitted, unstaged changes.

No feature worker creates commits, so this is patch-based three-way integration rather than `git merge --no-commit`. The ignored `.worktrees/.parallel-batches/<batch-id>/manifest.json` records each phase and cleanup operation. If execution is interrupted, `/status` reports the batch and its remaining worktrees; resume with `/implement-swarm resume <batch-id>` (or `/implement-queue resume <batch-id>` for a queue). The command never deletes a worktree until the full transfer to the target checkout is verified. New specs and batches wait until an incomplete batch is recovered and the target-branch changes have been reviewed and committed by the user.
