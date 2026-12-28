#!/bin/sh
# Gives a git worktree its own Docker Compose stack, so several worktrees (of this project or of others on the
# same machine) can run side by side with the main checkout.
#
# Usage: .context/scripts/worktree-stack.sh <worktree-dir>
#
# Writes <worktree-dir>/.env, which Docker Compose reads from that directory: a project name of its own (own
# containers, network and volumes, so its own database) and the docker-compose.worktree.yml overlay, which
# publishes the stack on the ports chosen here. Every `NAME_PORT` the overlay declares as `${NAME_PORT:-default}`
# gets `default + 10 * slot`, for the lowest slot whose ports are all free on this machine. Running it again
# on the same worktree keeps its .env.
#
# Also writes <worktree-dir>/.docker-compose.cache.yml, loaded last, when a service keeps a Composer vendor/ in a
# volume: it mounts one Composer cache there, shared by every worktree stack of the machine, so a new worktree
# unpacks its PHP dependencies instead of downloading them again. The project declares nothing for it.
set -eu

overlay=docker-compose.worktree.yml
cache_overlay=.docker-compose.cache.yml
composer_cache=worktree_composer_cache
registry="$HOME/.worktree-stacks"
lock="$HOME/.worktree-stacks.lock"

worktree=$(cd "${1:?Usage: $0 <worktree-dir>}" && pwd)
env_file="$worktree/.env"

[ -f "$worktree/$overlay" ] || { echo "No $overlay in $worktree" >&2; exit 1; }

project=$(sed -nE 's/^name: *//p' "$worktree/docker-compose.yml")

# The project's gitignored .env.local files, with their local secrets, when it has a script preparing them.
if [ -f "$worktree/infra/local-env.sh" ]; then
	sh "$worktree/infra/local-env.sh" "$worktree" >&2
fi

if [ -f "$env_file" ]; then
	cat "$env_file"
	exit 0
fi

compose_files=docker-compose.yml:docker-compose.override.yml:$overlay

# The services whose vendor/ is a volume, from the merged Compose configuration: it may hold secrets, never print it.
config=$(cd "$worktree" && COMPOSE_PATH_SEPARATOR=: COMPOSE_FILE=$compose_files docker compose config)
composer_services=$(printf '%s\n' "$config" | awk '
	/^[a-z]/ { section = $1 }
	section == "services:" && /^  [^ ]/ { service = $1; sub(/:$/, "", service) }
	section == "services:" && $1 == "target:" && $2 ~ /\/vendor$/ && !seen[service]++ { print service }
')

if [ -n "$composer_services" ]; then
	docker volume create "$composer_cache" >/dev/null
	{
		echo "# Written by .context/scripts/worktree-stack.sh: the Composer cache shared by every worktree stack."
		echo "services:"
		for service in $composer_services; do
			echo "    $service:"
			echo "        environment:"
			echo "            COMPOSER_CACHE_DIR: /composer-cache"
			echo "        volumes:"
			echo "            - composer_cache:/composer-cache"
		done
		echo "volumes:"
		echo "    # External, so \`docker compose down -v\` at the end of a worktree keeps it"
		echo "    composer_cache:"
		echo "        name: $composer_cache"
		echo "        external: true"
	} > "$worktree/$cache_overlay"
	compose_files=$compose_files:$cache_overlay
fi

# One allocation at a time, machine-wide: two agents creating worktrees at once must not get the same slot.
until mkdir "$lock" 2>/dev/null; do sleep 1; done
trap 'rmdir "$lock"' EXIT

touch "$registry"
# Forget the ports of worktrees that no longer exist.
while read -r port path; do
	[ -d "$path" ] && echo "$port $path"
done < "$registry" > "$registry.tmp"
mv "$registry.tmp" "$registry"

# NAME_PORT=default pairs declared by the overlay.
port_defaults=$(grep -oE '\$\{[A-Z0-9_]+_PORT:-[0-9]+\}' "$worktree/$overlay" | sort -u | sed -E 's/\$\{([A-Z0-9_]+):-([0-9]+)\}/\1=\2/')

port_in_use() {
	grep -q "^$1 " "$registry" && return 0
	docker ps --format '{{.Ports}}' | tr ',' '\n' | grep -qE "[:.]$1->" && return 0
	return 1
}

slot=1
while :; do
	free=yes
	for pair in $port_defaults; do
		port_in_use $(( ${pair#*=} + 10 * slot )) && free=no
	done
	[ "$free" = yes ] && break
	slot=$((slot + 1))
done

{
	echo "# Written by .context/scripts/worktree-stack.sh: this worktree's own Docker Compose stack."
	echo "COMPOSE_PROJECT_NAME=$project-wt$slot"
	echo "COMPOSE_PATH_SEPARATOR=:"
	echo "COMPOSE_FILE=$compose_files"
	for pair in $port_defaults; do
		port=$(( ${pair#*=} + 10 * slot ))
		echo "${pair%%=*}=$port"
		echo "$port $worktree" >> "$registry"
	done
} > "$env_file"

cat "$env_file"
