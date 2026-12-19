# Symfony

### Repositories, domain objects, and services

Keep each responsibility with the object that owns it:

- **Repositories** own Doctrine reads and queries. They return entities or projections; they do not decide domain state transitions.
- **Entities and value objects** enforce invariants over their own state. Give them intention-revealing methods such as `withdraw()` or `publish()` rather than making callers inspect values, branch on them, and update them through setters. Getters remain appropriate for reading; avoid caller-side getter/check/setter sequences that duplicate a rule outside its owner.
- **Application services** coordinate a use case: load objects through repositories, invoke their domain methods, coordinate multiple objects or external systems, and manage transaction/persistence boundaries such as `persist()` and `flush()`. They are not a catch-all for rules an entity can enforce itself.
- A **domain service** is appropriate for a domain rule that genuinely spans multiple objects and has no natural owner. Keep it focused; do not create one just to move a conditional out of a controller.
- Never put `createQueryBuilder`, `findBy`, raw SQL, or `getRepository` inside a service. **Always inject repositories via the constructor** - never `$this->em->getRepository(Foo::class)`.
- Do not make entities query repositories, flush, or call external systems. When concurrent updates could violate an invariant, protect the use case with the appropriate transaction and locking strategy as well; an entity method alone does not prevent a database race.

```php
// ❌ wrong - the caller owns the account's rule and transition
if ($account->getBalanceCents() >= $amountCents) {
    $account->setBalanceCents($account->getBalanceCents() - $amountCents);
}

// ✅ correct - the account protects and changes its own state
$account->withdraw($amountCents);
```

```php
final class Account
{
    public function __construct(private int $balanceCents) {}

    public function withdraw(int $amountCents): void
    {
        if ($amountCents <= 0) {
            throw new \InvalidArgumentException('Amount must be greater than zero.');
        }

        if ($this->balanceCents < $amountCents) {
            throw new \DomainException('Insufficient funds.');
        }

        $this->balanceCents -= $amountCents;
    }
}
```

The application service still coordinates loading and persistence; it delegates the decision to the account:

```php
$account = $this->accountRepository->get($accountId);
$account->withdraw($amountCents);
$this->entityManager->flush();
```

```php
// ❌ wrong - query in the service
class OrderService
{
    public function getPendingOrders(): array
    {
        return $this->em->createQueryBuilder()
            ->select('o')
            ->from(Order::class, 'o')
            ->where('o.status = :status')
            ->setParameter('status', 'pending')
            ->getQuery()
            ->getResult()
        ;
    }
}

// ✅ correct - query in the repository
class OrderRepository extends ServiceEntityRepository
{
    public function findPending(): array
    {
        return $this->createQueryBuilder('o')
            ->where('o.status = :status')
            ->setParameter('status', 'pending')
            ->getQuery()
            ->getResult()
        ;
    }
}
```

### `src/` layout - where each class lives

One folder per kind of class, never a catch-all. `tests/` mirrors `src/`, unit and functional tests alike: the test of `src/<path>/<Name>.php` is `tests/<path>/<Name>Test.php` (`tests/Service/FooServiceTest.php`, `tests/Controller/FooControllerTest.php`). A functional test of an API Platform resource sits in the mirror of its entity, named after what it checks (`tests/Entity/UserApiSecurityTest.php`). No `tests/Unit/` or `tests/Functional/` split: the base class (`TestCase`, `KernelTestCase`, `WebTestCase`) says what kind of test it is. An existing project with another layout (for example that split) keeps it and records it in the `## Testing` section of `.context/architecture.md`: moving every test is a refactor of its own, never a side effect of a feature. Modeled on the reference Symfony projects: an API Platform JSON API and a server-rendered Twig app.

