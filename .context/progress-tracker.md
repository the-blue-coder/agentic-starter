# Progress Tracker

Update this file after every meaningful implementation change.

## Current Phase

- Complete

## Current Goal

- Maintain a consistent, agent-agnostic feature workflow in the starter.

## Completed

- Standardized project framing, UI design handoff, and local-target review after isolated per-spec implementation across Claude Code and OpenCode.
- Clarified Symfony domain behavior, repository, and application-service responsibilities.
- Generalized the per-spec design handoff across design tools and local references.
- Separated generic project initialization from architecture selection and documentation.
- Adopted UTC timestamped IDs for new specs while keeping legacy IDs usable and preserving one temporary worktree and branch per spec, with no pull requests.
- Added parallel spec implementation with patch-based integration, a durable recovery manifest, and user-controlled commit/push.
- Made batch implementation autonomous: `/implement-swarm` (renamed from `/parallel-implement`) and the new `/implement-queue` decide open questions themselves, set failed specs aside, and end with a decision report, without ever committing.
- Persisted per-spec UI design briefs and required reviewed visual references or explicit prose-only approval.
- Tightened design-system evidence and contrast rules, and made reference-product PRD framing conditional.
- Applied a strict TDD loop across the workflow with per-stack test technologies chosen at architecture time.

## In Progress

- None yet.

## Next Up

- None yet.

## Open Questions

- None.

## Architecture Decisions

- Structural decisions (architecture, process, tooling, convention) are recorded automatically in `.context/adr/decisions/` - see `.context/adr/README.md`. Do not list them here: that folder is the index.

## Session Notes

- UI design tools (for example, OpenDesign) are separate from the local coding agent, which may be Claude Code, OpenCode, or another tool.
