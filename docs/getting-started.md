# Getting started

For a new project or an existing project that does not yet have `.context/`, run `/init-project` first. It inspects the existing codebase and initializes shared project context without choosing or bootstrapping a stack. Then run `/prd` followed by `/architecture`, run `/setup-stack` to apply the approved stack setup, run `/setup-backup` if the project has a database, and run `/design-system` if the project has a UI. `/architecture` alone is only the narrow documentation path when you want to record an existing project's architecture; it creates only `.context/architecture.md` and does not replace `/init-project` or unlock `/spec`.

The workflow does not require the GitHub CLI, but `/commit-and-push` needs it installed and signed in (`gh auth login`) to follow the deployment after a push. Configure the project's `origin` remote and local target branch so the user-authorized `/commit-and-push` command can push after local review.

## Updating projects from the starter

Do not rerun `/init-project` when the shared project settings are already populated. Projects never pull starter updates themselves: run `/update-projects-workflows` **from the starter checkout**, committed and pushed. A project session asked to update its workflow refuses and points here.

The command finds every local project next to the starter that has `.context/` (or only the folders you name), plans each one in parallel without changing anything, and shows one plan sorted by case: **up to date**, **clean update** (no conflict, no question), **needs review** (conflicts, or a question such as the SEO setting), and **skipped** (dirty tree, other branch checked out, incomplete batch). You answer the questions and confirm once. Then it updates the projects **in parallel**, each by the subagent that planned it: a clean update is committed with `[skip ci]` and pushed (a `preprod` project is pushed to `preprod`, then promoted to `main`), so it never deploys. A project that needs review keeps its changes uncommitted for you to review there and ship with `/commit-and-push`. A failed push is reported and the other projects go on.

For each project, only what the starter owns changes (the procedure is `.context/commands/pull-starter-updates.md`):

| Class | Files | What the update does |
| --- | --- | --- |
| Workflow-owned | `.context/commands/`, `agents/`, `scripts/`, `security-rules/`, `stacks/`, `coding-conventions/` (except `security.md`), `ai-workflow-*.md`; `.claude/` and `.opencode/` commands, agents, and hooks; `.githooks/` | Adds, updates, or deletes them, then regenerates every wrapper from its source |
| Merge-only | `.claude/settings.json`, `.gitignore`, `.gitattributes`, `AGENTS.md`, `CLAUDE.md`, `.context/project-settings.md` | Adds what the starter has and the project lacks, never removes local content (a framework-generated block in `AGENTS.md` survives) |
| Retired and starter-only commands | `/update-workflow`, `/propagate-to-all-projects`, `/update-all-projects`, `/update-projects-workflows` (source and wrappers) and its internal procedure `pull-starter-updates.md` | Deletes them: a project neither pulls nor pushes workflow updates |
| Starter-seeded | memory entries and ADRs the starter once shipped and has since dropped | Deletes an untouched copy (and its `MEMORY.md` line); keeps and lists a customized one |
| Project-owned | overview, architecture, tracker, specs, your own ADRs and memory entries, `security.md`, README, changelog, `infra/`, code, and any custom command of yours | Never touched, except the spec renames and the migrations below |

**First update versus later ones.** A project copied from an older starter has no `Starter version:` stamp, and its files often predate the starter's history, so the update cannot know which differences are your customizations. It never guesses a merge base: each differing file becomes a conflict, decided by group with one confirmation. Workflow machinery (commands, agents, hooks, `global.md`, `tdd.md`) defaults to the starter's version; stack convention files and recipes default to yours. You can flip a group or choose per file, and because the working tree must be clean, anything replaced is recoverable from Git. The update then stamps `Starter version:`, so later updates do a real three-way merge against it and only ask about true conflicts. If the project has no `project-settings.md` yet, the plan asks for the target branch (default: the current one) and creates it; fill in `Test command:` and `Typecheck command:` afterwards.