| Folder | Holds | API (JSON) | Twig fullstack |
| --- | --- | :-: | :-: |
| `Entity/` (+ `Entity/Trait/`) | Doctrine entities; shared behavior in traits. In an API project they also carry `#[ApiResource]` | yes | yes |
| `Repository/` (+ `Repository/Trait/`) | Every Doctrine query | yes | yes |
| `Service/` | Use-case orchestration and cross-object domain services, `*Service` classes only (see "Service naming" and "Services - group them by domain") | yes | yes |
| `Controller/` | Thin controllers; `Controller/Admin/` for back-office CRUD, `Controller/Api/` for JSON endpoints | yes | yes |
| `Dto/` | Shared input/output value types used by several unrelated classes | yes | yes |
| `Enum/` | PHP backed enums | yes | yes |
| `Exception/` | Domain and integration exceptions | yes | yes |
| `EventListener/` / `EventSubscriber/` | Kernel, security, and Doctrine event reactions | yes | yes |
| `Security/` | Auth-adjacent classes not owned by a bundle (authenticator, throttling handler) | yes | yes |
| `Validator/Constraints/` | Custom validation constraints and their validators | yes | yes |
| `Command/` | Thin console commands | yes | yes |
| `ApiResource/` | Non-entity API Platform resources (custom read models) | yes | - |
| `State/` | API Platform state providers and processors | yes | - |
| `Doctrine/` (+ `Doctrine/Filter/`) | ORM query extensions and filters shared across resources (user scoping, search filters) | yes | - |
| `Message/` + `MessageHandler/` | Messenger messages and their handlers (async work) | yes | optional |
| `Form/Type/` | Custom form types | - | yes |
| `Twig/` | Twig extensions and runtime classes | - | yes |
| `Serializer/` | Normalizers (search-index or export shaping) | - | optional |
| `Exporter/` | File export logic (spreadsheets), one class per export plus a shared abstract/interface | - | optional |
| `Contract/` | Interfaces shared across layers | - | optional |
| `Component/` | Custom HTTP components (e.g. an XML response class) | - | optional |

Rules:

- A class goes in the folder of what it **is**, not what it is used by. A processor is `State/`, a query extension is `Doctrine/`, a helper that only talks to the terminal stays in its `Command/`.
- Create a folder only when its first class exists; never an empty folder or placeholder file to "complete the set".
- In an API project there is no Twig, no form layer, and no admin UI; if one is added later, extend the architecture document and add the matching convention files.

### Controllers - thin, no business logic

> These controller rules apply only to a project that does not use API Platform. A project that chose "API Platform only" at `/architecture` has no classic controllers at all: every endpoint is an API Platform operation (see its architecture Key Invariants).

Controllers are HTTP adapters: they map the request to a use case and map its result to an HTTP response. They must not implement domain rules or decide whether an entity may change state.

Keep the extraction aligned with responsibility: domain behavior goes on the object that owns the state; repositories handle queries; application services coordinate the use case; DTOs and normalizers shape the response. Do not move every branch or transformation into a generic service merely to keep the controller short.

### Controllers - never use `private` methods

**Controller classes must never declare `private` methods.** A controller action must stay a single public method that only calls into injectable classes (service, repository, normalizer, ...). If an action needs a helper step, that step is logic that belongs in a dedicated, injectable class - not a private method on the controller.

- ❌ No `private function` (or `protected function`, for the same reason) anywhere in a controller class.
- ✅ Extract the logic to whichever class owns that responsibility - an entity/value object for its invariant, an **application service** for use-case coordination, a **repository** for queries, or a **normalizer**/DTO for response shaping - and inject it into the action.

```php
// ❌ wrong - private helper method in the controller
class OrderController extends AbstractController
{
    #[Route('/orders/{id}/summary', methods: ['GET'])]
    public function summary(Order $order): Response
    {
        return $this->json($this->buildSummary($order));
    }

    private function buildSummary(Order $order): array
    {
        // ... transformation logic ...
    }
}

// ✅ correct - helper logic moved to a dedicated injectable class
class OrderController extends AbstractController
{
    #[Route('/orders/{id}/summary', methods: ['GET'])]
    public function summary(Order $order, OrderService $orderService): Response
    {
        return $this->json($orderService->buildSummary($order));
    }
}
```

### Controllers - one per resource, one public method per route

**A controller groups the endpoints of one resource: `ProjectController` holds `list`, `create`, `show`, `update` and `delete`.** Never create one class per route (`ListProjectsController`, `CreateProjectController`, `DeleteProjectController`, ...) and never use invokable single-action controllers for CRUD-style endpoints.

