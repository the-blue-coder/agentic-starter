---
description: "Scale a live project to a target number of instances per service, both ways - from 1 to rolling zero-downtime deploy behind nginx, more or fewer instances, or back to a single instance"
argument-hint: "<target instances per service>"
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

> Assumes the `symfony-nextjs-contabo` stack (Symfony + Next.js + Docker + Contabo + nginx - see `.context/architecture.md` / `.context/infra.md`) - adapt or skip on a different stack.

Change how many instances of each service (`backend`, `frontend`) a project **already live in production** runs. Two or more instances means rolling zero-downtime deploy: nginx balances them through a static `upstream` block with passive health checks, and `infra/deploy.sh` rolls them one at a time behind a health check. One instance is the plain topology every project starts with. The steps below were first validated in production on a project using this same pattern.

This command never invents project-specific values (domains, env vars, slugs, ports): it reads them from the project's own files and extends or reduces them. The snippets below fill only what the project lacks: an existing line that does the same job (an echo, a worker command) stays as the project wrote it.

**Wording that states a count** (comments, echo messages, `.context/` docs): rewrite only the words that the change makes false, for M, and never make them count-neutral ("both" becomes "every" at M ≥ 3, and "both" again at M = 2). A sentence that only explains the rolling topology is deleted on **Revert**; on **Enable**, Step 12 lists what to write back.

Argument: `$ARGS` (optional target instance count).

---

## Step 1 - Detect the current state

Read, in this project:

