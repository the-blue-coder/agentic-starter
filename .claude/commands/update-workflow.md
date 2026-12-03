---
description: "Update an existing project's workflow files (.context, .claude, .opencode, git hooks) to the latest starter version and migrate legacy numeric specs to UTC spec IDs"
argument-hint: "<optional starter git URL or local path>"
allowed-tools:
    - Read
    - Write
    - Edit
    - Bash
    - Glob
    - Grep
---

Argument: `$ARGUMENTS`

Read `.context/commands/update-workflow.md` and follow its instructions exactly, using the above as the `$ARGS` value.