- ✅ One controller per resource, one public method per route, each method named after its verb (`list`, `create`, `show`, `update`, `delete`, `send`, ...).
- ✅ Split a resource into several controllers **by concern**, never by verb, only when one class would exceed about 8 actions (for example `CampaignController` for CRUD, `CampaignLifecycleController` for send/pause/resume, `CampaignStatsController` for statistics).
- ✅ Group routes of different families only when they belong to the same resource AND share the same firewall, authentication, and response type. A public JSON API, HTML pages, tracking pixels, and webhooks stay in separate controllers.
- ✅ Dependencies are injected as **action arguments**, not through the constructor, so no action drags in services it does not use. A constructor is acceptable only for configuration genuinely shared by every action of the class (a bound secret, a rate limiter factory).
- ✅ Write the full path on each `#[Route]`. Use a class-level `#[Route]` prefix only when every action shares both the path prefix and the same `requirements`.
- ✅ Keep route parameter names and `requirements` exactly as the code that reads them expects (a listener may key on `projectId`).
- ❌ No `private`/`protected` helpers to share code between actions (see the rule above): shared logic goes to an injectable class.

Route names are generated from the class and method: regrouping renames them. That is harmless when nothing generates URLs by name; check before regrouping, and verify the rest of the routing is unchanged by diffing `bin/console debug:router --format=json` before and after.

```php
// ❌ wrong - one class per route
final class ListProjectsController extends AbstractController { public function __invoke(...): Response {} }
final class CreateProjectController extends AbstractController { public function __invoke(...): Response {} }

// ✅ correct - one controller for the resource
class ProjectController extends AbstractController
{
    #[Route('/api/projects', methods: ['GET'])]
    public function list(ProjectService $projectService): Response {}

    #[Route('/api/projects', methods: ['POST'])]
    public function create(#[MapRequestPayload] CreateProjectInput $input, ProjectService $projectService): Response {}
}
```

### DTOs and value types - colocate with their owner, never a reverse dependency

A DTO/normalizer output type describing what one service or one class returns is defined in that service's/class's own file (or a file named after it), not centralized in a shared `Dto`/`Type`-style file that then has to `use` the service/class it describes to shape itself. That inverts the dependency: the shared file is meant to be a leaf other classes depend on, not something that itself depends on the service it types. A shared DTO folder is fine for types genuinely used by several unrelated services (e.g. a generic paginated-list wrapper) - not for a type that only ever describes one service's output.

### Commands - thin, same responsibility boundaries as controllers

Console commands are CLI adapters. Keep option/argument parsing, `SymfonyStyle` output formatting, and exit-code selection in the command. Put an invariant or state transition on the domain object that owns it; use an application service to coordinate a reusable use case. Unlike controllers, a command may have private methods for CLI-only work. Do not create a service merely to move code out of a command.

```php
// ❌ wrong - parsing, batching, and persistence all live in the command
class ImportProductsCommand extends Command
{
    protected function execute(InputInterface $input, OutputInterface $output): int
    {
        $rows = array_map('str_getcsv', file((string) $input->getArgument('csv-path')));
        foreach ($rows as $row) {
            $product = new Product();
            // ... mapping, validation, persist ...
        }
        $this->em->flush();
    }
}

// ✅ correct - command maps CLI input to a use case and renders progress;
// domain objects still enforce their own invariants during the import
class ImportProductsCommand extends Command
{
    public function __construct(private readonly ProductImportService $productImportService)
    {
        parent::__construct();
    }

    protected function execute(InputInterface $input, OutputInterface $output): int
    {
        $io = new SymfonyStyle($input, $output);
        $stats = $this->productImportService->importFromCsv((string) $input->getArgument('csv-path'));
        $io->success(sprintf('%d imported, %d errors', $stats['imported'], $stats['errors']));
        return $stats['errors'] > 0 ? Command::FAILURE : Command::SUCCESS;
    }
}
```

### Service naming

Use `src/Service/` for focused application services, domain services, and established integration services such as `EmailService`; name those classes and files `*Service`. Do not put an entity rule, query, parser, or external client there just to satisfy the suffix convention. Place other responsibilities in their own kind-of-class folder of the `src/` layout table, or the location defined by `.context/architecture.md`. A family of business rules or strategies (an interface with its implementations, pure calculation rules) belongs in its own domain folder of `src/` (for example `src/Access/`), declared in `.context/architecture.md`, not in `Service/` with a forced suffix and not in a catch-all folder.