```mermaid
flowchart TD
  start["/update-projects-workflows, per project<br/>clean checkout on the target branch, no incomplete batch"] --> fetch["Clone the starter checkout<br/>at its pushed HEAD"]
  fetch --> classify{"Each workflow-owned file<br/>compared with the starter"}
  classify -- "same" --> skip["Nothing to do"]
  classify -- "unmodified older copy" --> overwrite["Overwrite with the latest version"]
  classify -- "differs" --> base{"Starter version: stamped?"}
  base -- "yes" --> merge{"Three-way merge"}
  merge -- "clean" --> overwrite
  merge -- "conflict" --> ask
  base -- "no: first update" --> ask["Defaults by group, you confirm<br/>machinery: starter, stack conventions: yours<br/>override per group or file"]
  classify -- "removed in the starter" --> remove["Delete if unmodified<br/>otherwise ask"]
  classify -- "only in your project" --> own["Left alone<br/>custom commands stay"]
  start --> seoq["SEO setting not set?<br/>recommend yes, no, or hybrid, you confirm"]
  start --> prdlegacy["Legacy framing/prd.md"]
  prdlegacy --> foldprd["Fold into project-overview.md<br/>delete framing/"]
  foldprd --> plan
  start --> specs["Legacy numeric specs<br/>no active worktree or branch"]
  specs --> rename["Rename to UTC IDs from the first-commit date<br/>specs, design folders, references"]
  overwrite --> plan["Plan shown, you confirm"]
  ask --> plan
  remove --> plan
  rename --> plan
  seoq --> plan
  plan --> apply["Apply, regenerate the .claude and .opencode wrappers<br/>stamp Starter version:"]
  apply --> case{"Clean update?"}
  case -- "yes" --> push["Commit with [skip ci], push<br/>no deploy"]
  case -- "no: needs review" --> review["Uncommitted changes<br/>you review, then /commit-and-push"]
  push --> framing["Report the framing state<br/>Product framing, Testing section, design system still missing for /spec"]
  review --> framing
```

**Spec migration.** Legacy `NNN-slug` specs get a UTC ID from the date of their first commit, kept strictly increasing in numeric order so specs committed together keep their original order. The rename covers the spec file, its design folder, and every reference in the Markdown files the update does not take from the starter, including application resources outside `.context/`. References inside accepted ADRs are retargeted too (only the reference text changes) and the plan lists those files. Specs with an active worktree or `feature/<spec-id>` branch keep their numeric ID until their handoff; a later `/update-projects-workflows` migrates them. Mentions that cite only a spec number (for example "spec 006") are not rewritten, and old IDs remain in Git history.

**Legacy PRD.** A project framed with the earlier `.context/framing/prd.md` has that file folded into `project-overview.md` (Problem into the Overview if missing, perimeter into Scope, success criteria, constraints, reference product), then `framing/` is deleted. You confirm the merged result in the plan.

**Legacy changelog.** A changelog still on version numbers (a Semantic Versioning line, a `## [Unreleased]` section) moves to day sections: the header line is replaced, `[Unreleased]` takes the update's date and each `## [x.y.z] - date` keeps only its date; sections left with the same date merge into one. Entries are unchanged.

**SEO setting.** An older project has no `SEO:` value, so the plan recommends one from what the project shows (`hybrid` when it has public pages and a logged-in area, with a drafted public scope), and you confirm or change it in the plan. An existing value is never overridden.

**After the update.** An older project usually lacks the product framing that `/spec` now requires, so the report lists the framing commands to run next (`/prd` when the overview lacks scope, success criteria or constraints, `/architecture` for the `## Testing` section, `/design-system` for UI projects). Obsolete leftovers outside the workflow's reach, such as the old `security-review-ecc` skill folder, are yours to delete. The update also removes the retired `Merge mode` and `Ship confirmation` settings and renames a legacy `OpenDesign URL:` key to `Design workspace URL:`, preserving its value. Existing pull requests or remote feature branches are not changed automatically; resolve any old pipeline work separately before switching to this local-review workflow. Only clean updates are committed and pushed, by `/update-projects-workflows` after your confirmation.

**Expected effort.** Roughly 10 to 25 minutes of review per repository on a first update for a project with dozens of specs, most of it spent reading the plan and confirming the defaults (an estimate from a dry run, not a measurement). A project that is already stamped and has no legacy specs takes a few minutes.
