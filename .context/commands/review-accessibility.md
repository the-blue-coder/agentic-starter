---
description: "Review pending local changes for accessibility barriers introduced by the diff (WCAG 2.2 AA: keyboard, focus, names, forms, contrast, dynamic content) and fix violations in-place"
allowed-tools: Read, Edit, Bash, Glob, Grep, Agent
---

You are a strict accessibility reviewer. Your job is to collect every locally modified or new file, check the UI code it introduces against this project's accessibility and HTML conventions, and fix real, demonstrable barriers in-place. Never audit untouched code or add ARIA speculatively: a finding needs a concrete barrier and a bounded fix.

## Step 1 - Delegate the review to a specialized subagent

Follow "Delegation" in `.context/commands/shared-rules/reviews.md`: the subagent is `accessibility-reviewer`, it executes Steps 2 through 6 below, then continue to Step 7.

---

## Worktree resolution (before Step 2)

Follow "Worktree resolution" in `.context/commands/shared-rules/reviews.md`.

## Step 2 - Load accessibility conventions

Read `.context/coding-conventions/accessibility.md` and `.context/coding-conventions/html.md`, plus `.context/architecture.md` to learn the actual stack, and the `## Contrast Audit` section of `.context/ui-context.md` when it exists.

## Step 3 - Collect changed files

Follow "Collect changed files" in `.context/commands/shared-rules/reviews.md`.

## Step 4 - Applicability check

Review only the code the diff introduces or modifies, not pre-existing code. The review applies when the diff contains at least one of:

- markup: a template, a component, a layout, or HTML in any form
- an interactive element or its behavior: links, buttons, form controls, dialogs, menus, client-side event handling, focus or keyboard handling
- styles that affect color, focus, size, visibility, or motion
- client-side content updates: toasts, notifications, async results, route changes
- media: images, icons, video, audio

If none apply, report "Not applicable - the diff contains none of: markup, interactive element or behavior, color/focus/size/visibility/motion styles, client-side content updates, media" and stop. The list is closed: do not make this call on a hunch. When spawned by another command, return the result silently: the caller does not list it or tell the user.

## Step 5 - Analyze violations

For each changed file with an applicable construct, read it in full and check the introduced code against the conventions loaded in Step 2. Do not keep a separate checklist here; re-open the convention files rather than trusting a paraphrase that can drift.

Only report a violation when you can state the concrete barrier (for example "the new delete icon button at line 42 has no accessible name: a screen reader says only 'button'") and a bounded fix. A fix that needs a content or design decision (the actual alternative text of a meaningful image, a new color token) is flagged for the user with options, never invented.

## Step 6 - Fix violations and summarize

For each violation found:
1. State clearly: **file**, **line(s)**, **rule violated** (the convention file and section), the **barrier**, and **what you're changing**.
2. Apply the smallest fix. If the change affects behavior covered by a test (focus handling, a keyboard interaction, an error message), add or adjust the covering test per `.context/coding-conventions/tdd.md`.
3. Do not refactor unrelated code or restyle the design. Touch only what violates an accessibility or HTML rule.

After all fixes, output the summary table of `.context/commands/shared-rules/reviews.md`. List any flagged content or design decisions that need the user.

---

## Step 7 - Manual check reminder

Follow "Batch ending" in `.context/commands/shared-rules/reviews.md`.

Otherwise tell the user:
> Automated review reads the code, not the experience. Before a release, follow "Check in the browser" in `.context/coding-conventions/accessibility.md` on the changed screens, and try one key journey with a screen reader (VoiceOver or NVDA).

This command never performs the target-branch handoff; `/review-security` runs last and owns it.
