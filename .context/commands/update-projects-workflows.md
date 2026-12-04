---
description: "From the starter only: update every local project's workflow to the starter's current version, case by case, one subagent per project in parallel, pushing clean updates with [skip ci]"
argument-hint: "<optional project folder names to limit the run>"
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, Agent
disable-model-invocation: true
---

You bring the agentic workflow of the local projects up to date with this starter. This is the only way a project receives starter updates: a project never pulls them itself. The per-project work is `.context/commands/pull-starter-updates.md`, read from this starter checkout; this command finds the projects, collects one confirmation, then updates them in parallel, each project kept by one subagent from plan to apply.

**Commit and push authorization:** invoking this command and confirming the plan in Step 4 authorizes, for the projects listed as **clean update** in that plan only, one commit and its push, as Step 5 describes. Nothing else is committed or pushed.

## Step 1 - Check preconditions

Stop and report the reason if any of these fails:

- The current checkout is the starter: its `README.md` contains `This agentic starter helps you build`. From a project, stop and tell the user to run `/update-projects-workflows` from the starter checkout.
- The starter has no uncommitted changes, and its `HEAD` is pushed to `origin` (`git log HEAD --not --remotes=origin` is empty): every project is stamped with a starter commit that exists remotely.

## Step 2 - Discover the projects

List every Git repository under the starter's parent folder (up to four levels deep, skipping `.worktrees/`, dependency folders and the starter itself) that has a `.context/ai-workflow-entrypoint.md`. When `$ARGS` names folders, keep only those. For each project, record:

- its path and `origin` URL;
- its branch strategy: **preprod** when it has a `preprod` branch and a `promote-preprod-to-main` command (in `.context/commands/` or `.claude/commands/`), otherwise **main**, and its `Target branch:`;
- whether its working tree is clean, whether it is on its target branch, and whether `.worktrees/.parallel-batches/` holds an incomplete batch.

A dirty tree, another checked-out branch, an incomplete batch or a missing `origin` makes the project **skipped**, with the reason; never stash, reset or switch branches to work around it.

## Step 3 - Plan every project

Plans change nothing, so run them in parallel: one subagent per remaining project (agent type: `general-purpose`), each with its own clone directory named after the project (for example `<scratchpad>/starter-<project>`), both kept for that project's apply in Step 5, each told to read `.context/commands/pull-starter-updates.md` from this starter checkout and run it in **plan mode** on its project path, with this starter checkout as the source, and to return the plan and its questions verbatim.

## Step 4 - Confirm, case by case

Sort every project into one case and show one plan grouped by case:

| Case | When | What Step 5 does |
| --- | --- | --- |
| **Up to date** | The plan has nothing to change | Nothing |
| **Clean update** | Changes, no conflict, no open question | Applies, commits, pushes |
| **Needs review** | At least one conflict, or a question (target branch, SEO setting) | Applies with the user's answers and leaves the changes uncommitted for the user to review in that project |
| **Skipped** | Step 2 or the plan's preconditions failed | Nothing, with the reason |

For each project in **Clean update** and **Needs review**, show its plan summary (files added, updated and deleted per folder, merge-only changes, spec renames, starter-seeded deletions). Ask every question of the **Needs review** projects (the SEO setting with the plan's recommendation, the target branch, each conflict group with its default), then ask: **Update these projects? (yes / no)** and wait. On no, change nothing.

## Step 5 - Update the projects in parallel

A workflow update never deploys (item 3), so the projects run in parallel. Before starting each one, check again that its tree is clean and that the starter's `HEAD` is still the planned commit; otherwise skip it and say why. Handle each project as soon as its subagent reports.

1. **Apply.** Send each project back to its Step 3 subagent, which keeps its plan, its clone and what it learned (a new `general-purpose` subagent, given the plan verbatim, only when it can no longer be resumed): it runs `.context/commands/pull-starter-updates.md` in **apply mode** on the project path, with the confirmed plan and the user's answers, and stages, commits and pushes nothing. If its verification (Step 7 of the procedure) leaves anything failing, treat the project as **Needs review**: leave its changes uncommitted and go on.
2. **Needs review:** stop here for this project; its changes stay uncommitted on its target branch, and the report tells the user to run `git update-index --chmod=+x .githooks/pre-commit` after staging them.
3. **Clean update:** stage every change with `git -C <project> add -A` (the tree was clean before the update), restore the hook's executable bit that Windows checkouts (`core.filemode=false`) drop with `git -C <project> update-index --chmod=+x .githooks/pre-commit`, then commit with `git -C <project> commit -m "update workflow to starter <short sha> [skip ci]"`, with no trailer or AI attribution. `[skip ci]` is a second safety on top of the deploy workflow's ignore list (`global.md` → *Deploy trigger*), for a project whose workflow lacks it. The project's own `pre-commit` hook runs; if it refuses, leave the changes uncommitted, report the hook's message, and go on.
4. **Push**, never `--force`:
	- **main**: `git -C <project> push origin HEAD`.
	- **preprod**: push `preprod`, then run the project's `promote-preprod-to-main` sequence (check out `main`, merge `preprod`, push `main`, check `preprod` back out); a merge that is not a fast-forward gets a message ending in `[skip ci]`.
5. **A failed push** leaves that project's commit unpushed: report the error and go on with the others.

## Step 6 - Report

One line per project: its case and outcome (pushed `<sha>`, left for review, up to date, skipped and why). For **Needs review** projects, end with: review the changes there (VS Code or `git diff HEAD`), then run `/commit-and-push` in that project. List each updated project's framing state when the procedure's report shows commands to run next.
