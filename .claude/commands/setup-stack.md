---
description: "Apply the approved stack-specific setup (scaffold, infra, environment) from the architecture decision and the matching stack recipe"
argument-hint: "<optional context>"
allowed-tools:
    - Read
    - Write
    - Edit
    - Glob
    - Grep
    - Bash
    - WebSearch
    - WebFetch
---

Argument: `$ARGUMENTS`

Read `.context/commands/setup-stack.md` and follow its instructions exactly, using the above as the `$ARGS` value.
