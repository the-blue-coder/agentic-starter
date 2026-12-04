---
description: "Apply a change to the agentic starter only (D:/Me/Projects/.agentic-starter), then commit and push the starter directly; projects receive it through `/update-projects-workflows`"
argument-hint: "<what to change in the starter, or empty to use the current request>"
allowed-tools:
    - Read
    - Write
    - Edit
    - Glob
    - Grep
    - Bash
---

Argument: `$ARGUMENTS`

Read `.context/commands/update-starter.md` and follow its instructions exactly, using the above as the `$ARGS` value.