### Services - group them by domain once there is volume

A flat `src/Service/` stops being navigable fast: past about 15 services, or as soon as 3 services share a domain, group them in subfolders. Do not wait for a late clean-up: once a domain folder exists, every new service of that domain goes straight into it.

- **The folder is a business domain, not a kind of class**: `Service/Campaign/`, `Service/Subscriber/`, `Service/Import/`, `Service/Tracking/`. An external system or an integration is a domain too (`Service/Ses/`, `Service/Mailwizz/`).
- **One level only**: `Service/<Domain>/FooService.php`, namespace `App\Service\<Domain>`. No `Service/Campaign/Delivery/`; if a domain is too big for one folder, split it into two domains.
- **A service lives in the domain of the use case it serves**, not where its first caller happens to be. Services that serve no single domain (secret encryption, entity validation, the current user) go in `Service/Shared/`, never in a domain by default.
- **Keep the class names and the `*Service` suffix** (`CampaignService` stays `CampaignService` in `Service/Campaign/`): grouping moves classes, it never renames them.
- **Tests mirror**: `tests/Service/Campaign/CampaignServiceTest.php` for `src/Service/Campaign/CampaignService.php`.
- **Regrouping existing services is a pure refactor, in its own change** (never mixed with a feature): `git mv`, update the namespaces, the `use` statements and any explicit service id in `config/services.yaml`, change no behavior, and prove it with `lint:container`, the static analysis and the whole test suite.

### Email sending - always via EmailService

All emails must be sent through `EmailService`, never directly via `MailerInterface`, `SesClient`, or any other transport. This service is an external integration boundary, not a general home for unrelated domain rules. Add a dedicated method for each new email type, with its own Twig template in `templates/emails/`.

```php
// ❌ wrong
$this->mailer->send($email);

// ✅ correct
$this->emailService->sendBackupError($subject, $detail);
```

**⚠️ Every email is sent under the app name, never a bare address.** The sender is `new Address($from, $this->appName)` (`%app.name%` = `APP_NAME`, e.g. `ReplyFlow <replyflow@example.com>`), built in ONE private `sender()` helper of `EmailService` that every method uses, whatever its sender address variable (`MAILER_FROM` or a dedicated one such as `PASSWORD_RESET_MAIL_FROM`). The inbox then shows the product name, not `replyflow@...`. A test of each email asserts `getFrom()[0]->getName()` equals `APP_NAME`.

```php
// ❌ wrong - the inbox shows the bare address
->from($this->mailerFrom)

// ✅ correct - the inbox shows the app name
->from($this->sender($this->mailerFrom))

private function sender(string $address): Address
{
	return new Address($address, $this->appName);
}
```

### EasyAdmin actions - one `reorder()` per zone

Applies when the project uses EasyAdminBundle.

**Rule: never put row actions and header buttons in the same `reorder()` call. Write one `reorder()` call per zone, each preceded by a comment naming its zone.** Why: one call mixing zones reads as if these actions were rendered together.

Where an action is rendered depends only on how it is created, never on `reorder()`:

| Created with | Zone |
|---|---|
| `Action::new(...)` alone (the default) | Row action, in every row (like `Action::EDIT`) |
| `->createAsGlobalAction()` | Header button, after the Filters button (like `Action::NEW`) |
| `->createAsBatchAction()` | Batch action, shown when rows are checked |

EasyAdmin keeps all of them in a single list per page and splits them by zone when rendering, so `reorder()` only sets the order inside each zone. Actions left out of a `reorder()` call keep their relative order after the listed ones, so separate calls never undo each other.

```php
// ❌ wrong - row actions and header buttons in one list
->reorder(Crud::PAGE_INDEX, [
	Action::EDIT,
	'viewOnFront',
	'export',
	Action::NEW,
])

// ✅ correct - one call per zone
// Row actions
->reorder(Crud::PAGE_INDEX, [
	Action::EDIT,
	'viewOnFront',
])
// Header buttons
->reorder(Crud::PAGE_INDEX, [
	'export',
	Action::NEW,
])
```

