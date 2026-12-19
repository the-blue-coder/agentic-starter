---
description: "Implement a feature from its spec and verify it against the spec automatically (dev + review-spec-implementation loop)"
argument-hint: "<spec ID, name fragment, or dropped spec file>"
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, Agent
---

Implement a feature end-to-end: run the dev workflow (`/dev`) in a subagent, then run the spec verification, then the convention, performance, accessibility and SEO reviews in parallel as reports the developer applies, then the security review last, looping until everything passes or a 5-iteration cap is hit. Mark the spec done and transfer its verified changes to the configured local target branch for the user's review. `/spec` (planning) and `/commit-and-push` stay independent - this command never plans a feature.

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

On iteration 1, launch a subagent (foreground - agent type: `developer`; you need its result before reviewing) with this prompt. On later iterations, resume that same subagent (for example `SendMessage` in Claude Code) with only the `pending_fixes` line below: it already holds `dev.md`, the conventions, the spec and the code, so a fresh one would re-read all of it. Launch a fresh one with the full prompt only when it can no longer be resumed.

> Read `.context/commands/dev.md`. Since you start with a fresh context, first read its Step 1 files yourself, then execute Steps 6 through 10 (load layer-specific context, implement, verify, update CHANGELOG.md, record the test map) for the spec at `<spec file path>`. Do not do Steps 1-5 (spec selection, confirmation, marking in-progress, delegation) - that has already been done.
> In Step 10, run the full `Typecheck command:` and the lint, but not the full `Test command:`: run the "fix outside a cycle" scope of "Run scope per step" in `.context/coding-conventions/tdd.md` instead. The verifier runs the full suites right after you.
> [If `pending_fixes` is not `none`:] The previous review pass found these gaps - fix them specifically, then re-run the Step 8 sanity check: `<pending_fixes>`.
> Report back: files created/modified, any deviations from the spec and why, and any open questions.

### 4b - Spawn the verification subagent

Launch a subagent (foreground - agent type: `spec-verifier`) with this prompt:

> Read `.context/commands/review-spec-implementation.md` and execute Steps 3 through 8 (load context, verify acceptance criteria, data model, API contract, report) for the spec at `<spec file path>`. Do not delegate again. Do NOT do Step 9 (convention review), Step 10 (fix/flag), or Step 11 (security-review hand-off) - the caller handles those. Return the structured report (verdicts + evidence) exactly as specified in Step 8.

### Review order: 4c to 4f in parallel and report-only, then 4g, then 4h

First record a fingerprint of the worktree state, covering tracked and untracked changes: `git -C .worktrees/<spec-id>/ add -A` followed by `git -C .worktrees/<spec-id>/ write-tree`. The developer (4g) and the security reviewer (4h) may edit files after the spec verification ran.

Then launch the convention, performance, accessibility and, when it applies, SEO reviewers together, as background subagents in one message, each in the "Report-only mode" of `.context/commands/shared-rules/reviews.md`: they read the same diff and edit nothing. Once all of their reports are in, the developer applies their findings in one pass (4g): it knows the spec and the code, settles findings that conflict, and is the only writer in the worktree, so no two edits collide. Then launch the security reviewer (4h) alone: it runs last, keeps the right to fix in place, and judges the final code, the developer's fixes included, so no security re-check is needed. Reviewers in report-only mode no longer see each other's fixes; the security review on the final code covers that.

### 4c - Spawn the convention-review subagent

Launch a subagent (agent type: `convention-reviewer`) with this prompt:

> Read `.context/commands/review-conventions.md` and execute Steps 2 through 7 in report-only mode (scope: whatever this spec touches - frontend, backend, or all) for the files changed by this feature. Do NOT do Step 8 (manual check reminder). Report back the findings list.

### 4d - Spawn the performance-review subagent

Launch a subagent (agent type: `performance-reviewer`) with this prompt:

> Read `.context/commands/review-performance.md` and execute Steps 2 through 6 in report-only mode (load performance conventions, collect changed files, applicability check, analyze violations, and report) for the files changed by this feature. Do NOT do Step 7 (manual check reminder). Report back the findings list.

### 4e - Spawn the accessibility-review subagent

Launch a subagent (agent type: `accessibility-reviewer`) with this prompt:

> Read `.context/commands/review-accessibility.md` and execute Steps 2 through 6 in report-only mode (load accessibility conventions, collect changed files, applicability check, analyze violations, and report) for the files changed by this feature. If the review finds nothing applicable it returns "Not applicable" silently: do not list it in the report. Do NOT do Step 7 (manual check reminder). Report back the findings list.

### 4f - Spawn the SEO-review subagent

Only when the spec has `seo: true` (for a legacy spec without the flag: `SEO: no` means false, `yes` means true, `hybrid` is true only when the spec adds or changes a page or area inside `SEO public scope:`). Otherwise skip this step entirely: do not launch the subagent and do not mention SEO in the evaluation, the report, or the final message.

Launch a subagent (agent type: `seo-reviewer`) with this prompt:

> Read `.context/commands/review-seo.md` and execute Steps 2 through 6 in report-only mode (read the SEO setting, collect changed files, applicability check, analyze violations, and report) for the files changed by this feature. If the review finds nothing in scope it returns "Not applicable" silently: do not list it in the report. Do NOT do Step 7 (manual check reminder). Report back the findings list.

