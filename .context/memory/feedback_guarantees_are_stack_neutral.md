---
name: feedback_guarantees_are_stack_neutral
description: A guarantee that holds for any stack goes in a command or shared convention, never only in one stack recipe.
metadata:
  type: feedback
---

When a rule or check holds whatever the stack (authentication, background jobs, migrations, ports), write it in the shared command or convention as expected behaviour. A stack recipe only says how to meet it with its tools.

**Why:** The chosen stack may have another recipe or none, so a rule left in one recipe never reaches it.

**How to apply:** Before adding to `.context/stacks/`, ask whether another stack needs the same thing. See [[feedback_commands_agnostic_code_is_example]].
