# AI Workflow Rules

> Context loading order and file index: `.context/ai-workflow-entrypoint.md`.

## Approach

Build incrementally against the specs defined in `.context/`. Never infer or invent behavior not described there. When in doubt, resolve ambiguity in the relevant context file before writing code.

**Commit and push gate:** defined once at the top of `.context/ai-workflow-entrypoint.md`.

## Response Language

- When a project command or skill is invoked, write all user-facing workflow output in English, including progress updates, questions, confirmations, review summaries, and the final handoff. This applies even when the user writes in French.
- When no project command or skill is invoked, reply in the language the user is using; for a French message, respond in French.
- In a French reply, a change that goes to Git is "commité et pushé", never "publié", which does not say whether it is only pushed or already online. ❌ "Je publie la modification" ✅ "Je commit puis push la modification"
- This rule governs conversation output only. Code, comments, and committed file contents remain in English.

---

## Asking the User

- **Every question that waits for a user decision goes through the agent's interactive question tool when it has one** (for example `AskUserQuestion` in Claude Code): a choice between options, a missing input with likely answers, a confirmation before an outward-facing action (server, DNS, dashboard, publish). A question buried in a reply is easy to miss and gets answered without the options in view.
- Each question gives concrete options with the recommended one first, and reads on its own: name what is being decided and what was found, since the reply around it may not be on screen.
- Free text only when the agent has no interactive tool, or for a value that cannot be offered as options (a key to paste, a URL, an ID); ask for it in the same tool when it allows free input.
- ❌ "Next: the first deploy. Will the DNS record be proxied?" at the end of a summary. ✅ One interactive question: "Will the DNS record of `<domain>` be proxied?" with options "DNS only (recommended)" and "Proxied", each with its consequence.

---

## Scoping Rules

- Work on one feature unit at a time, except when `/implement-queue` (in series) or `/implement-swarm` (in parallel) explicitly coordinates a batch of specs; each spec still has its own worktree and review, and only the orchestrator hands the result to the target branch. Both run autonomously under `.context/commands/shared-rules/autonomous-mode.md` and never commit or push.
- Small, verifiable increments over large speculative changes.
- Never combine unrelated system boundaries in a single step.

**Split a step if it touches:**

- UI changes AND background/async logic simultaneously
- Multiple unrelated API routes
- Behavior not defined in the context files

If a change cannot be verified end-to-end quickly, the scope is too broad - split it.

---

## Testing Approach

> ## ⛔ TDD IS MANDATORY FOR BUSINESS LOGIC AND BUG FIXES - NO EXCEPTIONS
>
> Follow `.context/coding-conventions/tdd.md`: its scope, the red-green-refactor loop one acceptance criterion at a time, the test levels, and the spec's test map all live there. Skipping the loop for business logic is a process violation, not a shortcut.

---

## Handling Missing Requirements

- Do not invent product behavior.
- If ambiguous, resolve it in the relevant `.context/` file first.
- If missing, add it as an open question in `progress-tracker.md` before continuing.

---

## Protected Files

Do not modify unless explicitly instructed. The exact paths depend on the chosen stack (see `.context/architecture.md`) - typically:

- UI primitive/design-system components (edit only to match the design system)
- The auth guard / middleware
- The shared API client / fetch wrapper

---

## Keeping Docs in Sync

Update the relevant `.context/` file whenever implementation changes:

- System architecture, structure, or invariants → `architecture.md`
- Infrastructure, env vars, deploy config → `infra.md`
- Feature scope or status → `progress-tracker.md`
- Design tokens, layout, UI decisions → `ui-context.md`

---

## Recording Decisions and Feedback

Both are automatic, never a command, and written in the moment, not "later" - a correction not written down within the same unit of work is one you'll fail to apply next session. Never write either as inline prose in another file.

- **A structural decision** (architecture, process, tooling, convention), especially one with rejected alternatives → an ADR in `.context/adr/decisions/`, following `.context/adr/README.md`.
- **A user correction, a confirmed non-obvious approach, an ongoing project fact, or an external reference** → a memory entry in `.context/memory/`, following `.context/memory/README.md`.

---

## Before Moving to the Next Unit

1. The current unit works end-to-end within its defined scope.
2. No invariant defined in `architecture.md` was violated.
3. `progress-tracker.md` reflects the completed work.
4. This stack's build/typecheck and test commands pass (see `.context/infra.md` for the actual commands).
5. `.env.example` is up to date if any env var was added.
6. `CHANGELOG.md` is updated (including for any change to `README.md`).
7. Any correction or validated approach the user gave during this unit is written to `.context/memory/` (see Recording Feedback above) - don't let it live only in chat history.
