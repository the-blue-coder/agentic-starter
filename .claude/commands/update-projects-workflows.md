---
description: "From the starter only: update every local project's workflow to the starter's current version, case by case, one subagent per project in parallel, pushing clean updates with [skip ci]"
argument-hint: "<optional project folder names to limit the run>"
allowed-tools:
    - Read
    - Write
    - Edit
    - Bash
    - Glob
    - Grep
    - Agent
disable-model-invocation: true
---

Argument: `$ARGUMENTS`

Read `.context/commands/update-projects-workflows.md` and follow its instructions exactly, using the above as the `$ARGS` value.
