---
name: feedback_dry_scope
description: DRY in workflow files - factor identical copied rules into shared-rules/, but keep checks that serve different commands separate and identically worded
metadata:
  type: feedback
---

A rule copied verbatim across commands (the same steps doing the same job) moves once into `.context/commands/shared-rules/` and the commands point to it. A check that different commands use for different purposes (for example the project-settings check in `/spec`'s gate, `/status` and `/init-project`) stays in each command, but in exactly the same words.

**Why:** the user asked for the review commands' copied blocks to be factored into `shared-rules/`, and rejected pointing `/status` and `/init-project` to `/spec` because "these are different things"; the copies had drifted only in wording.

**How to apply:** before factoring, ask whether the copies do the same job or merely state the same condition for different readers; for the latter, align the wording instead of adding a pointer.