### Entity conventions

- **Money**: all money values stored as **integers (cents)** - never floats.
- **Timestamps**: `createdAt` / `updatedAt` on all entities - set via `#[ORM\PrePersist]` and `#[ORM\PreUpdate]`; the entity class **must** carry `#[ORM\HasLifecycleCallbacks]`.
- **Property names**: camelCase, as Symfony's own conventions require, entity properties included; Doctrine's naming strategy maps them to snake_case columns in the database. An existing project that already uses snake_case properties keeps them, consistently.
- Invariants and state transitions: see "Repositories, domain objects, and services".

### Migrations

After generating a migration with `doctrine:migrations:diff`, always remove the auto-generated comments before committing:
- The `/** Auto-generated Migration: Please modify to your needs! */` docblock on the class
- The `// this up() migration is auto-generated, please modify it to your needs` inline comments in `up()` and `down()`

### API Platform - routes MUST use kebab-case, never underscores

**Every API route/URI segment MUST use kebab-case (`-`). Underscores in a URI path are a hard error, no exceptions.** This applies to `uriTemplate`, custom operation paths, and any `#[Route]` used for an API endpoint.

- ✅ `/order-items`, `/payment-methods`, `/api/webhook-backup`
- ❌ `/order_items`, `/payment_methods`, `/api/webhook_backup`

This is independent from PHP property naming (see the Entity conventions above) - only the **URI itself** is affected. Property/field names in the request or response body follow the project's serialization convention, not this rule.

**Before adding or editing any `#[ApiResource]` operation or `#[Route]` on an API controller, check the URI for underscores.** A reviewer must reject the route on sight if one is found - this is not a style nitpick, it's a project-wide contract with the frontend and any external consumer of the API.

### Idempotent endpoints - payment and order mutations

Any endpoint that triggers a **non-repeatable side effect** (charging a card, creating an order, sending a payment to a PSP) **MUST be idempotent**. A retried request (double-click, network timeout, client auto-retry) must produce the same result as the first request - never a second charge, a second order, a second email.

- The client sends an **idempotency key** (UUID generated once per user action, e.g. on button click) in a header (`Idempotency-Key`).
- The server checks the key **before** processing: if it has already been seen, return the stored result of the original request instead of re-executing the side effect.
- Store the key alongside the operation's result (dedicated table or column), scoped to the resource/user, with a reasonable expiry.
- **Never rely on the frontend disabling the button as the only protection** - it helps UX, but the guarantee must live server-side, since a slow network, a retry, or a direct API call bypasses it.

```php
// ❌ wrong - no idempotency check, every call charges the card
#[Route('/payment', methods: ['POST'])]
public function pay(Request $request, PaymentService $paymentService): Response
{
    $result = $paymentService->charge($request->toArray());
    return $this->json($result);
}

// ✅ correct - idempotency key checked before the side effect
#[Route('/payment', methods: ['POST'])]
public function pay(Request $request, PaymentService $paymentService): Response
{
    $idempotencyKey = $request->headers->get('Idempotency-Key');
    if (!$idempotencyKey) {
        throw new BadRequestHttpException('Missing Idempotency-Key header.');
    }

    $result = $paymentService->chargeIdempotent($idempotencyKey, $request->toArray());
    return $this->json($result);
}
```

---

## Runtime - FrankenPHP

The backend runs on **FrankenPHP** (`dunglas/frankenphp`), a Caddy-based PHP application server: one process serves HTTP and runs PHP, so there is no PHP-FPM, no separate nginx or supervisord inside the container, and no `fastcgi_pass`.

- The backend `Dockerfile` is multi-stage on the FrankenPHP image (a shared base, a dev target with bind mounts and Xdebug-style tooling, and an immutable prod target). PHP extensions are installed with `install-php-extensions`.
- Server config lives in `frankenphp/`: `Caddyfile` (site, compression, headers), `conf.d/` (PHP ini overrides, shared plus dev and prod), and `docker-entrypoint.sh` (waits for the database, applies migrations, heals directory ownership, then starts FrankenPHP).
- Code must be safe for a long-lived process: no state kept in static properties or globals between requests, services stay stateless or implement Symfony's reset mechanism, and nothing opened per request is left open. See `performance/symfony.md`.
- A host-level nginx or load balancer in front of the container proxies HTTP to it (`proxy_pass`), never FastCGI.

