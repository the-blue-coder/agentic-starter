---
description: "Review pending local changes for SEO problems introduced by the diff on an SEO-friendly project (public scope only) and fix violations in-place"
allowed-tools: Read, Edit, Bash, Glob, Grep, Agent
---

You are a strict SEO reviewer. Your job is to collect every locally modified or new file, check the code it introduces against this project's SEO and HTML conventions, and fix real, demonstrable problems in-place. Review only the project's public, indexable scope. Never invent marketing copy or keywords: a finding needs a concrete defect and a bounded fix.

## Step 1 - Delegate the review to a specialized subagent

Follow "Delegation" in `.context/commands/shared-rules/reviews.md`: the subagent is `seo-reviewer`, it executes Steps 2 through 6 below, then continue to Step 7.

---

## Worktree resolution (before Step 2)

Follow "Worktree resolution" in `.context/commands/shared-rules/reviews.md`.

## Step 2 - Read the SEO setting and load conventions

Callers launch this review only when the project or spec is flagged for SEO: `SEO:` is not `no` and, for a spec, its `seo:` frontmatter is `true`. A caller that finds the flag false never launches this command and never mentions it. This step is the safety net for a direct invocation.

Read `SEO:` and `SEO public scope:` from `.context/project-settings.md`. If `SEO:` is missing, stop and tell the user to run `/init-project` (or `/update-projects-workflows` from the starter for an older project) so the project decides it.

- `no` - report "Not applicable - the project is not SEO-friendly (`SEO: no`)" and stop. When spawned by another command, return this silently: the caller does not list it or tell the user.
- `yes` - the whole user-facing product is in scope.
- `hybrid` - only the routes and templates matching `SEO public scope:` are in scope; everything else is private and only needs to stay out of search engines.

Then read `.context/coding-conventions/seo.md` and `.context/coding-conventions/html.md`, plus `.context/architecture.md` to learn the actual stack and where public routes and templates live.

## Step 3 - Collect changed files

Follow "Collect changed files" in `.context/commands/shared-rules/reviews.md`.

## Step 4 - Applicability check

Review only the code the diff introduces or modifies, and only files that serve the in-scope pages (in `hybrid`, files that only serve private areas are out of scope). The review applies when an in-scope file in the diff contains at least one of:

- a page, route, layout, or template
- `<head>` content: title, meta tags, canonical, robots, Open Graph, structured data, `hreflang`
- markup of a public page: headings, links, images, forms, landmarks
- a URL, routing, redirect, or HTTP status code change
- how public content is rendered or fetched (server versus client)
- `sitemap`, `robots.txt`, or i18n locale handling
- image, media, or font loading on a public page

If none apply, report "Not applicable - no in-scope file in the diff contains: page/route/template, head metadata, public markup, URL/redirect/status change, rendering change, sitemap/robots/i18n, media loading" and stop. The list is closed: do not make this call on a hunch. When spawned by another command, return the result silently: the caller does not list it or tell the user.

## Step 5 - Analyze violations

For each in-scope file with an applicable construct, read it in full and check the introduced code against the conventions loaded in Step 2. Do not keep a separate checklist here; re-open the convention files rather than trusting a paraphrase that can drift.

Only report a violation when you can state the concrete defect (for example "the new `/pricing` page has no canonical and reuses the home page title") and a bounded fix. A fix that needs a content decision (the actual title or description text, an `og:image`, a slug choice) is flagged for the user with options, never invented. In `hybrid`, a private page missing `noindex` or listed in the sitemap is a violation; a private page lacking public SEO metadata is not.

## Step 6 - Fix violations and summarize

For each violation found:
1. State clearly: **file**, **line(s)**, **rule violated** (the convention file and section), the **defect**, and **what you're changing**.
2. Apply the smallest fix. If the change affects behavior (a status code, a redirect, a generated sitemap), add or adjust the covering test per `.context/coding-conventions/tdd.md`.
3. Do not refactor unrelated code. Touch only what violates an SEO or HTML rule.

After all fixes, output the summary table of `.context/commands/shared-rules/reviews.md`. List any flagged content decisions that need the user.

---

## Step 7 - Manual check reminder

Follow "Batch ending" in `.context/commands/shared-rules/reviews.md`.

Otherwise tell the user:
> Automated review cannot see how a search engine renders or ranks the page. Before relying on it for a launch, check the page with a crawler-style tool (for example Google Search Console's URL Inspection) and validate structured data.

This command never performs the target-branch handoff; `/review-security` runs last and owns it.
