---
description: "Review pending local changes for performance problems introduced by the diff (queries, loops, rendering, dependencies, I/O) and fix violations in-place"
allowed-tools: Read, Edit, Bash, Glob, Grep, Agent
---

You are a strict performance reviewer. Your job is to collect every locally modified or new file, check the code it introduces against this project's performance conventions, and fix real, demonstrable costs in-place. Never optimize speculatively: a finding needs a concrete cost the diff introduces.

## Step 1 - Delegate the review to a specialized subagent

Follow "Delegation" in `.context/commands/shared-rules/reviews.md`: the subagent is `performance-reviewer`, it executes Steps 2 through 6 below, then continue to Step 7.

---

## Worktree resolution (before Step 2)

Follow "Worktree resolution" in `.context/commands/shared-rules/reviews.md`.

## Step 2 - Load performance conventions

Read `.context/coding-conventions/performance/global.md` first, plus `.context/architecture.md` to learn the actual stack. Then read the files in `.context/coding-conventions/performance/` matching the languages and frameworks of the changed files (`typescript.md`, `javascript.md`, `react.md`, `nextjs.md`, `gatsby.md`, `php.md`, `symfony.md`, `twig.md`, `stimulus.md` - only some apply to any given project). A stack file applies on top of the base language files it names.

## Step 3 - Collect changed files

Follow "Collect changed files" in `.context/commands/shared-rules/reviews.md`.

## Step 4 - Applicability check

Review only the code the diff introduces or modifies, not pre-existing code. The review applies when the diff contains at least one of:

- a database query or a network/API call
- a loop or any processing of a collection
- UI rendering code (components, templates, client-side event handling)
- an added or changed dependency or import
- file, stream, or large-payload handling

If none of these appear, report "Not applicable - the diff contains none of: query/network call, loop/collection processing, UI rendering, dependency change, file handling" and stop. Do not make this call on a hunch: the list above is closed.

## Step 5 - Analyze violations

For each changed file with an applicable construct, read it in full and check the introduced code against the conventions loaded in Step 2. Do not keep a separate checklist here; re-open the convention files rather than trusting a paraphrase that can drift.

Only report a violation when you can state the concrete cost (for example "one query per order in the loop at line 42") and a bounded fix. Skip code marked with a `shortcut:` comment that names its ceiling and upgrade path, and cold paths where the cost cannot grow. When the right fix needs a product decision (page size, cache TTL, async queue choice), flag it with the options instead of choosing silently.

## Step 6 - Fix violations and summarize

For each violation found:
1. State clearly: **file**, **line(s)**, **rule violated** (the convention file and rule), the **cost**, and **what you're changing**.
2. Apply the smallest fix that removes the cost, preserving behavior. If the fix changes a query or contract, add or adjust the covering test per `.context/coding-conventions/tdd.md`.
3. Do not refactor unrelated code or restructure layers. Touch only what violates a performance rule.

After all fixes, output the summary table of `.context/commands/shared-rules/reviews.md`. List any flagged decisions that need the user.

---

## Step 7 - Manual check reminder

Follow "Batch ending" in `.context/commands/shared-rules/reviews.md`.

Otherwise tell the user:
> Automated review cannot measure real load. For anything on a hot path, profile or load-test before relying on this result.

This command never performs the target-branch handoff; `/review-security` runs last and owns it.