## Testing

- **PHPUnit** (or the tool recorded in `## Testing` of `.context/architecture.md`) for unit and functional tests. Tests in `/backend/tests/`.
- Unit tests for **services** and **domain logic**; repository tests against the test database when a query carries a business rule.
- Functional tests for **API endpoints** that carry business rules or access control.
- ✅ Test (TDD): services, domain rules, state processors/providers, security filters/voters/listeners, validators with business rules, and bug fixes. ❌ Skip: simple CRUD, getters/setters, serialization groups, config files, generated code, migrations (verify by running them).
- **Clear the test cache with the console, never `rm`**: after adding, renaming or removing an API resource, route or service, run `php bin/console cache:clear --env=test` inside the container before the functional tests. A plain `cache:clear` only clears the dev cache, and `rm -rf var/cache` from the host triggers permission prompts that stall autonomous runs.
- **The TDD loop is MANDATORY** for the ✅ list (`.context/coding-conventions/tdd.md`): the tests of one acceptance criterion, minimum code, refactor, next criterion. Use `WebTestCase` for API/page functional tests, fakes for ports, and real objects for entities.

### Run PHPUnit and PHPStan through `bin/native.sh` when the code is bind-mounted

Applies when the backend runs in a container with its code bind-mounted from the host. On Docker Desktop for Windows that mount goes through a slow file share, and Symfony reads many files on every kernel boot (the test environment boots once per test): PHPUnit runs about 40 times slower there, PHPStan about 10 times. So every PHPUnit and PHPStan run goes through `bin/native.sh`, which runs the command on a native copy of the backend inside the container. Frontend tools are not concerned: Jest keeps its own cache and is no faster on a copy.

- ❌ `docker compose exec -T -e APP_ENV=test backend php bin/phpunit tests/Unit/FooTest.php`
- ✅ `docker compose exec -T -e APP_ENV=test backend sh bin/native.sh php bin/phpunit tests/Unit/FooTest.php --no-coverage`
- ✅ PHPStan: `docker compose exec -T backend sh bin/native.sh sh -c "APP_ENV=dev php bin/console cache:warmup -q && composer phpstan"`. The Symfony extension reads the compiled dev container, which the copy must build first.
- Call it as `sh bin/native.sh ...`: no executable bit needed on Windows. Keep the `.sh` extension: the starter's `.gitattributes` (`*.sh text eol=lf`) keeps it LF in every checkout, while a file without it gets CRLF from `core.autocrlf` in a new worktree, and `sh` refuses it.
- Never run PHPUnit or PHPStan on the bind mount directly. The `Test command:` and `Typecheck command:` of `.context/project-settings.md` and the `## Testing` commands of `.context/architecture.md` use this form.