- `docker-compose.yml` - plain `backend`/`frontend`, or `backend_a`/`backend_b`/... and `frontend_a`/`frontend_b`/...? Which services already use an `x-backend`/`x-frontend` anchor (the recipe's single-instance file already puts `backend` and the worker on `x-backend`)?
- `docker-compose.prod.yml` - the prod port of each instance, whether each is bound to `127.0.0.1`, and the `x-backend-prod`/`x-frontend-prod` anchors already there.
- the worker services, if any. The deploy scripts recognise workers by name: if a worker service is not named `worker...` (for example `import_worker`), stop and report it, since renaming it is a separate change.
- every place that reaches a service by its hostname, `backend` or `frontend` (for example `API_INTERNAL_URL=http://backend` in `frontend/.env`): renaming the service to `backend_a` would break it unless the instances share a network alias (Step 4).
- `infra/nginx/<frontend-domain>` and `infra/nginx/<backend-domain>` - an `upstream` block, or a direct `proxy_pass` to `127.0.0.1:<port>` (or `localhost:<port>`), and in how many `location` blocks?
- `infra/deploy.sh` - the single-instance swap (`up -d --wait`), or a `roll_instance` sequence? Its build flags and comments, and whether the migrations run there with `exec` or in the backend image's entrypoint.
- `infra/first-deploy.sh`, `infra/nginx/setup.sh` and `.context/architecture.md` - any mention of the instance count, the instance names or their ports.
- `backend/src/Controller/HealthController.php` (with API Platform: `backend/src/ApiResource/Health.php`) and `frontend/src/app/api/health/route.ts` - present?
- `.context/infra.md` - which instance count and ports does it document?

From this, determine:

- **N**, the current instance count per service: 1 for plain `backend`/`frontend`, otherwise the number of `_a`/`_b`/`_c`... suffixes.
- **The port of each instance** (from `docker-compose.prod.yml` and the nginx configs).
- **The project slug, frontend domain and backend domain** (from `docker-compose.yml`'s `name:`, `backend/.env` and `.context/infra.md`).

If the files disagree with each other (for example three compose instances but two nginx `server` lines), stop and report the mismatch instead of guessing which one is right.

---

## Step 2 - Choose the target and name the change

Take **M**, the target instance count per service, from `$ARGS`, or ask:

> This project runs `<N>` instance(s) per service. How many do you want in total? (default: `<N + 1>`; `1` means a single instance, without rolling deploy)

If `M == N`, stop: nothing to change. Otherwise the change is exactly one of:

| Change | When | Instances |
| --- | --- | --- |
| **Enable** | `N == 1`, `M >= 2` | `backend`/`frontend` become `_a`, and `_b`... up to M are added |
| **Add** | `N >= 2`, `M > N` | new letters continue the sequence (`a`/`b` exist, adding 2 gives `c` and `d`) |
| **Remove** | `M >= 2`, `M < N` | the highest letters go first (`_c` before `_b`); `_a` is never removed |
| **Revert** | `N >= 2`, `M == 1` | `_a` survives and is renamed back to plain `backend`/`frontend`; every other instance is removed |

Each worker service stays one service whatever M is (never `worker_b`: concurrent consumers of a Redis transport need distinct consumer names).

State which instances (letters and ports) will be added or removed and confirm before going on. Removing an instance is destructive on the server: its containers are stopped and deleted.

---

## Step 3 - Ports

**Enable and Add**: read the centralized port registry on the server. **You (the agent) run this yourself via `ssh contabo`** (host alias already configured locally, never `ssh root@<ip>`) - it is a read-only lookup, so no separate confirmation is needed:

```bash
ssh contabo "cat /home/www/app.ports.txt"
```

For each new instance, propose the port right after the highest one used in its registry section, whatever app holds it (if `BACKENDS` goes up to `8007`, the next backend is `8008`, never an arbitrary jump like `8010`). Frontend and backend ports are separate sections, `FRONTENDS` and `BACKENDS`. Confirm the proposed ports with the user.

**Remove and Revert**: the freed ports are those of the removed instances. Nothing is read yet; Step 11 updates the registry.

---

## Step 4 - Update `docker-compose.yml`

**Enable**: every instance is built on an `x-backend`/`x-frontend` YAML anchor. Where the anchor already exists (the recipe's `x-backend`), keep it; otherwise lift the entire existing service body into one, preserving every existing `environment`, `volumes`, `depends_on` and `env_file` entry exactly as it is - never drop or rewrite project-specific config. Then create the instances:

```yaml
x-backend: &backend
    # ... the full body that used to be under `backend:`, minus `build:` and `container_name`
    networks:
        - network

services:
    backend_a:
        <<: *backend
        container_name: [project_slug]_backend_a
        build:
            context: ./backend
            dockerfile: Dockerfile
            target: dev

    backend_b:
        <<: *backend
        container_name: [project_slug]_backend_b
```

Same shape for `frontend_a`/`frontend_b`. **Only `_a` keeps the `build:` block**: every other instance uses the image tag `_a` builds. Building the same tag from two services at once races (`failed to solve: image "...:latest": already exists`). Each worker uses `<<: *backend`, keeps its own `entrypoint`, `restart` and `healthcheck`, and gets no `build:`.

**Hostname**: if Step 1 found something reaching `http://backend` (or `http://frontend`), give every instance that name as a network alias in the anchor, and keep each worker out of it, since it serves no HTTP:

```yaml
x-backend: &backend
    # ...
    networks:
        network:
            # Every instance answers to `backend`, so callers keep one internal URL.
            aliases:
                - backend

services:
    worker:
        <<: *backend
        # ...
        networks: !override
            - network
```

**Add**: add each new instance (`backend_c`, `frontend_c`, ...), each `<<: *backend` / `<<: *frontend` with its own `container_name` and no `build:` block.

**Remove**: delete the removed instances' service blocks. The anchors and the remaining instances stay untouched.

**Revert**: rename `_a` back to plain `backend`/`frontend`, with `container_name: [project_slug]_backend` (no suffix) and its `build:` block, and delete the other instances. An anchor still used by a worker stays, and `backend` keeps `<<: *backend` (the recipe's single-instance shape); an anchor nothing else uses is inlined back under its service. Remove the `backend`/`frontend` network alias, the workers' `networks: !override` and its comment: the service name is the hostname again. The anchor's `networks:` goes back to `- network`, never away: without it the services land on the default network and lose postgres and redis.

---

## Step 5 - Update `docker-compose.override.yml`

Local development never runs more than one instance: the override targets only `_a` (ports, bind mounts, hot reload), and new instances get no local port.

- **Enable**: rename the overridden `backend`/`frontend` to `backend_a`/`frontend_a`, and every other mention of them in the file (each worker's `volumes_from` and `depends_on`, comments).
- **Revert**: the same renames, back to `backend`/`frontend`.
- **Add and Remove**: no change.

When the project has `docker-compose.worktree.yml` (one local stack per worktree), apply the same renames there, and give every instance `container_name: ${COMPOSE_PROJECT_NAME}_<service>`: each instance added gets one, each removed instance loses its entry, so the overlay keeps listing every service.

---

## Step 6 - Update `docker-compose.prod.yml`

**Enable**: the same anchors as Step 4 for the prod overrides (`restart`, `env_file`, prod `environment`/`volumes`), as `x-backend-prod`/`x-frontend-prod`, kept where they already exist. Apply them to every instance. The `build:` block (with its prod `target`) never goes in the anchor: only `_a` has it, or the build race of Step 4 comes back. A worker keeps its current prod block: it gains the anchor only if it already used it. Rename every mention of `backend` (a worker's `depends_on`, the ports comment) to `backend_a`.

**Enable and Add**: add each new instance with its assigned port. Everything else comes from the anchor: never redeclare `environment` or `networks`, which would replace the anchor's whole value.

```yaml
backend_c:
    <<: *backend-prod
    ports:
        - "127.0.0.1:[NEW_BACKEND_PORT]:80"
```

```yaml
frontend_c:
    <<: *frontend-prod
    ports:
        - "127.0.0.1:[NEW_FRONTEND_PORT]:3000"
```

**Remove**: delete the removed instances' blocks.

**Revert**: the same collapse as Step 4 - a single `backend`/`frontend` service, an anchor kept only while a worker uses it, and every mention of `backend_a` renamed back to `backend`.

**Whatever the change, every instance is bound to the loopback**, the already-running ones included: every `ports:` entry reads `"127.0.0.1:<port>:<container-port>"`, and nginx points at `127.0.0.1:<port>`. A public port lets a client bypass nginx and spoof `X-Forwarded-For` past the IP rate limits. The check on the server (Step 13) must list nothing for the app:

```bash
docker ps --format '{{.Names}}' | while read -r c; do docker port "$c" | grep -v ' 127\.0\.0\.1:' | sed "s/^/$c /"; done
```

---

## Step 7 - Update the nginx configs

`infra/nginx/<frontend-domain>` and `infra/nginx/<backend-domain>`. Every `location` with a `proxy_pass` to the service changes the same way, not only `location /`.

**Enable**: wrap the current `proxy_pass` target into an `upstream` block with passive health checks, and point `proxy_pass` at the upstream name:

```nginx
upstream [project_slug]_backend {
	server 127.0.0.1:[BACKEND_PORT_A] max_fails=1 fail_timeout=5s;
	server 127.0.0.1:[BACKEND_PORT_B] max_fails=1 fail_timeout=5s;
}
```

```nginx
location / {
	proxy_pass http://[project_slug]_backend;
	proxy_connect_timeout 2s;
	proxy_next_upstream error timeout;
	# ... keep every existing proxy_set_header / proxy_http_version / client_max_body_size line as-is
}
```

Same pattern for the frontend (`upstream [project_slug]_frontend { ... }`), keeping the existing `Upgrade`/`Connection` headers for websocket support.

**Add**: one `server 127.0.0.1:<port> max_fails=1 fail_timeout=5s;` line per new instance in the matching `upstream` block.

**Remove**: delete the removed instances' `server` lines. Everything else stays.

**Revert**: remove the `upstream` block, point each `proxy_pass` back at `http://127.0.0.1:[PORT_A]` (the port the surviving instance keeps), and remove `proxy_connect_timeout 2s;` and `proxy_next_upstream error timeout;`, which only make sense with several upstream servers. Keep every other existing line as it is.

> Future deploys never need an nginx reload: the config is static, and the passive health checks route around whichever instance is down. **This change itself is installed by hand** (Step 13): `infra/deploy.sh` does not deploy nginx configs.

---

## Step 8 - Update `infra/deploy.sh` and CI

**Enable**: put the two helpers below right after the `COMPOSE` variable, and replace everything after the build step (the single-instance swap, its migration, and any one-time `docker rm -f` line left by an earlier **Revert**, which would otherwise kill `_a` on every deploy) with the `roll_instance` calls. An existing worker update line stays as it is, moved after the last backend instance:

```bash
HEALTH_TIMEOUT=60
HEALTH_INTERVAL=2

wait_for_health() {
	local port="$1"
	local elapsed=0

	until curl -sf "http://127.0.0.1:$port/api/health" > /dev/null; do
		elapsed=$((elapsed + HEALTH_INTERVAL))
		if [ "$elapsed" -ge "$HEALTH_TIMEOUT" ]; then
			return 1
		fi
		sleep "$HEALTH_INTERVAL"
	done
}

roll_instance() {
	local service="$1"
	local port="$2"

	echo "==> Rolling $service (port $port)..."
	$COMPOSE up -d --no-deps "$service"

	if ! wait_for_health "$port"; then
		echo "==> ERROR: $service did not become healthy within ${HEALTH_TIMEOUT}s. Aborting - the other instances are untouched and still serving."
		exit 1
	fi

	echo "==> $service is healthy."
}
```

Keep the existing `git pull` and `$COMPOSE build` steps as they are (flags included) and every project comment that still holds, then call `roll_instance` once per instance, in order (`backend_a`, `backend_b`, ... then `frontend_a`, `frontend_b`, ...). **Keep the migration where it runs today**: if `deploy.sh` ran it with `exec`, run it once, right after `backend_a` is healthy and before the next backend instance rolls, with `exec` in the running container; if the backend image's entrypoint migrates, add no migration line. The project is already live, so the conversion needs **one unavoidable swap**: the existing single-instance container holds the port `_a` reuses. Remove it immediately before the first roll of each service, never earlier, so the downtime window is that one roll:

```bash
# One-time swap from the single instance: remove after the first deploy.
docker rm -f [project_slug]_backend 2>/dev/null || true
roll_instance backend_a [BACKEND_PORT_A]

echo "==> Running database migrations..."
$COMPOSE exec -T backend_a php bin/console doctrine:migrations:migrate --no-interaction

roll_instance backend_b [BACKEND_PORT_B]
```

Same for the frontend (`docker rm -f [project_slug]_frontend` right before `roll_instance frontend_a ...`). If the project has workers and no worker update line yet, recreate them once, after the last backend instance and before the frontends:

```bash
$COMPOSE up -d --no-deps --wait $($COMPOSE config --services | grep '^worker')
```

The other instances still run the old code against the new schema meanwhile, so a migration must stay compatible with it. **Never use a one-off container** (`docker compose run --rm backend_a ...`): if the prod image's `ENTRYPOINT` starts the server whatever command it receives, it never exits and hangs CI.

**Add**: append `roll_instance backend_c [NEW_BACKEND_PORT]` (and the frontend equivalent) after the existing calls of the same service. This is purely additive and never touches the existing instances.

**Remove**: delete the removed instances' `roll_instance` calls. The helpers, the migration and the worker line stay. The rolling sequence never removes a container it no longer lists, so the removed containers are deleted by hand in Step 13.

**Revert**: replace the whole rolling sequence (helpers, one-time cleanup and `roll_instance` calls) with the single-instance swap below, keeping the existing build flags and every project comment that still holds, and the migration line only if `deploy.sh` ran it with `exec`. The plain `backend`/`frontend` reuse the ports of `_a`, which still run when the new sequence starts, so free them once right before the swap; `--remove-orphans` then deletes the other instances:

```bash
echo "==> Pulling latest code..."
cd "$DEPLOY_PATH"
git pull origin main

echo "==> Building new images (current containers keep serving - no downtime)..."
$COMPOSE build

echo "==> Recreating only the services whose image changed, workers excepted..."
# A worker (service named worker...) must never run new code against the old schema.
SERVICES=$($COMPOSE config --services | grep -v '^worker')
# One-time swap from the rolling instances: remove after the first deploy.
docker rm -f [project_slug]_backend_a [project_slug]_frontend_a 2>/dev/null || true
$COMPOSE up -d --wait --remove-orphans $SERVICES

echo "==> Running database migrations..."
$COMPOSE exec -T backend php bin/console doctrine:migrations:migrate --no-interaction

echo "==> Updating the workers on the migrated schema..."
$COMPOSE up -d --wait

echo "==> Done!"
```

The site is down between that `docker rm -f` and the new containers being healthy, the mirror of the one-time swap of **Enable**. Tell the user before deploying. Both one-time `docker rm -f` lines are harmless afterwards but useless: Step 14 reminds the user to delete them once the first deploy succeeded.

**Every change**: keep every `--env-file` of the existing `COMPOSE` variable. When `backend/.env.prod.local` exists, it must be one of them, after `backend/.env`.

**CI**: on **Enable**, rename the `backend` service to `backend_a` in the `up` and `exec` commands of the PHPStan job in `.github/workflows/deploy.yml`, which would otherwise fail and block every deploy; on **Revert**, rename it back to `backend`.

---

## Step 9 - Update `infra/first-deploy.sh`

It only runs when the server is rebuilt from scratch, and never rolls: nothing is live in that scenario. Keep its structure; on **Enable** rename every `backend`/`frontend` it names (an `exec` migration, for example) to `backend_a`/`frontend_a`, and on **Revert** back. **Add** and **Remove** change nothing when it takes the service list from the compose config. In every change, update its comments and messages that state the instance count.

---

## Step 10 - Health endpoints

Rolling deploy needs `GET /api/health` on both services. On **Enable**, add whichever is missing. On **Revert**, the endpoints stay as a general liveness check unless the user asks to delete them. **Add** and **Remove** change nothing.

**Backend with API Platform** (no classic controllers) - skip the controller version below. `GET /api/health` is a non-entity resource, public (`PUBLIC_ACCESS` in `access_control`, no `security:` attribute, which would require `symfony/expression-language`):

- `src/ApiResource/Health.php`: `#[ApiResource(uriTemplate: '/health', operations: [new Get(formats: ['json'], provider: HealthProvider::class)])]`, with an identifier property `id = 'health'` and `status = 'ok'`; add `json: ['application/json']` to `formats` in `config/packages/api_platform.yaml`.
- `src/State/HealthProvider.php`: implements `ProviderInterface`, calls the repository below and throws `ServiceUnavailableHttpException` (503) when the ping fails.
- `src/Repository/HealthRepository.php`: as below.
- The backend image's compose healthcheck calls `http://localhost/api/health`: FrankenPHP's default healthcheck targets the Caddy admin API, not the app.

**Backend without API Platform** - `GET /api/health`, no auth, `200 {"status":"ok"}` after a DB ping, `503 {"status":"error","message":...}` otherwise. Follow the project's "raw SQL never in services" convention (`.context/coding-conventions/symfony.md`): the DB ping lives in a repository, not the service.

`backend/src/Repository/HealthRepository.php`:
```php
<?php

declare(strict_types=1);

namespace App\Repository;

use Doctrine\DBAL\Connection;
use Throwable;

class HealthRepository
{
	public function __construct(
		private Connection $connection,
	) {
	}

	public function pingDatabase(): bool
	{
		try {
			$this->connection->executeQuery('SELECT 1');

			return true;
		} catch (Throwable) {
			return false;
		}
	}
}
```

`backend/src/Service/HealthService.php`:
```php
<?php

declare(strict_types=1);

namespace App\Service;

use App\Repository\HealthRepository;

class HealthService
{
	public function __construct(
		private HealthRepository $healthRepository,
	) {
	}

	public function isDatabaseHealthy(): bool
	{
		return $this->healthRepository->pingDatabase();
	}
}
```

`backend/src/Controller/HealthController.php`:
```php
<?php

declare(strict_types=1);

namespace App\Controller;

use App\Service\HealthService;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\Routing\Attribute\Route;

#[Route('/api/health')]
class HealthController extends AbstractController
{
	public function __construct(
		private HealthService $healthService,
	) {
	}

	#[Route('', methods: ['GET'])]
	public function check(): JsonResponse
	{
		if (!$this->healthService->isDatabaseHealthy()) {
			return $this->json([
				'status' => 'error',
				'message' => 'Database connection failed.',
			], Response::HTTP_SERVICE_UNAVAILABLE);
		}

		return $this->json(['status' => 'ok']);
	}
}
```

If the project has a global request listener guarding a route prefix (for example an admin-secret check on `/api/admin/*`), verify it does **not** match `/api/health`.

**Frontend** - `GET /api/health`, always `200 {"status":"ok"}` once the process is up (liveness only):

`frontend/src/app/api/health/route.ts`:
```ts
import { NextResponse } from "next/server";

export async function GET() {
	return NextResponse.json({ status: "ok" });
}
```

---

## Step 11 - Update the port registry on the server

Each line is `<port>  <domain>`, each section (`FRONTENDS` / `BACKENDS`) sorted ascending by port. The suffix is the instance's position for that domain: none for the first, then `(2nd)`, `(3rd)`, `(4th)`... (for example `3010  example.com (2nd)`).

**You (the agent) run these edits yourself via `ssh contabo`**: this shared coordination file is part of this command's workflow, not a gated remote action.

- **Enable and Add**: the ports were confirmed in Step 3, so append one line per new instance:
	```bash
	ssh contabo "sed -i '/^<previous-port>  /a <new-port>  <domain> (<ordinal>)' /home/www/app.ports.txt"
	```
	`<previous-port>` is the line right before the new port in the section's ascending order.
- **Remove and Revert**: list the exact lines that will go (port, domain and suffix, for example `8008  <backend-domain> (2nd)`) and confirm them with the user - the only confirmation needed here. Then delete them, and renumber the suffixes of the surviving instances so they stay consecutive (a surviving `(3rd)` becomes `(2nd)`):
	```bash
	ssh contabo "sed -i '/^<port>  <domain>/d' /home/www/app.ports.txt"
	```

Show the resulting file to the user (for awareness, not as a gate):

```bash
ssh contabo "cat /home/www/app.ports.txt"
```

---

## Step 12 - Update `.context/infra.md` and the other mentions

Update every mention of the instance count, names or ports found in Step 1 that the steps above did not touch, following the wording rule at the top: comments and echo messages in the compose files and `deploy.sh`, `infra/nginx/setup.sh`, `.context/architecture.md`, and every command in `.context/infra.md` that names an instance (`exec backend_a ...` becomes `exec backend ...` on **Revert**, and back on **Enable**). Remove a pending `Rolling deploy:` line from `.context/progress-tracker.md` once it is done. Then make `.context/infra.md` describe the topology the files now implement, in the project's own words and values:

- **One instance**: one `backend` and one `frontend` with their ports, nginx proxying directly to them, and the build-before-swap deploy (build while the old containers serve, recreate the changed services, migrate, then update the worker).
- **Two or more instances**: the gotchas first - never add `build:` to an instance other than `_a` (two services building the same tag race), and the second instance of a domain is suffixed `(2nd)` in the server port registry; then the instance letters and ports per service, the `upstream` blocks with passive health checks (`max_fails=1 fail_timeout=5s`, `proxy_next_upstream error timeout`), and the rolling deploy (one instance at a time behind `/api/health`, migrations right after `backend_a` is healthy unless the entrypoint runs them, the workers recreated once after the backends). Note that local development runs only `_a`: `docker compose up postgres redis backend_a worker frontend_a`.

---

## Step 13 - Deploy

Tell the user the exact sequence. Do not run the push, the deploy, the nginx reload or the container removal yourself without confirmation: unlike the registry edit of Step 11, they touch the live site and its Git history.

1. Commit and push to `main`: GitHub Actions runs `infra/deploy.sh`, which applies the new sequence of Step 8 (including its one-time cleanup on **Enable** and **Revert**). It only rolls the services it lists, so every remaining instance must appear there for its port binding to apply.
2. **One-time nginx update**, by hand on the server:
	```bash
	ssh contabo
	cd /home/www/<project-slug>
	cp infra/nginx/<frontend-domain> /etc/nginx/sites-available/<frontend-domain>
	cp infra/nginx/<backend-domain> /etc/nginx/sites-available/<backend-domain>
	nginx -t && systemctl reload nginx
	```
3. **Remove only**: once nginx no longer lists them, delete the removed containers, which the rolling deploy leaves running:
	```bash
	ssh contabo "docker rm -f [project_slug]_backend_c [project_slug]_frontend_c"
	```
4. Verify: both domains load, `GET https://<frontend-domain>/api/health` and `GET https://<backend-domain>/api/health` return `200` (whenever the endpoints exist), the worker runs (`docker ps`), no removed container is left, and the port check of Step 6 lists nothing for the app.

---

## Step 14 - Report

Summarize: the change (**Enable**, **Add**, **Remove** or **Revert**), the instance count before and after, the ports added or freed in the registry, the files changed, and the manual steps of Step 13 the user still has to run. On **Enable** and **Revert**, remind them to delete the one-time `docker rm -f` lines of `deploy.sh` once the first deploy succeeded.
