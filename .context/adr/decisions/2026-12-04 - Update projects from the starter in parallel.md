---
type: decision
status: accepted
date: 2026-12-04
tags: [workflow, tooling, specs, migration, deploy]
affects: [[Implementation workflows]]
supersedes: [[2026-12-03 - Update projects from the starter]]
---

## Context

Projects copy the starter's workflow files and then drift from it: commands, subagents, hooks, and conventions evolve. Updating each project by hand from inside it (the former `/update-workflow`) meant opening every project after every starter change, and the separate `/propagate-to-all-projects` copied raw changes into every repository, bypassing the merge rules below. The projects deploy to one Contabo server, which cannot take two deploys at once, but a workflow update only touches paths their deploy workflow ignores, so waiting for deploys between projects bought nothing. Two earlier decisions also left projects half-migrated: spec IDs moved from `<number>-<slug>` to `yyyy_mm_dd_hh_ii_ss-spec-title`, and [[2026-09-27 - Use timestamped feature spec identifiers]] explicitly declined to rename historical specs, so older projects mix both formats indefinitely.

## Decision

Projects never pull starter updates. `/update-projects-workflows`, run only from the committed and pushed starter checkout, finds the local projects, plans each one in parallel with the internal procedure `.context/commands/pull-starter-updates.md` (no command, no wrapper; a project session asked to update refuses and points to the starter), shows one plan sorted by case (up to date, clean update, needs review, skipped) and asks once. It then updates the projects in parallel, each by the subagent that planned it, so the apply keeps the plan, the clone and the context: a clean update is committed with `[skip ci]` and pushed (`preprod` projects push `preprod`, then promote to `main`), so it never deploys, even in a project whose deploy workflow lacks the ignore list; a project with conflicts or questions keeps its changes uncommitted for the user to review and ship with `/commit-and-push`; a failed push is reported and the other projects go on.

For each project, the procedure updates only workflow-owned paths: `.context/` commands, scripts, stacks, conventions (not `security.md`) and workflow docs, the `.claude/` and `.opencode/` commands, agents and hooks, `.githooks/`, and the root agent files. Project-owned files are never touched. Each file is classified by comparing it with the starter's history: an unmodified older copy is overwritten, a customized file is three-way merged against `Starter version:` (the last applied starter commit, stamped by the update), and files the starter deleted are removed only when unmodified. Without that stamp a base is never guessed, so a project's first update treats its differing files as conflicts, decided by group with the user's confirmation: starter version for workflow machinery (commands, agents, hooks, `global.md`, `tdd.md`), the project's own version for stack conventions and recipes. Project-only files, such as custom commands, are left alone. Settings, hook entries, `.gitignore`, `.gitattributes`, `AGENTS.md`, and `CLAUDE.md` are merged additively.

The same run migrates legacy numeric specs to UTC IDs, using the date of each spec file's first commit made strictly increasing in numeric order, and rewrites references to them in project-owned Markdown. Specs with an active worktree or feature branch are skipped until their handoff. This relaxes the "do not rename historical specs" clause of the superseded timestamp decision, but only as an explicit step the user confirms; unmigrated legacy IDs stay supported. The whole plan is confirmed before anything changes.

## Why not something else

- **Keep `/update-workflow` inside each project**: rejected because every starter change then needs a session per project, and projects drift when one is forgotten.
- **Copy raw changes into every project (`/propagate-to-all-projects`)**: rejected because it bypasses the history-based classification and merges, so it overwrites customizations and diverges from the update procedure.
- **Update the projects one at a time, waiting for each deploy**: rejected because a workflow-only commit never deploys (ignore list plus `[skip ci]`), so the wait only made the run longer.
- **Rely on the deploy workflow's ignore list alone**: rejected because a project whose workflow lacks it would redeploy; `[skip ci]` is the second safety.
- **A fresh subagent to apply each plan**: rejected because it must be re-briefed with the plan and loses what the planning subagent learned about the project.
- **Commit every project, conflicts included, after one confirmation**: rejected because a conflict resolved from a plan summary deserves a look at the actual diff before it ships.
- **Re-copy the starter files over the project**: rejected because it overwrites local customizations without warning.
- **Always take the starter's version, or always keep the local one**: rejected because the first loses customizations and the second leaves the project stale.
- **Guess a merge base from the most similar historical version**: rejected after a dry run on a real older project, where copies predated the starter's history and similarity was too low to trust a merge.
- **One question per conflicting file**: rejected because a first update of an older project conflicts on most workflow files.
- **A separate command only for spec renumbering**: rejected because workflow files and spec IDs change together, and the workflow also evolves for reasons other than numbering.
- **Rename specs with a fresh timestamp from the migration day**: rejected because it destroys the chronological order that first-commit dates preserve.
- **Rename specs with active worktrees too**: rejected because it would break their `feature/<spec-id>` branch and worktree.

## Consequences

- Positive: one command after a starter change updates every project, with a reviewable plan, no silent overwrites, no deploy, and a run as long as the slowest project; legacy and new spec IDs stop coexisting.
- Negative / risk: bare-number mentions of a spec ("spec 006") are not rewritten; old IDs remain in Git history and past references outside the repository; conflict resolution on customized files still needs the user; clean updates ship after reading the plan, not each project's diff; parallel subagents spend their tokens in one burst.
- Generates: the `update-projects-workflows` command with its wrappers, the internal `pull-starter-updates.md` procedure (replacing the `update-workflow` command), `Starter source:` and `Starter version:` keys in `.context/project-settings.md`, and the removal of the user-level `/propagate-to-all-projects`.
