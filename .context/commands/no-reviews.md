---
description: "Quick path without the review gate, for a change too small to review - only the user may start it"
argument-hint: "<the change to make>"
disable-model-invocation: true
---

You are on the **quick path without reviews**. The user invoked this command themselves to skip the mandatory review gate for one change: `$ARGS`.

## Step 1 - Check it qualifies

The change must meet every quick-path condition in `.context/ai-workflow-entrypoint.md`, section 5, *Quick path*. If it does not, say so in one sentence and stop: it belongs on the normal quick path (with reviews) or the feature path.

## Step 2 - Write the change

Follow "Pull before starting" in `.context/ai-workflow-entrypoint.md`, section 5, then write it under the Absolute Directive in `.context/coding-conventions/global.md`, like any quick-path change.

## Step 3 - Run the safety net

Skip the reviews of the quick path's review gate, nothing else: run its safety-net test scope once on the touched code files and fix any failure. Files without tests (text, docs, plain config) run nothing.

## Step 4 - Report

Say what changed, the test result, and that no review ran (`/no-reviews`). Then stop: the commit and push gate at the top of `.context/ai-workflow-entrypoint.md` applies.
