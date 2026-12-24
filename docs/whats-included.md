# What's included

## `.context/`

The project's persistent context. See `.context/ai-workflow-entrypoint.md` for the full read order.

| Path | Role |
| --- | --- |
| `project-overview.md`, `architecture.md`, `infra.md`, `ui-context.md` | The project's framing: product (problem, perimeter, success criteria, constraints), architecture, infrastructure, design tokens |
| `project-settings.md` | `Target branch:`, `Design workspace URL:`, `Test command:`, `Typecheck command:`, `SEO:` (`yes`, `no`, `hybrid`), `SEO public scope:`, `Starter source:`, `Starter version:`. Each spec gets a temporary local worktree and branch; verified changes are reviewed on the local target branch. The workflow creates no PRs. |
| `progress-tracker.md`, `feature-specs/` | Work in progress, specs (each ends with its test map) |
| `coding-conventions/` | `global.md`, `security.md`, `tdd.md`, `html.md`, `accessibility.md`, `seo.md`, `performance/`, and one file per supported stack (Symfony API and Twig fullstack, Next.js, Gatsby, plus styling). Each stack file is modeled on a real reference project and describes its `src/` layout. Keep these reference files intact; read the ones matching the architecture documented in `.context/architecture.md`. |
| `stacks/` | Stack recipes: `symfony-nextjs-contabo`, `symfony-twig-stimulus`. `/architecture` may consult them as examples after learning the product constraints; they are not a closed menu, and `/init-project` never selects or executes one. Apply an approved recipe with `/setup-stack` after the architecture decision; its last step deletes `.context/stacks/` once the setup is done. |
| `adr/`, `memory/` | Decisions with rejected alternatives, and corrections or validated approaches, both loaded automatically, with no command; a superseded ADR is deleted (Git keeps it), and a memory note that became a rule moves into the workflow files |
| `commands/`, `agents/` | Canonical commands ([Every command](commands.md)) and subagents, written once, with the rules several commands share in `commands/shared-rules/`; `scripts/sync-wrappers.sh` generates their wrappers for each tool (`.claude/`, `.opencode/`), so the workflow is the same whichever local coding agent you use; `scripts/worktree-stack.sh` gives a spec worktree its own Docker stack ([AI development workflow](workflow.md#local-stacks-and-fast-backend-tests)) |
| `security-rules/`, `ai-workflow-*.md` | The committed OWASP rules snapshot (below), the entrypoint and workflow rules |

**Supported stacks:** Symfony API with API Platform, Symfony with Twig and Stimulus, Next.js, and Gatsby, with TypeScript, JavaScript, React, PHP, HTML, Tailwind, and UI conventions. PHP runs on FrankenPHP, static analysis is PHPStan (level 8, locally and in the GitHub workflow), and JavaScript dependencies are managed with pnpm.

**Quality rules in force:** a red-green-refactor TDD loop per acceptance criterion for business logic and bug fixes, with test tools chosen per stack at `/architecture` time; the simplicity ladder from the Absolute Directive; per-stack performance rules; HTML and SEO rules for SEO-friendly projects; and OWASP-backed security review.

## Outside `.context/`

- **`.claude/`, `.opencode/`** - the generated command and agent wrappers, plus Claude Code's hooks and settings (guardrails below). Without Claude Code, run `bash .context/scripts/sync-wrappers.sh` after editing a source.
- **`.githooks/pre-commit`** - a plain git hook (not tool-specific), activated once per clone when `/init-project` initializes the shared workflow (`git config core.hooksPath .githooks`), so it applies regardless of which AI tool is committing.
- **`infra/`** - reference deploy scripts and nginx configurations for the supported stack recipes; stack-specific setup is applied separately.
- **`.github/workflows/`** - CI/CD examples matching the current stack recipes; they are not installed or selected by `/init-project`.

## Guardrails that run automatically

| Guardrail | Effect |
| --- | --- |
| `.claude/hooks/check-request-scope.sh` (prompt hook) | Suggests `/spec` first when a request looks like substantial feature work |
| `.claude/hooks/enforce-spec-pipeline.sh` (pre-write hook) | Refuses writes to application code while a spec is in progress with unchecked criteria |
| `.claude/hooks/sync-wrappers-on-edit.sh` (post-write hook) | Regenerates the `.claude/` and `.opencode/` wrappers when a source in `.context/commands/` or `.context/agents/` changes |
| `.githooks/pre-commit` | Refuses a commit whose staged wrappers are out of date with their staged sources (`.context/scripts/sync-wrappers.sh --check`), and a commit on `feature/<spec-id>` unless that spec exists and `/dev` has picked it up |
| Spec framing gate | `/spec` stops until `/init-project`, the product framing in `project-overview.md`, architecture (with `## Testing`), and the design system are complete |
| Commit and push gate | Nothing commits or pushes unless you directly invoke `/commit-and-push`: `/spec`, `/dev`, `/implement`, `/implement-queue`, `/implement-swarm`, quick fixes, and reviews never commit, push, or invoke it. The fix it prepares when a deployment fails also stays uncommitted until you invoke it again |
| Mandatory review gate | Every direct code edit is followed by the reviews before the work counts as done |

## Security rules

`/review-security` keeps `.context/coding-conventions/security.md` as the project's authority and uses the [OWASP Secure Coding Markdown compilation](https://github.com/vchirrav-eng/owasp-secure-coding-md) for supplementary rule IDs. The starter commits the snapshot under `.context/security-rules/` (`rules/*.md` plus `source.json` with the upstream commit), so a project needs no network, Python, or first download, and every machine reviews against the same rules. Review reports include the source commit SHA.

A weekly GitHub Action (`.github/workflows/update-security-rules.yaml`), which runs in the starter repository only even though a cloned project receives the file, clones the upstream, and when its commit differs from `source.json` opens a pull request that must be reviewed before merge, because the rules are reference data fed to the security review. The starter repository must allow GitHub Actions to create pull requests. Projects receive the snapshot through `/update-projects-workflows` like any other workflow file; they never refresh it themselves, and their own `security.md` is preserved. A project that earlier ran its own updater script or Action deletes `.github/workflows/update-security-rules.yaml` and any old `.cache/security-rules/` folder itself, and the workflow update removes the old updater script from `.context/scripts/`. Delete the old `security-review-ecc` skill copies yourself.

The upstream repository currently declares no redistribution license. The starter owner accepts that: every project repository is private and holds a copy of the rules. Revisit this if the upstream adds a license or if a project becomes public.