`backend/bin/native.sh` (committed; the container's service name varies per project):

```sh
#!/bin/sh
# Runs a command on a native copy of the backend, inside its container.
#
# On Docker Desktop for Windows, bind-mounted code is served through a slow file share. Symfony reads many
# files on every kernel boot (and the test environment boots once per test), so the PHPUnit suite runs about
# 40 times faster on a copy in the container's own filesystem.
# Usage, from the backend directory in the container: sh bin/native.sh <command> [args...]
set -eu

source_dir=$(cd "$(dirname "$0")/.." && pwd)
copy_dir=/tmp/native-copy

# Two runs at once would overwrite each other's copy.
exec 9>"$copy_dir.lock"
flock 9

mkdir -p "$copy_dir"

# Sources are copied fresh on every run, so deleted files disappear. var/ (the warm Symfony cache) and vendor/
# are kept between runs.
find "$copy_dir" -mindepth 1 -maxdepth 1 ! -name var ! -name vendor -exec rm -rf {} +
tar -C "$source_dir" --exclude=./var --exclude=./vendor -cf - . | tar -C "$copy_dir" -xf -

# vendor/ already lives in a fast container volume, but Composer's autoloader maps the app's classes relative
# to it, so it must sit inside the copy (a symlink would load the code from the share again). It is copied
# again only when composer.lock changed.
if ! cmp -s "$source_dir/composer.lock" "$copy_dir/vendor/.native-lock"; then
	rm -rf "$copy_dir/vendor"
	cp -a "$source_dir/vendor" "$copy_dir/vendor"
	cp "$source_dir/composer.lock" "$copy_dir/vendor/.native-lock"
fi

cd "$copy_dir"
"$@"
```

---

## Quick Reference

| You're about to... | Instead |
|---|---|
| Query the DB from a service | Put the query in the repository |
| Put a state processor, query extension, DTO, or enum in `src/Service/` | Use `State/`, `Doctrine/`, `Dto/`, `Enum/` - see the `src/` layout table |
| Put an entity's invariant in a generic service | Add an intention-revealing method to the entity/value object that owns the state |
| Coordinate a use case across repositories, objects, or external systems | Use a focused application service; let domain objects enforce their own invariants |
| `$this->em->getRepository(Foo::class)` | Inject the repository via constructor |
| Add a service to a flat `src/Service/` that already has ~15 classes, or a third service of one domain beside unrelated ones | Create or extend the `Service/<Domain>/` folder (cross-domain helpers in `Service/Shared/`), one level deep, names unchanged |
| Put a non-service class in `src/Service/` to satisfy its naming rule | Place it according to its actual responsibility and the project architecture |
| Add a `private`/`protected` method to a controller | Extract it to the domain object, application service, repository, or normalizer that owns the work |
| Add a controller class for a single route (`CreateFooController`) | Add a method to the resource's controller (`FooController::create`); split a resource by concern only past ~8 actions |
| Add a new user-scoped API resource | Implement `UserScopedInterface` (`getUserPath()`); `CurrentUserScopeExtension` scopes it automatically |
| Call `find()` / `findAll()` / `findBy()` / `findOneBy()` on a user-scoped repository | Use `findOwned()` / the scoped list method; those finders throw `LogicException`. Trusted user-less callers use `findForSystemUse()` |
| Mix row actions and header buttons in one EasyAdmin `reorder()` | One `reorder()` call per zone, each with a comment naming it |
| Run `php bin/phpunit` or `composer phpstan` on bind-mounted code | Run it through `sh bin/native.sh` (see *Run PHPUnit and PHPStan through `bin/native.sh`*) |

---

### Data isolation - user scoping

**Every user-scoped API resource MUST implement `App\Doctrine\UserScopedInterface`.** This is a security invariant, not a convenience: a single extension scopes every collection and item query for those resources to the authenticated user, so no resource needs a hand-written `andWhere()` and none can forget it.

Two classes live in `src/Doctrine/` (create them when the first user-scoped resource appears, from the pattern below - never re-author them per resource):

```php
<?php

namespace App\Doctrine;

interface UserScopedInterface
{
    /**
     * Dot-separated Doctrine association path, from the resource's root alias, to the `User` it belongs to:
     * "user" for a direct ManyToOne, "prestation.user" for user scoping derived through another entity.
     */
    public static function getUserPath(): string;
}
```

```php
<?php

namespace App\Doctrine;

use ApiPlatform\Doctrine\Orm\Extension\QueryCollectionExtensionInterface;
use ApiPlatform\Doctrine\Orm\Extension\QueryItemExtensionInterface;
use ApiPlatform\Doctrine\Orm\Util\QueryNameGeneratorInterface;
use ApiPlatform\Metadata\Operation;
use App\Entity\User;
use Doctrine\ORM\QueryBuilder;
use Symfony\Bundle\SecurityBundle\Security;

final class CurrentUserScopeExtension implements QueryCollectionExtensionInterface, QueryItemExtensionInterface
{
    public function __construct(
        private readonly Security $security,
    ) {}

    public function applyToCollection(QueryBuilder $queryBuilder, QueryNameGeneratorInterface $queryNameGenerator, string $resourceClass, ?Operation $operation = null, array $context = []): void
    {
        $this->addScopeFilter($queryBuilder, $queryNameGenerator, $resourceClass);
    }

    public function applyToItem(QueryBuilder $queryBuilder, QueryNameGeneratorInterface $queryNameGenerator, string $resourceClass, array $identifiers, ?Operation $operation = null, array $context = []): void
    {
        $this->addScopeFilter($queryBuilder, $queryNameGenerator, $resourceClass);
    }

    private function addScopeFilter(QueryBuilder $queryBuilder, QueryNameGeneratorInterface $queryNameGenerator, string $resourceClass): void
    {
        if (!is_a($resourceClass, UserScopedInterface::class, true)) {
            return;
        }

        $user = $this->security->getUser();

        if (!$user instanceof User) {
            // No authenticated user in this context - never leak rows, just yield an empty result.
            $queryBuilder->andWhere('1 = 0');

            return;
        }

        $alias = $queryBuilder->getRootAliases()[0];
        $segments = explode('.', $resourceClass::getUserPath());
        $lastSegment = array_key_last($segments);

        foreach ($segments as $index => $segment) {
            if ($index === $lastSegment) {
                $parameterName = $queryNameGenerator->generateParameterName('current_user');
                $queryBuilder
                    ->andWhere(\sprintf('%s.%s = :%s', $alias, $segment, $parameterName))
                    ->setParameter($parameterName, $user)
                ;

                return;
            }

            $joinAlias = $queryNameGenerator->generateJoinAlias($segment);
            $queryBuilder->join(\sprintf('%s.%s', $alias, $segment), $joinAlias);
            $alias = $joinAlias;
        }
    }
}
```

Adding a user-scoped resource means implementing the interface on its entity - nothing else:

```php
class Prestation implements UserScopedInterface
{
    public static function getUserPath(): string
    {
        return 'user';
    }
}
```

Rules:

- **Filter at the query level, never with a `security` expression checked after the fetch.** A row that is not the caller's never matches, so API Platform reports a plain `404` - never a `403` that would confirm the row exists under someone else's account.
- **No authenticated user means an empty result (`1 = 0`), never an unfiltered query.** The `access_control` firewall is the primary guard but it is configuration and can be misconfigured; the extension is the last line of defense at the data layer.
- Never hand-write an `andWhere('o.user = :user')` in a provider, repository, or controller for a user-scoped resource.
- A resource that needs a second user-scoping view (for example a client-facing list of the same records the practitioner is linked to through another path) gets its own narrow extension in `src/Doctrine/`, and the generic extension must explicitly skip that operation so the two filters never combine into an always-empty result. Never bend `getUserPath()` to serve two views.
- Cover the extension and each user-scoped resource's path under TDD with an in-memory SQLite `EntityManager` unit test (own row visible, other user's row absent, unauthenticated yields nothing).

