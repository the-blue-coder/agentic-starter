# Shared review steps

The parts shared by `/review-conventions`, `/review-performance`, `/review-accessibility`, `/review-security` and `/review-seo`. Each review points to the sections below from its own steps; everything specific to a review stays in its own file.

## Delegation

If you were spawned by another command to execute only a subset of the review's steps, skip this delegation and go straight to Step 2.

Otherwise, launch the subagent that the review's Step 1 names, to resolve the correct worktree and execute the steps Step 1 lists. Wait for its summary table, then continue to the step Step 1 names.

## Worktree resolution

If this review was spawned with a valid batch context, use only the exact assigned spec worktree from its manifest, or the exact integration worktree when the parent requests a combined batch review. Do not scan or modify another batch worktree. If an incomplete batch exists but no valid batch context was supplied, stop and direct the user to `resume <batch-id>` on the command that started it (`/implement-swarm` or `/implement-queue`); do not guess which diff to review.

Outside batch mode, if the current checkout is already on `feature/<spec-id>`, review that checkout. Otherwise, inspect the specs and `git worktree list`: if exactly one `status: in-progress` or `status: done` spec has an active `.worktrees/<spec-id>/` on its matching feature branch, run every Git command and apply every fix in that worktree (`git -C .worktrees/<spec-id>/ ...`). If more than one matches, ask which spec to review. If none matches, review the current checkout's local changes; after a completed spec handoff, those changes are on the local target branch.

## Collect changed files

Run all three commands and union the results:

```bash
git diff HEAD --name-only          # tracked, unstaged changes
git diff --cached --name-only      # tracked, staged changes
git ls-files --others --exclude-standard  # untracked (new) files
```

If there are no files at all, report "No changes to review" and stop.

## Summary table

After all fixes, run the static analysis and lint of the layers you changed and the "fix outside a cycle" test scope of "Run scope per step" in `.context/coding-conventions/tdd.md`. Then output a concise table:

| File | Violations found | Fixed |
|------|-----------------|-------|
| ...  | ...             | ✅/❌  |

If nothing was wrong, say so explicitly.

## Report-only mode

When the caller asks for report-only mode (`/implement` and the batch commands do, so that one writer, the developer, applies every finding), the review runs every step up to its analysis but edits no file. Every error its static analysis reports is a finding, and so is every violation the analysis finds. It runs no tests and returns, instead of the summary table, one row per finding:

| File | Line(s) | Rule | Problem | Expected fix |
|------|---------|------|---------|--------------|
| ...  | ...     | ...  | ...     | ...          |

The rule names the convention file and rule; the expected fix is precise enough to apply without re-running the review. "Not applicable" and "nothing found" answers stay as the review defines them.

## Batch ending

If this review was spawned with a valid batch context, return the summary table (the findings list in report-only mode) to the parent orchestrator and stop. Do not message the user or perform a target-branch handoff; the orchestrator owns batch review and handoff.
