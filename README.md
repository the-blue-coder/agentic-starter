<em>Designed and maintained by <a href="https://jeanrakotoarison.com" target="_blank" rel="noopener noreferrer">Jean Rakotoarison</a></em>

This agentic starter helps you build complete apps, or take over existing ones, from specs, not prompts, with Claude Code or OpenCode and on any stack.

In more technical terms, it is a harness-agnostic, stack-agnostic Spec-Driven Development (SDD) workflow layer that turns Claude Code or OpenCode into a pipeline: framing (once per project, new or existing), then, for each feature, spec → implementation (dev + reviews) → handoff.

<br>

> **To start a new project, clone this repo. To add the starter workflow to an existing project, copy the starter files into it. Then run:**
>
> ```
> /init-project
> ```
>
> To bring the projects that already use the starter up to date later, run `/update-projects-workflows` from the starter.

# agentic-starter

A stack-agnostic starter for building projects with Claude Code, OpenCode, or another local coding agent, following a **Spec-Driven Development (SDD)** workflow. It ships the agentic tooling layer only - no application code - so it works with whatever backend, frontend, and hosting you choose.

```mermaid
flowchart LR
  init["/init-project<br/>shared setup + SEO decision"] --> prd["/prd<br/>once"]
  prd --> arch["/architecture<br/>choose or document"]
  arch --> setup["/setup-stack<br/>if needed"]
  setup --> backup["/setup-backup<br/>strongly recommended if there is a database"]
  backup --> ui{"User-facing UI?"}
  ui -- no --> spec["/spec<br/>one per feature,<br/>pulls the branch first"]
  ui -- yes --> design["/design-system<br/>once"]
  design --> spec
  spec --> implement["/implement<br/>one spec"]
  spec --> queue["/implement-queue<br/>several specs in series, autonomous"]
  spec --> parallel["/implement-swarm<br/>several specs in parallel, autonomous"]
  implement --> handoff["Manual hand-off<br/>no automatic commit or push"]
  queue --> handoff
  parallel --> handoff
  handoff --> review["User reviews uncommitted changes<br/>on the local target branch"]
  review --> ship["Direct user invocation<br/>/commit-and-push"]
  ship --> push["Commit and push target branch,<br/>follow the GitHub deployment"]
```

## Summary

A complete overview of the starter for readers who want everything in one place. Each part is detailed in the pages listed under Documentation.

### What it is

- **A tooling layer, not an application.** No app code: persistent project context (`.context/`), slash commands, specialized subagents, hooks, and conventions that make a coding agent work spec first.
- **Spec-Driven Development.** Nothing consequent is built without a written spec, and every spec is verified against its acceptance criteria.
- **Tool-agnostic.** The canonical logic lives once in `.context/commands/` and `.context/agents/`; `.context/scripts/sync-wrappers.sh` generates the thin wrappers for Claude Code (`.claude/`) and OpenCode (`.opencode/`). Rules shared by several commands live once in `.context/commands/shared-rules/`.
- **Local and user-controlled Git.** No pull requests. The agent runs `git pull --ff-only` on the current branch, and only that one, before writing a spec or a quick fix, so it starts from the latest code, and before the commit of `/commit-and-push`, so the push is not rejected; before a spec or a quick fix it skips the pull while a spec worktree is active, and it stops to ask you when the pull fails. Verified work lands uncommitted on your local target branch; only your direct `/commit-and-push` commits and pushes.
- **Guided by two layers of rules.** An Absolute Directive (think before coding, simplicity first, surgical changes, goal-directed execution) and stack conventions, enforced by automatic reviews.

### The lifecycle

| Stage | When | What happens |
| --- | --- | --- |
| 1. Install | Once per project | Clone the starter for a new project, or copy its files into an existing one, then run `/init-project` |
| 2. Framing | Once per project | `/init-project` → `/prd` → `/architecture` → `/setup-stack` → `/setup-backup` (strongly recommended for projects with a database) → `/design-system` (UI projects). `/spec` stays blocked until it is complete |
| 3. Features | Every feature | `/spec` (pulls the branch first) → `/implement` (or `/implement-queue` / `/implement-swarm` for several specs). `/implement` chains `/dev` (implementation) and `/review-spec-implementation` (spec verification), each also available alone, then the convention, performance, accessibility and SEO reviews in parallel as report-only findings, which the developer applies in one pass, and security last on the final code, looped up to 5 times until clean with the same developer resumed; the full test suites run once, in the verification. Each spec's worktree runs its own Docker stack when the project has a worktree overlay, so several specs, of one project or several, run at once |
| 4. Quick fixes | Small changes (≤ 3 files, no new feature) | The agent pulls the branch, writes the code directly, then runs `/review-conventions`, `/review-performance`, `/review-accessibility` and `/review-seo` (only on SEO-flagged work) in parallel as report-only findings, applies them itself, and runs `/review-security` last. For a change too small to review, invoke `/no-reviews <change>` yourself: same limits, tests only |
| 5. Handoff | After every verified change | The changes sit uncommitted on the target branch; you review with VS Code or `git diff HEAD`, then invoke `/commit-and-push`, which also follows the GitHub deployment and, when it fails, has the developer fix it, runs the reviews and leaves the fix uncommitted for you to review |
| 6. Inspect | Any time | `/status` shows the framing state and every spec's pipeline stage, read-only; `/just-respond` answers a question in text only, without touching anything |
| 7. Scale | Once the project is live | `/scale-deploy` sets how many instances each service runs, up to rolling zero-downtime deploys, or back to a single one (currently for the `symfony-nextjs-contabo` recipe) |
| 8. Keep current | When the starter evolves | `/update-starter` applies a rule or fix to the starter, from any project; `/update-projects-workflows`, run from the starter, updates every project's workflow files in parallel, one subagent per project, pushing clean updates with `[skip ci]` |

## Documentation

| Page | What it covers |
| --- | --- |
| [Getting started](docs/getting-started.md) | Starting a project, and updating projects from the starter with `/update-projects-workflows` |
| [Every command](docs/commands.md) | All slash commands, grouped by purpose |
| [AI development workflow](docs/workflow.md) | Framing, features and quick fixes, the per-spec cycle and its isolation, one local stack per worktree and fast backend tests, design references, the review pipeline, TDD, autonomous batches |
| [What's included](docs/whats-included.md) | Every folder the starter ships, what lives in `.context/`, the guardrails, the committed OWASP rules |

---

<p align="center"><strong>Authored by <a href="https://jeanrakotoarison.com" target="_blank" rel="noopener noreferrer">Jean Rakotoarison</a></strong></p>
