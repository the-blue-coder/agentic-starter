---
description: "Commit reviewed local changes, push the current branch to origin, and follow the GitHub deployment, preparing a reviewed fix when it fails"
argument-hint: "<optional spec ID>"
allowed-tools:
    - Read
    - Bash
    - Agent
disable-model-invocation: true
---

Argument: `$ARGUMENTS`

Read `.context/commands/commit-and-push.md` and follow its instructions exactly, using the above as the `$ARGS` value.
