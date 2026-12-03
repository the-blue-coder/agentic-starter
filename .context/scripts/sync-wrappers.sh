#!/bin/bash
# Generates every Claude Code and OpenCode wrapper from its single source:
#   .context/commands/<name>.md -> .claude/commands/<name>.md and .opencode/commands/<name>.md
#   .context/agents/<name>.md   -> .claude/agents/<name>.md   and .opencode/agents/<name>.md
# A command source without frontmatter is a shared include (for example autonomous-mode.md) and gets no wrapper.
# Never edit a generated file by hand: edit its source, then run this script.
#
# Usage: bash .context/scripts/sync-wrappers.sh [--check]
#   --check  changes nothing, lists every out-of-date or orphan file, and exits 1 if there is any.

set -euo pipefail
# The root is found from the script's own path, not from Git: the pre-commit hook runs a copy
# of the script inside an export of the index, which is not a repository.
[[ ${BASH_SOURCE[0]} == */* ]] && cd "${BASH_SOURCE[0]%/*}"
cd ../..

check=0
[[ "${1:-}" == "--check" ]] && check=1
stale=0

# Helpers use builtins only and return through variables: on Windows Git Bash every subprocess
# or $(...) costs tens of milliseconds, and the pre-commit hook runs this script on every commit.

# Exits when path $1 or one of its parent directories is a symbolic link: following a committed link
# could copy a file from outside the repository into a wrapper, or overwrite or delete one outside it.
refuse_symlink() {
	local _path=$1
	while [[ -n $_path ]]; do
		if [[ -L $_path ]]; then
			echo "Refusing symbolic link: $_path" >&2
			exit 1
		fi
		[[ $_path == */* ]] && _path=${_path%/*} || _path=""
	done
}

# Sets variable $2 to file $1 without its UTF-8 BOM, CR line endings, or trailing newlines.
load() {
	local _text=""
	IFS= read -r -d '' _text < "$1" || true
	_text=${_text#$'\xEF\xBB\xBF'}
	_text=${_text//$'\r\n'/$'\n'}
	_text=${_text%$'\r'}
	while [[ $_text == *$'\n' ]]; do _text=${_text%$'\n'}; done
	printf -v "$2" '%s' "$_text"
}

# Splits text $1 into its frontmatter lines ($meta, empty when none) and everything after it ($rest).
split_frontmatter() {
	local _text=$1$'\n'
	meta="" rest=$1
	[[ $_text == $'---\n'* ]] || return 0
	_text=${_text#$'---\n'}
	if [[ $_text == $'---\n'* ]]; then
		rest=${_text#$'---\n'}
	elif [[ $_text == *$'\n---\n'* ]]; then
		meta=${_text%%$'\n---\n'*}
		rest=${_text#*$'\n---\n'}
	else
		meta=$_text rest=""
	fi
	while [[ $meta == *$'\n' ]]; do meta=${meta%$'\n'}; done
	while [[ $rest == *$'\n' ]]; do rest=${rest%$'\n'}; done
}

# Sets variable $1 to the value of key $3 in frontmatter $2, empty when absent.
field() {
	local _line _value=""
	while IFS= read -r _line; do
		if [[ $_line == "$3:"* ]]; then
			_value=${_line#"$3:"}
			_value=${_value#"${_value%%[! ]*}"}
			break
		fi
	done <<< "$2"
	printf -v "$1" '%s' "$_value"
}

# Writes a generated file, or only reports it with --check, when its content differs.
emit() {
	local target=$1 content=$2 current
	refuse_symlink "$target"
	if [[ -f "$target" ]] && load "$target" current && [[ "$current" == "$content" ]]; then
		return
	fi
	stale=1
	if (( check )); then
		echo "out of date: $target"
		return
	fi
	mkdir -p "$(dirname "$target")"
	printf '%s\n' "$content" > "$target"
	echo "generated $target"
}

for source in .context/commands/*.md; do
	refuse_symlink "$source"
	load "$source" text
	split_frontmatter "$text"
	[[ -z "$meta" ]] && continue
	name=${source##*/}
	name=${name%.md}
	field description "$meta" description
	header="description: $description"
	claude_header=$header
	# argument-hint is Claude Code only: OpenCode documents no such command field.
	field hint "$meta" argument-hint
	[[ -n "$hint" ]] && claude_header+=$'\n'"argument-hint: $hint"
	field tools "$meta" allowed-tools
	if [[ -n "$tools" ]]; then
		claude_header+=$'\nallowed-tools:'
		IFS=',' read -ra tool_list <<< "$tools"
		for tool in "${tool_list[@]}"; do
			claude_header+=$'\n'"    - ${tool// /}"
		done
	fi
	# A security control: any value other than true or false stops the run instead of silently dropping it.
	field manual_only "$meta" disable-model-invocation
	manual_only=${manual_only%"${manual_only##*[![:space:]]}"}
	case $manual_only in
		true) claude_header+=$'\ndisable-model-invocation: true' ;;
		false | "") ;;
		*)
			echo "Invalid disable-model-invocation in $source (use true or false): $manual_only" >&2
			exit 1
			;;
	esac
	delegation='Argument: `$ARGUMENTS`'$'\n\n''Read `.context/commands/'"$name"'.md` and follow its instructions exactly, using the above as the `$ARGS` value.'
	emit ".claude/commands/$name.md" $'---\n'"$claude_header"$'\n---\n\n'"$delegation"
	emit ".opencode/commands/$name.md" $'---\n'"$header"$'\n---\n\n'"$delegation"
