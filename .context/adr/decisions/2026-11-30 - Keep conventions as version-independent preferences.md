---
type: decision
status: proposed
date: 2026-11-30
tags: [conventions, tooling, versions]
---

## Context

Frameworks keep releasing, and some conventions and recipes were tied to one version or carried facts of the project they came from. The starter serves projects on different versions, and the conventions are mostly preferences about structure and style.

## Decision

Conventions state version-independent preferences, stack recipes pin no version, and projects themselves keep lockfiles and explicit image tags.

## Why not something else

- **A weekly GitHub Action that reads releases and opens a pull request**: built and then rejected by the owner as far too much machinery for a few rules a year, which capable agents can check when installing or upgrading.
- **Version tags on each rule**: rejected with the updater, since preferences rarely depend on a version.
- **Updating conventions during `/setup-stack`**: rejected because it only runs on new projects.

## Consequences

- Positive: nothing to run, maintain or review on a schedule.
- Negative / risk: nobody is told about a new release; an agent only learns of it when it checks the official documentation of the installed version.
