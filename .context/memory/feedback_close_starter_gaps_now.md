---
name: feedback_close_starter_gaps_now
description: The owner rarely works on the starter, so close known gaps in the same session instead of deferring them.
metadata:
  type: feedback
---

When a change to the starter leaves a known gap (a recipe that would not work, a security point left open), fix it in the same session. Do not propose it for later.

**Why:** The owner does not touch the starter every day; a deferred gap reaches the next project.

**How to apply:** Finish prerequisites such as a missing worker or security rule before saying the work is ready to commit. Never remove a working safety step (such as the explicit migration in deploy scripts) on the assumption that a file the starter does not ship covers it. See [[feedback_commit_push_gate]].