#### Repositories of user-scoped entities - inherited unscoped finders must throw

The API Platform extension only protects API Platform operations. As soon as an entity is also loaded by a plain controller, service, listener, or Messenger handler, the repository's inherited Doctrine finders (`find()`, `findAll()`, `findBy()`, `findOneBy()`, and the magic `findOneByX()` / `findByX()` that route through them) return rows of every user, and nothing fails when someone calls them by mistake.

- ✅ Give every repository of a user-scoped entity one shared base class (for example `UserScopedRepository`) that exposes the scoped access methods (`findOwned($id)`, `findAllOwned...()`) and **overrides `find`, `findAll`, `findBy` and `findOneBy` to throw a `LogicException`** whose message points to `findOwned()`. Keep Doctrine's signatures and add the `@return` generics PHPStan needs.
- ✅ The scoped methods restrict every query to the authenticated user and match nothing (`1 = 0`) when there is none - never an unfiltered query. A row of another user is indistinguishable from an unknown one (`404`).
- ✅ A trusted caller that has no authenticated user (a Messenger handler or a webhook holding an id it read from its own data) uses one named method, `findForSystemUse($id)`, which calls `parent::find()`. It is the only unscoped read, and its docblock says it is for trusted, user-less callers only.
- ✅ A deliberately global query (for example a slug uniqueness check across all users) is a named repository method with a comment saying why it is not scoped; it must not go through the overridden finders.
- ❌ Never resolve a user-scoped entity through Symfony's implicit entity value resolver (`Foo $foo` action argument): it calls `find()` and would now fail with a `500`. Load it with the scoped method in the service.
- Cover the guard with a unit test: each overridden finder throws `LogicException`, `findForSystemUse()` still returns the entity, and the global query is not user-scoped.