done

# A command wrapper that delegates to a missing source is broken: remove it.
for wrapper in .claude/commands/*.md .opencode/commands/*.md; do
	[[ -f "$wrapper" ]] || continue
	refuse_symlink "$wrapper"
	name=${wrapper##*/}
	name=${name%.md}
	[[ -f ".context/commands/$name.md" ]] && continue
	grep -q '\.context/commands/' "$wrapper" || continue
	stale=1
	if (( check )); then
		echo "orphan: $wrapper"
	else
		rm "$wrapper"
		echo "removed $wrapper"
	fi
done

for source in .context/agents/*.md; do
	[[ -f "$source" ]] || continue
	refuse_symlink "$source"
	load "$source" text
	split_frontmatter "$text"
	content=$rest
	name=${source##*/}
	name=${name%.md}
	field description "$meta" description
	field tools "$meta" tools
	emit ".claude/agents/$name.md" $'---\n'"name: $name"$'\n'"description: $description"$'\n'"tools: $tools"$'\n---\n'"$content"
	# OpenCode (V2 rules, the last matching rule wins): deny every action first, then allow
	# exactly the actions of the Claude Code tool list, so an unlisted or new action stays denied.
	permissions=$'\n    - action: "*"\n      resource: "*"\n      effect: deny'
	for mapping in read:Read edit:Edit,Write shell:Bash glob:Glob grep:Grep webfetch:WebFetch websearch:WebSearch; do
		IFS=',' read -ra tool_names <<< "${mapping#*:}"
		for tool in "${tool_names[@]}"; do
			if [[ ", $tools," == *", $tool,"* ]]; then
				permissions+=$'\n'"    - action: ${mapping%%:*}"$'\n      resource: "*"\n      effect: allow'
				break
			fi
		done
	done
	emit ".opencode/agents/$name.md" $'---\n'"description: $description"$'\nmode: subagent\npermissions:'"$permissions"$'\n---\n'"$content"
done

# An agent without a source cannot be regenerated: report it, never delete it.
for agent in .claude/agents/*.md .opencode/agents/*.md; do
	[[ -f "$agent" ]] || continue
	[[ -f ".context/agents/${agent##*/}" ]] && continue
	stale=1
	echo "orphan (no source in .context/agents/): $agent"
done

if (( check && stale )); then
	echo "Run: bash .context/scripts/sync-wrappers.sh" >&2
	exit 1
fi
exit 0
