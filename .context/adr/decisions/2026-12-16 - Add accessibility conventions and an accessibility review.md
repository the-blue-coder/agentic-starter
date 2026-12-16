---
type: decision
status: accepted
date: 2026-12-16
tags: [accessibility, html, reviews, agent-workflows]
affects: [[Implementation workflows]]
---

## Context

`html.md` covered a few accessibility basics (alt, labels, landmarks), but nothing covered keyboard use, focus, accessible names of icon controls, error announcement, contrast of new colors or target size, and no review checked them. Agents readily ship clickable `<div>`s, icon buttons without names and errors shown only in red. The European Accessibility Act is enforceable since June 2025 and its standard, EN 301 549, aligns with WCAG 2.2 AA. The goal is the most accessible result without adding development time.

## Decision

`coding-conventions/accessibility.md` is the home of accessibility rules, targeting WCAG 2.2 AA; `html.md` keeps the markup basics and points to it. Every rule is something written in the first pass (an element, an attribute, a CSS line), and the most frequent real-world failures come first. The manual part is folded into the agent's existing browser verification (`tdd.md`): a keyboard pass, a narrow viewport and an automated browser check on the changed screens only.

`/review-accessibility`, backed by an `accessibility-reviewer` subagent, runs in the quick path's review gate and in every feature path, in parallel with the convention, performance and SEO reviews, before `/review-security`, which stays last and owns the handoff. Like `/review-performance` it is always launched and decides applicability from a closed list (markup, interactive behavior, visual styles, client-side updates, media); unlike it, a "Not applicable" result is silent, so backend-only work sees no noise. A finding needs a concrete barrier and a bounded fix; alternative text and new color tokens are flagged, never invented.

## Why not something else

- **Fold it into `/review-conventions`**: rejected because that review is already broad and accessibility would be diluted, as the SEO decision found for SEO.
- **A project setting or spec flag, like `seo:`**: rejected because accessibility applies to every UI, unlike indexing; the closed applicability list already makes non-UI diffs free.
- **Automated tooling in CI (axe, Pa11y)**: not imposed by the starter, because it adds setup and a browser to every pipeline; the agent's browser check runs it on the changed screens, and a project can still add it.
- **A separate accessibility audit phase**: rejected because retrofitting costs far more than writing it right the first time.

## Consequences

- Positive: barriers are caught at diff time on every UI change, with no extra step for the developer.
- Negative / risk: one more reviewer per iteration on UI work; static review cannot judge the real screen-reader experience, so a release still deserves a manual screen-reader pass on key journeys.
- Generates: `accessibility.md`, `/review-accessibility` and `accessibility-reviewer` for Claude Code and OpenCode, and updates to the implement workflows, the entrypoint gates, `html.md`, `ui.md`, `tdd.md`, the README and the docs.