### 4g - The developer applies the review findings

When 4c to 4f reported no finding, skip this step. Otherwise resume the dev subagent as in 4a with every finding of 4c to 4f, in one message:

> Apply these review findings in one pass: `<findings lists>`. When two findings conflict (for example a convention and an accessibility finding on the same component), choose the change that satisfies both rules when one exists, otherwise the one the spec and the conventions support, and say why. A finding you judge wrong is not applied: give the reason. Then run the "fix outside a cycle" scope of "Run scope per step" in `.context/coding-conventions/tdd.md` and the static analysis and lint of the layers you changed. Report back each finding as applied or not applied, with the reason for every one not applied.

### 4h - Spawn the security-review subagent

After 4g, launch a subagent (agent type: `security-reviewer`) with this prompt:

> Read `.context/commands/review-security.md` and execute Steps 2 through 6 (load security conventions, collect changed files, analyze and fix violations, and report) for the files changed by this feature. Do NOT do Step 7 (manual check reminder) or Step 8 (local target-branch handoff) - the caller handles those. Report back the summary table.

### 4i - Re-verify the review fixes

Recompute the fingerprint recorded before the reviews. If it is unchanged, skip this step. If it changed, the developer or the security reviewer edited files after the spec verification: run the re-verification described below. Do not re-run the convention, performance, accessibility or SEO reviewers here: the next iteration does that when this verification fails or a finding was not applied without a valid reason.

**Scoped re-verification.** Relaunch the `spec-verifier` subagent as in 4b, scoped as below; its report replaces the 4b report. Give it the list of files changed since the fingerprint: `git diff --name-only <old tree> <new tree>`. Its scope depends on those files:
- **Documentation only.** When only documentation, `.context` files or spec text changed, it confirms that no code, test, config or env file is among them and runs no tests.
- **Otherwise, always:** the full `Typecheck command:` and the lint, the "safety net" test scope of "Run scope per step" in `.context/coding-conventions/tdd.md` for the changed files, every acceptance criterion whose code, tests or test-map entry includes a changed file, and the neutralization check for every selected criterion whose guarding code or test is in a changed file.

Its report states the scope it chose and why: the changed files, and whether the full suite ran.

**Targeted e2e on re-verification.** It re-runs an e2e journey only when one of those changed files is part of that journey: imported, directly or through other modules, by a page, layout, component, hook, route handler, or API code the journey exercises, or a test, fixture, config, or env file the journey uses. When it cannot rule that out, it re-runs the journey. Its report states the outcome for each journey: `e2e re-run` with the result, or `e2e not re-run: no changed file in this journey` followed by the changed files it checked. The first verification in 4b always runs every e2e journey the spec requires.

### 4j - Evaluate the reports

A convention, performance, accessibility or SEO finding remains when the developer did not apply it and its reason does not hold (the finding contradicts the spec or a convention); a security violation remains when the security reviewer could not fix it.

- **If overall verdict is ✅ COMPLETE and no convention, performance, accessibility, SEO, or security violations remain:** go to Step 5.
- **If any criterion/entity/route is ⚠️ or ❌, or convention, performance, accessibility, SEO, or security violations remain:**
  - If `iteration == 5`: go to Step 6 (cap reached).
  - Otherwise: set `pending_fixes` to the concrete list of gaps and violations from every report that ran, increment `iteration`, and go back to 4a.

---

## Step 5 - Finish successfully

- Check off any remaining `- [ ]` criteria in the spec.
- Update `status` to `done`.
- Update `.context/progress-tracker.md`, follow the "Verified feature handoff to the local target branch" section in `.context/commands/dev.md`, and confirm the full reviewed diff is in the primary local target checkout. Remove the temporary worktree and branch only after the handoff checks pass. Tell the user:

> Spec fully verified, conventions clean, and the performance, accessibility and security reviews passed (plus the SEO review when the spec has `seo: true`) after `<iteration>` iteration(s). Its changes are now on the local target branch, uncommitted and unpushed. Review them in VS Code or with `git diff HEAD`; when satisfied, directly invoke `/commit-and-push`. I will not invoke it for you.

Stop.

---

## Step 6 - Cap reached (failure path)

Do NOT mark the spec as done.

Show the user the latest verification, convention-review, performance-review, accessibility-review, SEO-review, and security-review reports in full, then ask, per remaining gap: **Do you want me to fix this now, or log it as an open question in the spec?**
- Fix now → implement inline, then re-run only the relevant subagent to confirm (in its normal mode, not report-only) (the convention-reviewer for a convention violation, the performance-reviewer for a performance violation, the accessibility-reviewer for an accessibility violation, the seo-reviewer for an SEO violation, the security-reviewer for a security violation, the spec-verifier for a specific criterion).
- Log it → add to the spec's **Open Questions** section: `- [ ] [criterion text] - not yet implemented after 5 dev/review iterations`.

Once resolved, update `status` in the spec (`done` only if every criterion ended up ✅ and no convention, performance, accessibility, SEO, or security violation remains; otherwise leave `in-progress` and rely on the logged open questions).

---

## Rules

- Never invent behavior not described in the spec - add open questions instead.
- `/spec` is out of scope for this command - if there are no specs ready to implement, tell the user to run `/spec` and stop.
