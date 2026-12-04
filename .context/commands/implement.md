---
description: "Implement a feature from its spec and verify it against the spec automatically (dev + review-spec-implementation loop)"
argument-hint: "<spec ID, name fragment, or dropped spec file>"
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, Agent
---

Implement a feature end-to-end: run the dev workflow (`/dev`) in a subagent, then run spec, convention, performance, SEO, and security reviews against the result, looping until everything passes or a 5-iteration cap is hit. Mark the spec done and transfer its verified changes to the configured local target branch for the user's review. `/spec` (planning) and `/commit-and-push` stay independent - this command never plans a feature.

Spec to work on (optional - skip to show the menu): `$ARGS`

---

## Step 1 - Load project context and pick the spec (silent context load, interactive spec pick)

Read:
- `.context/ai-workflow-entrypoint.md`
- `.context/project-overview.md`
- `.context/architecture.md`
- `.context/commands/shared-rules/spec-selector-resolution.md`

Before `/implement`, inspect `.worktrees/.parallel-batches/`. If an incomplete manifest exists, stop and require `resume <batch-id>` on the command that started it (`/implement-swarm` or `/implement-queue`).

Find the specs as in `/dev` Step 2, including its "No specs to implement" stop.

If `$ARGS` is provided, resolve it using `.context/commands/shared-rules/spec-selector-resolution.md`, then jump to Step 2.

Otherwise, display the menu (In progress / Todo sections, same format as `/dev`), ask **Which feature do you want to implement? (enter a menu number, spec ID/name, or provide a local spec file)**, and wait for the answer.

---

## Step 2 - Show the spec summary and confirm

Read the chosen spec file. Display title, goal, acceptance criteria checklist, and scope (Frontend / Backend / Full-stack).

If the spec has `ui: true`, confirm now that its Design Reference points to `.context/feature-specs/design/<spec-id>/` and that the folder meets the design-reference rules of `.context/ai-workflow-entrypoint.md` (an inspectable reviewed visual reference, or the prose-only approval of `/spec` Phase 5 in **Open Questions**). With a prose-only approval, `/dev` preserves it and implements from the prose design description.

Ask: **Ready to start? (yes / no)** and wait for confirmation.

---

## Step 3 - Mark in progress

Mark the spec and its progress-tracker entry in progress as in `/dev` Step 4.

---

## Step 4 - Dev/review loop (max 5 iterations)

Set `iteration = 1` and `pending_fixes = none`.

### 4a - Spawn the dev subagent

Launch a subagent (foreground - you need its result before reviewing) with this prompt:

> Read `.context/commands/dev.md`. Since you start with a fresh context, first read its Step 1 files yourself, then execute Steps 6 through 10 (load layer-specific context, implement, verify, update CHANGELOG.md, record the test map) for the spec at `<spec file path>`. Do not do Steps 1-5 (spec selection, confirmation, marking in-progress, delegation) - that has already been done.
> In Step 10, run the full `Typecheck command:` and the lint, but not the full `Test command:`. Run only the tests related to your changes instead: the test files of the modules you created or changed, and the tests that import them. The verifier runs the full suites right after you.
> [If `pending_fixes` is not `none`:] The previous review pass found these gaps - fix them specifically, then re-run the Step 8 sanity check: `<pending_fixes>`.
> Report back: files created/modified, any deviations from the spec and why, and any open questions.

### 4b - Spawn the verification subagent

Launch a subagent (foreground - agent type: `spec-verifier`) with this prompt:

> Read `.context/commands/review-spec-implementation.md` and execute Steps 3 through 8 (load context, verify acceptance criteria, data model, API contract, report) for the spec at `<spec file path>`. Do not delegate again. Do NOT do Step 9 (convention review), Step 10 (fix/flag), or Step 11 (security-review hand-off) - the caller handles those. Return the structured report (verdicts + evidence) exactly as specified in Step 8.

### Reviews 4c to 4f run in parallel

First record a fingerprint of the worktree state, covering tracked and untracked changes: `git -C .worktrees/<spec-id>/ add -A` followed by `git -C .worktrees/<spec-id>/ write-tree`. The reviewers fix in place, so they may edit files after the spec verification ran.

Then launch the convention, performance, security and, when it applies, SEO reviewers together, as background subagents in one message. Wait for all of their reports before 4g. Add these rules to each reviewer's prompt:
- **Own domain only.** Fix only violations in your own domain.
- **Re-read before editing.** Another reviewer may be editing the same worktree, so re-read a file right before you edit it.
- **No full suites.** Never run the full `Test command:`. After your fixes, run only the static analysis and lint for the layers you changed, plus the tests related to the files you changed.
- **Nothing changed, nothing run.** A reviewer that changes nothing runs no tests.

### 4c - Spawn the convention-review subagent

Launch a subagent (agent type: `convention-reviewer`) with this prompt:

> Read `.context/commands/review-changes.md` and follow its instructions (scope: whatever this spec touches - frontend, backend, or all) to check and fix convention violations in the files changed by this feature. Report back the summary table.

### 4d - Spawn the performance-review subagent

Launch a subagent (agent type: `performance-reviewer`) with this prompt:

> Read `.context/commands/review-performance.md` and execute Steps 1 through 6 (load performance conventions, collect changed files, applicability check, analyze and fix violations, and report) for the files changed by this feature. Do NOT do Step 7 (manual check reminder). Report back the summary table.

### 4e - Spawn the SEO-review subagent

