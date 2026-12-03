---
description: "Scale a live project to a target number of instances per service, both ways - from 1 to rolling zero-downtime deploy behind nginx, more or fewer instances, or back to a single instance"
argument-hint: "<target instances per service>"
allowed-tools:
    - Read
    - Write
    - Edit
    - Glob
    - Grep
    - Bash
---

Argument: `$ARGUMENTS`

Read `.context/commands/scale-deploy.md` and follow its instructions exactly, using the above as the `$ARGS` value.
