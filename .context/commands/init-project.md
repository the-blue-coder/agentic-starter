---
description: "Set up the starter's shared, agent-agnostic project context and workflow settings without choosing a stack"
argument-hint: "<optional context>"
allowed-tools: Read, Write, Edit, Bash, Glob, Grep
---

You initialize the starter's shared project context. Stack and technical architecture decisions belong to `/architecture`, after product framing where applicable. This command is stack-agnostic and must not bootstrap the application.

## Phase 1 - Determine the project state

Ask whether this is a fresh project or an existing codebase being connected to the workflow. Inspect the repository and current `.context/` files before asking for information. Preserve useful project documentation and any non-placeholder settings.

`/architecture` can be run independently on an existing project with no `.context/`; in that architecture-only path it creates only `.context/architecture.md`. Use `/init-project` when the user wants the broader shared workflow initialized.

## Phase 2 - Collect only shared project information

Ask only for facts that cannot be inferred:
- Project display name and a stable project slug
- A short product objective and intended users
- Whether it has a user-facing UI and public pages, and whether it should be found through search engines. Settle it as one of three values: **yes** (the whole user-facing product is SEO-friendly), **no** (nothing is indexed, such as an internal tool or a private app), or **hybrid** (a public part is SEO-friendly and the rest, typically an authenticated dashboard, is not). For `hybrid`, also collect the public scope: the routes or areas that must be indexable. Recommend `hybrid` when the product has both public pages and a logged-in area, and `no` when there is no public page. The answer drives `.context/coding-conventions/seo.md` and `/review-seo`
- For UI products: visual preferences already known (theme, colors, typography, layout, references)
- Optional design workspace URL, or `-`; a provider is never required because design references can be local
- Existing GitHub repository URL if one exists; do not create a repository unless the user explicitly asks
- Target branch when it cannot be inferred from repository configuration or `origin`
- Test and typecheck commands when they cannot be inferred; use `-` if not applicable (test technologies per layer are chosen later in `/architecture`'s `## Testing` section)

Do not ask the user to decide a stack here. Do not collect stack-specific hosting, database, auth, port, or deployment details; `/architecture` handles those when selecting a new architecture.

Inspect the configured Git remote and target branch with read-only Git commands when available. The workflow does not require GitHub CLI because it creates no pull requests. The `origin` remote must exist before `/commit-and-push` can push; do not add or change a remote without the user's request.

## Phase 3 - Populate shared context

Update the starter's shared context files while preserving non-placeholder, project-specific content:
- `.context/project-overview.md`: identity, objective, audience, goals, and core flow; leave unanswered product details explicit rather than invented. Scope, success criteria, constraints, and a reference product belong to `/prd`.
- `.context/project-settings.md`: target branch, optional `Design workspace URL:`, test/typecheck commands, `SEO:` (`yes`, `no`, or `hybrid`), and `SEO public scope:` (the indexable routes or areas for `hybrid`; `-` for `yes` and `no`). Keep one temporary feature branch and worktree per spec. `/implement-queue` (in series) and `/implement-swarm` (in parallel) may coordinate multiple spec worktrees autonomously through a resumable local batch manifest; both single and batch flows hand reviewed changes to the local target branch without pull requests.
- `.context/ui-context.md`: record only visual preferences the user knows. Leave implementation-derived tokens and component details for `/design-system` after the UI architecture exists.

If a relevant file is missing, create only that shared context file from the starter's format. Do not overwrite custom non-placeholder content. Record the supplied repository URL in the appropriate project context if the current template has a suitable field; otherwise report it without adding a new schema just for the URL.

Activate the shared git hook only when `.githooks/pre-commit` exists and the repository does not already use a different hooks path:

    git config core.hooksPath .githooks

Retire the starter's own documentation and changelog, which describe the starter and not this project. It applies only when `README.md` still contains the line `This agentic starter helps you build` (a project's own README never does, and is left untouched). Ask once: **Replace the starter README, delete its `docs/` pages and starter-only command, and reset `CHANGELOG.md`? (yes / no)**. On yes:
- Rewrite `README.md` as the project's own: `# <project display name>` followed by the objective from Phase 2, nothing else, so no link can point to a deleted page.
- Delete only the starter pages in `docs/` (`commands.md`, `getting-started.md`, `whats-included.md`, `workflow.md`), then `docs/` itself only if it is now empty. Any other file there is the project's and stays.
- Delete the starter-only command `/update-projects-workflows`: `.context/commands/update-projects-workflows.md`, its wrappers `.claude/commands/update-projects-workflows.md` and `.opencode/commands/update-projects-workflows.md`, and its internal procedure `.context/commands/pull-starter-updates.md`. They run only from the starter.
- Reset `CHANGELOG.md`, which holds the starter's own history, so the project's changelog starts clean: keep only its header (the title and the format lines), with no section: the first entry creates its day section (CHANGELOG rule in `.context/coding-conventions/global.md`). Never carry a starter entry into the project's changelog. From then on, any change to `README.md` is recorded in `CHANGELOG.md` (`.context/ai-workflow-rules.md`).

Everything stays recoverable from Git. Do not stage anything.

Do not edit `.context/architecture.md` or `.context/infra.md`; architecture and approved stack-specific setup own those files. Do not change application source, manifests, environment files, CI, infrastructure, hosting, or deployment. Do not install dependencies, scaffold a stack, generate a recipe, remove `.context/stacks/`, or prune coding conventions. Keep the available stack recipes and conventions intact for `/architecture` and later project work.

## Phase 4 - Hand off

Report the context/settings created or updated and any unknowns. For a fresh project, recommend this manual sequence:

1. `/prd` to settle the product perimeter in `.context/project-overview.md`.
2. `/architecture` to choose and document the technical architecture.
3. `/setup-stack` to apply the approved stack-specific setup (a separate, explicit step).
4. `/setup-backup` when the project has a database (database backup to S3, run after the first deploy; strongly recommended, never blocks `/spec`, which reminds you until it is done).
5. `/design-system` for a UI project once its UI stack and tokens exist.

For an existing project, `/architecture` may be run before or after this command; if the user only wants the architecture documented, use `/architecture` directly. Commands are separate and never chain automatically.

Shared initialization is complete for `/spec` only when `.context/project-overview.md` records the actual project name and a project-specific Overview, goals, and core flow, with no unresolved starter placeholders in those sections. Scope, success criteria, constraints, and the reference product are completed later by `/prd`. `.context/project-settings.md` exists and has a concrete `Target branch:` value, plus the `Design workspace URL:`, `Test command:`, and `Typecheck command:` keys. `-` is valid for the optional URL and commands when they do not apply. `SEO:` must be exactly `yes`, `no`, or `hybrid`, and `hybrid` also needs a concrete `SEO public scope:`. Completing this command alone does not make a project ready for `/spec`; the PRD, architecture, and UI design system (for UI projects) must also pass `/spec`'s framing gate.
