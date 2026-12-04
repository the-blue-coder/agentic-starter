---
description: "Autonomously implement several specs one after another in isolated worktrees, each building on the previous, and hand off uncommitted changes with a decision report"
argument-hint: "<spec ID or dropped spec file> <spec ID or dropped spec file> [more] | resume <batch-id>"
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, Agent
---

Implement two or more existing feature specs in series and autonomously, in the order given. Each spec is implemented and reviewed by its own subagent in its own worktree, on top of the verified result of the previous spec, so a later spec can depend on an earlier one. The primary agent is the queue orchestrator; at the end it hands the complete reviewed result to the configured local target branch.

**This command is autonomous.** Follow `.context/commands/shared-rules/autonomous-mode.md` for the whole run. For independent specs that can be built simultaneously, use `/implement-swarm`.

This command reuses the batch machinery of `.context/commands/implement-swarm.md` - manifest, per-spec worktrees, review loop, transfer, cleanup, resume - and only differs where stated below. Read both files; when this file is silent, `implement-swarm.md` applies, with "batch" meaning "queue".

Arguments:

- `/implement-queue <spec-id-or-file> <spec-id-or-file> [...]` starts a queue. Require at least two distinct exact spec IDs or validated local spec files/`file:` URIs, resolved per `.context/commands/shared-rules/spec-selector-resolution.md`. **The given order is the execution order** (put a spec after the specs it depends on). If no selectors are supplied, select every eligible `todo` spec in ID order (at least two required) and list them in the final report.
- `/implement-queue resume <batch-id>` resumes the recorded queue, following the resume rules of `implement-swarm.md`.

Read `.context/commands/shared-rules/autonomous-mode.md`, `.context/commands/implement-swarm.md`, and the files listed there before proceeding.

## Differences from `/implement-swarm`

- **Preflight:** as swarm Phase 1, except the runtime does not need concurrent subagents. The manifest lives in the same `.worktrees/.parallel-batches/<batch-id>/` directory with an extra `"mode": "queue"` field and the specs listed in execution order, so `/status`, `/commit-and-push`, and every "incomplete batch" guard treat a queue like any other batch.
- **No upfront worktrees:** create each spec's worktree only when its turn comes, never earlier.
- **Per-spec loop**, in the given order, skipping specs already `passed` or `excluded` on resume:

  1. **Create its worktree** as in swarm Phase 2.
  2. **Seed it with the previous result.** If an earlier spec passed, take the staged binary patch of the most recent passed spec's worktree against `<base-sha>` (it already contains every earlier passed spec), register it as an artifact under `patches/seed-<spec-id>.patch`, apply it to this worktree with Git's three-way application, run `git add -A`, and record the resulting tree (`git write-tree`) in the manifest as this spec's `review_base`. For the first spec, `review_base` is `<base-sha>`'s tree. This is not a commit.
  3. **Implement.** Launch one `implementer` subagent as in swarm Phase 3, also passing `review_base`. It sees the earlier specs' code as existing code and implements only its own spec.
  4. **Review.** Run the reviewer sequence, report registration, fix rounds and five-round cap of swarm Phase 4 for this spec only (an excluded spec never stops the queue: see step 5). Reviewers diff against `review_base` instead of `<base-sha>` so they judge only this spec's changes.
  5. **Failure.** After a spec is excluded (see autonomous mode), continue the queue from the last passed spec's state. If a later spec depends on the excluded one it will most likely be excluded too; record that as its reason.

  Only one spec is worked on at a time; within it, the reviewers run in parallel as in swarm Phase 4. Update the manifest before and after every step.
- **Final integration:** the last passed spec's worktree already holds the complete cumulative result, so no patch integration is needed. Treat it as the integration worktree and run swarm Phase 5 steps 4 to 6 there against `<base-sha>`, with role `integration` and the passed spec IDs as the selected specs.
- **Transfer and cleanup:** identical to swarm Phases 6 and 7, transferring from that final worktree.
- **Report:** deliver the final report of `.context/commands/shared-rules/autonomous-mode.md`, listing specs in the order they ran.

## Rules

- Never run a spec before every earlier spec in the queue is `passed` or `excluded`.
- Never edit the primary target checkout before the final transfer.
