# Every command

| Group | Command | What it does |
| --- | --- | --- |
| Framing | `/init-project` | Sets up shared project context and workflow settings, and settles whether the project is SEO-friendly (`yes`, `no`, or `hybrid`), without choosing a stack |
| | `/prd` | Frames the product once: problem, perimeter, out-of-scope, success criteria |
| | `/architecture` | Chooses and documents the architecture, including the test tools (`## Testing`) and the hosting inputs (domains, DNS, server access), prunes unused stack conventions, or documents an existing codebase |
| | `/setup-stack` | Applies the approved stack-specific setup: scaffold, infra, environment and verification, adapted from the matching stack recipe and the architecture decision; confirms every outward-facing action, never commits, then offers to delete `.context/stacks/` |
| | `/setup-backup` | Sets up the database backup to S3, whatever the engine (PostgreSQL and MySQL/MariaDB out of the box; webhook, dump and upload services, retention, failure email, test) for the stack's architecture mode, then creates the scheduler workflow on n8n through its API (it asks for a temporary n8n API key and an existing backup workflow to copy); strongly recommended when the project has a database (`/spec` and `/status` remind you, it never blocks); run after the first deploy |
| | `/design-system` | UI projects only: locks design tokens, the brand identity (logo, favicon, share image) and a contrast audit into `.context/ui-context.md` |
| Features | `/spec` | Plans a feature after the framing gate and a `git pull`: research, questions, design brief for UI specs, spec file with acceptance criteria and its `ui:` and `seo:` flags |
| | `/dev` | Implements one spec in its own worktree and branch, following the TDD loop, and writes the test map into the spec |
| | `/implement` | Recommended entry point: `/dev` plus every review in a self-correcting loop (max 5 iterations), then the handoff |
| | `/implement-queue` | Autonomous: several specs in series, each on top of the previous verified result, ending with a decision report |
| | `/implement-swarm` | Autonomous: several independent specs in parallel, integrated and reviewed together, ending with a decision report |
| Quick fixes | `/no-reviews` | Quick path without the reviews, for a change too small to review: same limits as the quick path, runs only the touched files' tests; only runs when you invoke it |
| Reviews | `/review-spec-implementation` | Verifies every acceptance criterion, data-model field, and API contract against real code; the only command that marks a spec `done` |
| | `/review-conventions` | Checks changed files against the coding conventions and TDD rules, runs static analysis, and fixes violations |
| | `/review-performance` | Checks the diff for N+1 queries, unbounded lists, request waterfalls, leaks, heavy imports; fixes real costs only |
| | `/review-accessibility` | Checks the diff's UI code against WCAG 2.2 AA (`accessibility.md`, `html.md`): keyboard and focus, accessible names, form errors, live messages, contrast and target size; fixes real barriers, silent when the diff has no UI |
| | `/review-seo` | Flagged work only (`SEO:` `yes` or `hybrid`, and `seo: true` on the spec; public scope only), otherwise neither launched nor mentioned: checks metadata, canonical and robots, crawlable markup and links, status codes, structured data; fixes real defects |
| | `/review-security` | Checks the diff against `security.md` and relevant OWASP rules; always last, and owns the final handoff |
| Project | `/status` | Read-only framing state and per-spec pipeline stage, with next-command suggestions |
| | `/update-projects-workflows` | From the starter only: updates every local project's workflow, settles the SEO setting and migrates legacy specs; one confirmation, then all projects in parallel, one subagent each, pushing clean updates with `[skip ci]` |
| Ship | `/commit-and-push` | Pulls the current branch (`git pull --ff-only`, stopping before the commit when it fails), commits and pushes its reviewed changes, then, when the project has an active GitHub workflow, follows the run until it ends: on a failure the repository can fix, the developer subagent fixes it, the reviews run, and the fix waits uncommitted for your review. Only runs when you invoke it |
| Utilities | `/just-respond` | Answers in text only: no edits, no commands |
| | `/update-starter` | Applies a rule or fix to the starter itself (`D:\Me\Projects\.agentic-starter`), written generically, then commits and pushes the starter directly; never touches or propagates to other projects |
| Infra runbooks | `/scale-deploy` | Scales a live project to a target number of instances per service, both ways (rolling zero-downtime deploy at 2 or more), currently for the `symfony-nextjs-contabo` recipe |