Only when the spec has `seo: true` (for a legacy spec without the flag: `SEO: no` means false, `yes` means true, `hybrid` is true only when the spec adds or changes a page or area inside `SEO public scope:`). Otherwise skip this step entirely: do not launch the subagent and do not mention SEO in the evaluation, the report, or the final message.

Launch a subagent (agent type: `seo-reviewer`) with this prompt:

> Read `.context/commands/review-seo.md` and execute Steps 1 through 6 (read the SEO setting, collect changed files, applicability check, analyze and fix violations, and report) for the files changed by this feature. If the review finds nothing in scope it returns "Not applicable" silently: do not list it in the report. Do NOT do Step 7 (manual check reminder). Report back the summary table.

### 4f - Spawn the security-review subagent

Launch a subagent (agent type: `security-reviewer`) with this prompt:

> Read `.context/commands/review-security.md` and execute Steps 1 through 6 (load security conventions, collect changed files, analyze and fix violations, and report) for the files changed by this feature. Do NOT do Step 7 (manual check reminder) or Step 8 (local target-branch handoff) - the caller handles those. Report back the summary table.

### 4g - Re-verify the reviewers' edits

Recompute the fingerprint recorded before the reviews. If it is unchanged, skip this step. If it changed, the reviewers edited files after the spec verification: run the security re-check, then the re-verification, both described below. Do not re-run the convention, performance or SEO reviewers here: the next iteration does that when this verification fails.

**Security re-check.** The security reviewer ran alongside the others, so it never saw their fixes, yet security must judge the final code. When the convention, performance or SEO reviewer reports a fix, relaunch the `security-reviewer` subagent as in 4f, limited to the files those reviewers changed: the files of their summary tables, or every file of `git diff --name-only <old tree> <new tree>` when a change cannot be attributed. Its report replaces the 4f report. When only the security reviewer changed files, skip this re-check.

Then record the new fingerprint: the re-verification below covers the edits of every reviewer, this re-check included.

**Scoped re-verification.** Relaunch the `spec-verifier` subagent as in 4b, scoped as below; its report replaces the 4b report. Give it the list of files the reviewers changed: `git diff --name-only <old tree> <new tree>`. Its scope depends on those files:
- **Documentation only.** When only documentation, `.context` files or spec text changed, it confirms that no code, test, config or env file is among them and runs no tests.
- **Otherwise, always:** the full `Typecheck command:` and the lint, the tests related to the changed files (their own test files and the tests that import them), every acceptance criterion whose code, tests or test-map entry includes a changed file, and the neutralization check for every selected criterion whose guarding code or test is in a changed file.
- **Full `Test command:` only when a changed file is shared.** That means a config or env file, a migration, a module imported across many features (shared libraries, base classes, framework wiring), or any file whose consumers it cannot list with confidence. When in doubt, it runs the full suite.

Its report states the scope it chose and why: the changed files, and whether the full suite ran.

**Targeted e2e on re-verification.** It re-runs an e2e journey only when one of those changed files is part of that journey: imported, directly or through other modules, by a page, layout, component, hook, route handler, or API code the journey exercises, or a test, fixture, config, or env file the journey uses. When it cannot rule that out, it re-runs the journey. Its report states the outcome for each journey: `e2e re-run` with the result, or `e2e not re-run: no changed file in this journey` followed by the changed files it checked. The first verification in 4b always runs every e2e journey the spec requires.

### 4h - Evaluate the reports

- **If overall verdict is ✅ COMPLETE and no convention, performance, SEO, or security violations remain:** go to Step 5.
- **If any criterion/entity/route is ⚠️ or ❌, or convention, performance, SEO, or security violations remain:**
  - If `iteration == 5`: go to Step 6 (cap reached).
  - Otherwise: set `pending_fixes` to the concrete list of gaps and violations from every report that ran, increment `iteration`, and go back to 4a.

---

## Step 5 - Finish successfully

- Check off any remaining `- [ ]` criteria in the spec.
- Update `status` to `done`.
- Update `.context/progress-tracker.md`, follow the "Verified feature handoff to the local target branch" section in `.context/commands/dev.md`, and confirm the full reviewed diff is in the primary local target checkout. Remove the temporary worktree and branch only after the handoff checks pass. Tell the user:

> Spec fully verified, conventions clean, and the performance and security reviews passed (plus the SEO review when the spec has `seo: true`) after `<iteration>` iteration(s). Its changes are now on the local target branch, uncommitted and unpushed. Review them in VS Code or with `git diff HEAD`; when satisfied, directly invoke `/commit-and-push`. I will not invoke it for you.

Stop.

---

## Step 6 - Cap reached (failure path)

Do NOT mark the spec as done.

Show the user the latest verification, convention-review, performance-review, SEO-review, and security-review reports in full, then ask, per remaining gap: **Do you want me to fix this now, or log it as an open question in the spec?**
- Fix now → implement inline, then re-run only the relevant subagent to confirm (the convention-reviewer for a convention violation, the performance-reviewer for a performance violation, the seo-reviewer for an SEO violation, the security-reviewer for a security violation, the spec-verifier for a specific criterion).
- Log it → add to the spec's **Open Questions** section: `- [ ] [criterion text] - not yet implemented after 5 dev/review iterations`.

Once resolved, update `status` in the spec (`done` only if every criterion ended up ✅ and no convention, performance, SEO, or security violation remains; otherwise leave `in-progress` and rely on the logged open questions).

---

## Rules

- Never invent behavior not described in the spec - add open questions instead.
- `/spec` is out of scope for this command - if there are no specs ready to implement, tell the user to run `/spec` and stop.
