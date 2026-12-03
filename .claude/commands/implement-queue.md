---
description: "Autonomously implement several specs one after another in isolated worktrees, each building on the previous, and hand off uncommitted changes with a decision report"
argument-hint: "<spec ID or dropped spec file> <spec ID or dropped spec file> [more] | resume <batch-id>"
allowed-tools:
    - Read
    - Write
    - Edit
    - Bash
    - Glob
    - Grep
    - Agent
---

Argument: `$ARGUMENTS`

Read `.context/commands/implement-queue.md` and follow its instructions exactly, using the above as the `$ARGS` value.
