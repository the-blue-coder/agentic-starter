#!/bin/bash
# PostToolUse hook: regenerates the Claude Code and OpenCode wrappers as soon as a command or
# subagent source changes, so nobody has to remember to run the generator. The pre-commit hook
# still checks the staged result for every other tool.

input=$(cat)

# Extract the edited path with plain pattern matching (no jq/python3 required), then normalize
# JSON-escaped Windows separators so the match below is uniform.
[[ $input =~ \"file_path\"[[:space:]]*:[[:space:]]*\"([^\"]*)\" ]] || exit 0
file_path=${BASH_REMATCH[1]//\\\\//}
file_path=${file_path//\\//}

case "$file_path" in
	*/.context/commands/*.md | */.context/agents/*.md) ;;
	*) exit 0 ;;
esac

# Run the generator of the checkout that holds the edited file, which may be a spec worktree
# under .worktrees/ rather than the main checkout. Only this project and its worktrees qualify:
# an edit inside any other tree (a downloaded clone, a path with ..) must never run that tree's
# script. Both paths are resolved (.. and symbolic links) before they are compared.
root=$(cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null && pwd -P) || exit 0
checkout=$(cd "${file_path%/.context/*}" 2>/dev/null && pwd -P) || exit 0
[[ $checkout == "$root" || ( $checkout == "$root"/.worktrees/* && $checkout != "$root"/.worktrees/*/* ) ]] || exit 0
# Report a failure to the agent instead of hiding it.
generator="$checkout/.context/scripts/sync-wrappers.sh"
[[ -f "$generator" ]] || exit 0
if ! output=$(bash "$generator" 2>&1); then
	echo "sync-wrappers.sh failed: $output" >&2
	exit 2
fi
[[ -n "$output" ]] && echo "$output"
exit 0
