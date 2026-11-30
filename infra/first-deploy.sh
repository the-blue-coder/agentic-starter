#!/bin/bash
# Part of the symfony-nextjs-contabo stack (see `.context/architecture.md` / `.context/infra.md`).
# Replace or remove if this project uses a different stack/hosting target.
# Run once on the server to bootstrap the environment before CI/CD takes over.
set -e

REPO_URL="https://github.com/[owner]/[repo].git"
DEPLOY_PATH="/home/www/[project-name]"
COMPOSE="docker compose --env-file ./backend/.env --env-file ./backend/.env.prod.local -f docker-compose.yml -f docker-compose.prod.yml"

echo "==> Setting up deployment directory..."
mkdir -p "$DEPLOY_PATH"
cd "$DEPLOY_PATH"

if [ ! -d ".git" ]; then
	git clone "$REPO_URL" .
fi

echo "==> Building and starting every service, workers excepted..."
SERVICES=$($COMPOSE config --services | grep -v '^worker')
$COMPOSE up -d --build --wait $SERVICES

echo "==> Running database migrations..."
$COMPOSE exec -T backend php bin/console doctrine:migrations:migrate --no-interaction

echo "==> Starting the workers on the migrated schema..."
$COMPOSE up -d --wait

echo "==> First deploy complete! Run bash infra/nginx/setup.sh from the project root to configure nginx + SSL."
