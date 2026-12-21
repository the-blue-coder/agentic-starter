#!/bin/bash
# Part of the symfony-nextjs-contabo stack (see `.context/architecture.md` / `.context/infra.md`).
# Replace or remove if this project uses a different stack/hosting target.
set -e

DEPLOY_PATH="/home/www/[project-name]"
COMPOSE="docker compose --env-file ./backend/.env --env-file ./backend/.env.prod.local -f docker-compose.yml -f docker-compose.prod.yml"

echo "==> Pulling latest code..."
cd "$DEPLOY_PATH"
git pull origin main

echo "==> Building new images (current containers keep serving - no downtime)..."
$COMPOSE build

echo "==> Recreating only the services whose image changed, workers excepted..."
# A worker (service named worker...) must never run new code against the old schema.
SERVICES=$($COMPOSE config --services | grep -v '^worker')
$COMPOSE up -d --wait --remove-orphans $SERVICES

echo "==> Running database migrations..."
$COMPOSE exec -T backend php bin/console doctrine:migrations:migrate --no-interaction

echo "==> Updating the workers on the migrated schema..."
$COMPOSE up -d --wait

echo "==> Pruning unused Docker images and volumes..."
docker image prune -f
docker volume prune -f

echo "==> Done!"
