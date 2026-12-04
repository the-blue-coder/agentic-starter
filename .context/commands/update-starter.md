---
description: "Apply a change to the agentic starter only (D:/Me/Projects/.agentic-starter), then commit and push the starter directly; projects receive it through `/update-projects-workflows`"
argument-hint: "<what to change in the starter, or empty to use the current request>"
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

You are updating the **agentic starter**, the template every new project starts from, so a rule or fix learned in the current project is the default in every future project.

**The starter lives at `D:\Me\Projects\.agentic-starter`.** Work there with absolute paths, whatever the current project is.

**Scope: the starter ONLY.** Never edit, commit or push any other project from this command, and never propagate the change to other projects (that is a separate, explicit request). The current project's own files are not part of this command either: if the current project also needs the change, it is done (and committed) separately, as the user asks.

## Step 1 - Define the change

Take the change from `$ARGUMENTS`. When it is empty or refers to the conversation ("this", "the same", "what we just did"), take it from the current request and the work just done in this session. Restate the change in one sentence before touching anything. If what to change is still ambiguous, ask once; never guess the scope.

## Step 2 - Check the starter

- `git -C D:/Me/Projects/.agentic-starter status --short`: if the working tree holds uncommitted changes that are not yours, stop and report them instead of mixing them into this commit.
- Note the current branch (`git branch --show-current`) and confirm `origin` exists.
- Read the starter files the change belongs in (conventions in `.context/coding-conventions/`, commands in `.context/commands/` with their wrappers, stack recipes in `.context/stacks/`, templates, `docs/`, `README.md`), and find every place that already states or paraphrases the rule: Step 3 leaves it in one of them.

## Step 3 - Apply the change

- **Keep it DRY.** Each rule has one home, the file that owns the topic; every other place points to it (file, plus section or step) and never restates or summarizes it, since copies drift apart. Move any nuance a copy holds into the home before replacing that copy, extend an existing rule rather than adding a neighbour, and say a rule shared by several steps once above them. Then reread the diff for repetitions.
  ❌ "follow the review rules of `implement.md` (fix only your domain, run no full suite)" ✅ "follow the review rules of `implement.md`, section ..."
- **Write it generically.** The starter serves every future project: never name the current project, its domain, its brand or its real values. Use the starter's placeholders and examples (`[project_slug]`, `APP_NAME`, "for example ...").
- **Write preferences, not versions.** A convention states what we prefer whatever the release; file names, APIs and snippets are examples (see "Preferences, not versions" in `global.md`). Never tie a rule or a command to one version: name a version only for a gotcha that exists in it alone. ❌ "Use the v4 shorthand" ✅ "Use the shortest syntax the installed version offers".
- **Stack recipes** write no version number to install: they take the current stable (or LTS) release and say to check snippets against its documentation. The generated project still gets lockfiles and explicit image tags, never `latest` or `lts`.
- **Leave no project behind in the text:** no class, route, spec number, brand or "currently not done in this project" from the project that taught the rule, and no reference to a file or command the starter does not ship. A rule tied to one tool says it applies when the project uses that tool.
- **`security.md` reaches new projects only** (a workflow update never changes a project's copy): a security rule existing projects need goes in a workflow-owned convention (the stack file or `global.md`), and the report says which projects get it.
- **Write it explicitly.** A rule says what to do, what never to do, and why in one line, with a ❌/✅ example when it is a code rule and a Quick Reference row when the file has one.
- Follow the starter's own conventions for the files you touch (headings, tables, wording, line endings).
- A **new command** gets its body and frontmatter in `.context/commands/<name>.md`, plus its row in `docs/commands.md`, the only page that describes commands. A new or changed subagent lives in `.context/agents/<name>.md`. After either, run `bash .context/scripts/sync-wrappers.sh` to regenerate the `.claude/` and `.opencode/` wrappers, and stage them with the change.
- Update `README.md` whenever the change makes it wrong or incomplete: its Summary (what the starter is, the lifecycle table, the commands and paths it cites) and its Documentation table (a page added, removed or renamed in `docs/`).
- Add one line to `CHANGELOG.md` under `## [Unreleased]` (in the matching `### Added`, `### Changed`, `### Removed` or `### Fixed` section) saying what changed and where. When an unreleased line already covers the same change, update it instead.

## Step 4 - Commit and push the starter directly

Invoking `/update-starter` authorizes this commit and push once the user confirms them in item 4: the starter is public, so nothing is published without a human look at the diff.

1. Stage only the files this change touched, by name (never `git add -A` or `git add .`).
2. **The starter is public and Git history keeps what is pushed.** Before committing, read everything the push will publish: the whole staged diff (`git diff --cached`), the commit message you are about to use, and any earlier unpushed commit (`git log -p --cc HEAD --not --remotes=origin`, where `--cc` also shows what a merge resolution added). Open any file the diff shows no content for (binary, image). Look for secrets (keys, tokens, passwords, connection strings) and details that identify a project or a person (names, domains, server aliases or addresses, ports, email addresses, local paths). Values the starter already ships on purpose and placeholders are fine. If any of it adds anything else of that kind, or cannot be read, do not commit or push: report the file or commit and the kind of value, without repeating a secret.
3. Write the commit message: one imperative, lowercase line under 72 characters, no period, in the style of the starter's recent human commits (`git log --format="%s" -10`), with no AI attribution or trailers.
4. **Confirm before publishing.** Show the user the staged files, the whole staged diff (`git diff --cached`), any earlier unpushed commit, and the commit message, then ask: **Commit and push this to the public starter? (yes / no)** and wait. On no, commit and push nothing, leave the change staged in the starter, and say that it blocks `/update-projects-workflows` until it is committed or discarded.
5. Commit, then `git push origin HEAD`, never `--force`. If the push fails, leave the commit as it is and report the error.

## Step 5 - Report

One short summary: what changed, the files touched, and `pushed <hash> - <message>` (or the push error, or what blocked the commit). Say nothing was propagated to other projects yet: `/update-projects-workflows`, run from the starter, does that.
