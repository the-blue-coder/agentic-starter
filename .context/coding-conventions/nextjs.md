# Next.js

### Server vs Client components - default to server

RSC flips the React model: **the server does the heavy work, the client handles interactivity only.**

- **Fetch data on the server.** Never fetch in a `useEffect` what you can `await` in a Server Component.
- **Keep client components small and leaf-level.** A `"use client"` boundary wraps only the interactive part.
- **Never leak server logic into the client.** DB queries, secret env vars, heavy business logic - server only.
- **Avoid unnecessary state.** If a value can be derived from server data or URL params, no `useState` needed.
- **Stream UI instead of blocking.** Use `<Suspense>` with `loading.tsx` or inline fallbacks.

**Default rule**: no interactivity → server. Needs interaction → `"use client"`.

Never add `"use client"` preemptively. Start server-side; only opt into client when required.

**Checklist - before adding `"use client"`:**

- [ ] Uses `useState`, `useEffect`, `useRef`, event handlers, or browser APIs? If no → stays on server.
- [ ] Can data fetching move to the nearest Server Component parent? If yes → do it.
- [ ] Is the boundary as narrow as possible? If no → extract the interactive part.
- [ ] Secret env vars or DB access visible? If yes → move to server.

### Authentication

- **The backend owns authentication** (Symfony with LexikJWTAuthenticationBundle; a project whose `.context/architecture.md` records another provider keeps it). The JWT lives only in an `HttpOnly`, `Secure`, `SameSite=Lax` cookie the backend sets: never read, decode, or store it in JavaScript (no `localStorage`, no cookie written by the client, no `Authorization` header built in the browser).
- Auth guard lives in one place, Next.js's request interception file (`src/proxy.ts`, or the name the installed version expects). It only checks that the session cookie is present and redirects; the API verifies the token on every request.
- Browser calls send the cookie (`credentials: "include"`, set once in `api.ts`); Server Components forward it in `server.ts`. A `401` sends the user to the login page (except from the login call itself, which is a form error).
- The signed-in user comes from the API (`GET /api/me`) through one `useSession` query, never from the token.

### Page titles - section-level metadata

**Every section must show `{Section} - {APP_NAME}` in the browser tab, never just `{APP_NAME}`.**

- The root layout sets a title **template**, not a static string: `` metadata.title = { default: APP_NAME, template: `%s - ${APP_NAME}` } ``. Never hardcode the app name as a plain string here - import `APP_NAME` from its constants file.
- Each top-level section under the dashboard route group (e.g. `dashboard/`, `settings/`, ...) that needs its own tab title gets a **thin Server Component `layout.tsx`** exporting `generateMetadata` - nothing else changes about how that section renders.
- **Reuse the existing sidebar nav translation key** for the title - never introduce a separate string. This keeps the tab title and the sidebar label in permanent sync and keeps the title localized for free.
- `generateMetadata` only works in a **Server Component**. If the section's layout currently does interactive work and is `"use client"`, split it: keep the interactive JSX in a sibling `*LayoutClient.tsx` client component, and reduce `layout.tsx` itself to a server wrapper that exports `generateMetadata` and renders `<XLayoutClient>{children}</XLayoutClient>`. This mirrors the existing `(dashboard)/layout.tsx` + `DashboardLayoutClient.tsx` split, one level deeper.
- Leaf pages inside a titled section need **no metadata of their own** - they inherit the section's title via the template.
- Transient pages with no real UI (e.g. a redirect-only page) do not need a section layout.

### ⚠️ Share image (`og:image`) - ONE static PNG for the whole site, at the app root

**The site has exactly ONE share image: the static file `src/app/opengraph-image.png` (1200x630), at the root of `src/app/`, next to `icon.svg`, `robots.ts` and `sitemap.ts`. NEVER create an `opengraph-image.*` or `twitter-image.*` file in a route segment, a route group or a page folder, NEVER create a per-page file that only re-exports it, and do NOT generate it with an `opengraph-image.tsx` (`ImageResponse`).**

- **Why a static PNG, not a `.tsx`:** the image is the same for every page (the logo mark and the wordmark) and the brand colors rarely change. A static file needs no code and no runtime rendering. **Whenever the brand colors, the logo or the app name change, re-export the PNG and replace the file in the SAME change** (from the design tool, or by rendering it once and saving it): it is a copy of the brand, so it goes stale silently otherwise. Check it by opening the file after the change. Use a generated `opengraph-image.tsx` ONLY if the owner explicitly asks for a per-page image that shows page data (for example the page title); record that decision in `ui-context.md`.
- **Why at the app root:** Next.js finds the file by its name and location. A file inside a route group gets a hashed route (`/opengraph-image-1ptsfv`), and a file inside `[locale]` gets a locale-prefixed one, so neither has a stable URL. At the app root it is always served at `/opengraph-image.png`. The proxy `matcher` already skips files with a `.png` extension, so the locale middleware never rewrites it.
- **Why pages name it in their metadata:** a page whose metadata sets `openGraph` (every public page does, for `og:url`) no longer inherits the app root's image file. So the one page metadata builder in `src/lib/utils.ts` (for example `buildPageMetadata`) always adds `openGraph.images` with the site image, from one constant in `src/lib/shared/constants.ts` (for example `OG_IMAGE = { path: "/opengraph-image.png", width: 1200, height: 630 }`). Never write the image path, width or height anywhere else.
- **A page that needs a different image** passes its own static image to the metadata builder (a file in `public/`). It never adds an `opengraph-image.*` file next to the page.
- **Check after any change:** `pnpm build`, `pnpm exec next start`, then `curl` the image URL (expect `200 image/png`) and each public page (expect exactly one `og:image` pointing to it).

### Loading gates - prevent content flash

**Screens must never render content until all async dependencies are fully resolved.** Rendering with partial/empty data causes a visible flash followed by a loading state, which is worse than showing a spinner from the start.

---

> ## ⛔ NEVER USE `isLoading` ON A CONDITIONAL QUERY - USE `isPending`
>
> Gate on "there is no data yet", never on a flag that is `false` while the query is disabled. In TanStack Query, `isLoading = isPending && isFetching`. When a query is disabled (e.g. while the session is still loading), `isFetching` is `false` → **`isLoading` is `false` even though there is no data yet** → your component sees an empty array and renders the empty state for one frame before the real data arrives.
>
> ```ts
> // ❌ WRONG - flashes empty state while query is disabled
> const { data, isLoading } = useQuery({ enabled: !!user, ... })
>
> // ✅ CORRECT - stays pending until data is actually available
> const { data, isPending: isLoading } = useQuery({ enabled: !!user, ... })
> ```
>
> **Every `useQuery` with an `enabled:` condition MUST alias `isPending` as `isLoading`. No exceptions.**

---

**The session trap**: `user` is `undefined` while the session query is still loading. This makes the `enabled:` flash bug above even more likely - always combine the `isPending` fix with the session's own pending gate.

**Rule**: every authenticated screen must include the session's pending state in its loading gate.

Gate a query on `user` only when it needs a value from it. The cookie already authenticates every other query, so it starts alongside the session query instead of waiting one round trip for it.

```ts
const { isPending: isSessionLoading, user } = useSession();

const { isPending: isLoadingA } = useQuery({ ... }); // runs in parallel with the session
const { isPending: isLoadingB } = useQuery({ enabled: !!user, ... }); // needs a value from user

// Correct - session + all queries
const isLoading = isSessionLoading || isLoadingA || isLoadingB;
```

```tsx
// Component gate - one check, no partial renders
if (isLoading) return <LoadingSpinner />;
return <ActualContent />;
```

- Never render a page or card with empty/default data while real data is in flight.
- A single top-level `if (isLoading)` guard is enough - no need for skeleton states in each sub-component.

### Cache invalidation - cross-domain query keys

---

> ## ⛔ A QUERY THAT EMBEDS DATA FROM ANOTHER DOMAIN GOES STALE WHEN THAT DOMAIN MUTATES - INVALIDATE BOTH
>
> TanStack Query caches each `queryKey` independently with a non-zero `staleTime` (see `useQueryProvider`). If endpoint A's response embeds a value that actually lives in domain B (a name, a preference, a derived total, a setting...), then mutating B through B's hook does **not** refresh A's cache - the user sees stale data until the TTL lapses or they hard-reload (F5).
>
> Typical shape this bug takes: a settings/profile mutation only invalidates its own `queryKey`, while some other aggregate/detail endpoint embeds one of the fields it just changed (a display preference, a denormalized name, a snapshot rate...). The user changes the setting, navigates back to the screen that embeds it, and sees the old value until F5.
>
> ```ts
> // ❌ WRONG - only invalidates this hook's own domain
> const updateMutation = useMutation({
>   mutationFn: updateProfile,
>   onSuccess: () => {
>     queryClient.invalidateQueries({ queryKey: QUERY_KEY }); // ["profile"]
>   },
> });
>
> // ✅ CORRECT - also invalidates every cache that embeds this domain's data
> const updateMutation = useMutation({
>   mutationFn: updateProfile,
>   onSuccess: () => {
>     queryClient.invalidateQueries({ queryKey: QUERY_KEY });
>     // <Aggregate> embeds profile-derived fields (e.g. display preferences, denormalized names) - it goes stale too
>     queryClient.invalidateQueries({ queryKey: AGGREGATE_QUERY_KEY_PREFIX }); // prefix match, all ids
>   },
> });
> ```
>
> **Before writing or reviewing ANY mutation's `onSuccess`, ask: "which OTHER endpoints' responses embed a field this mutation can change?" Trace it through the backend serializer/service, not just the frontend type - embedding is often invisible from the type alone (a service can reach into a related entity and inline its name/preference into a response without that relation showing up in the DTO). Invalidate every one of them. No exceptions.**

---

- Export a **prefix** alongside every parametrized `queryKey` factory (e.g. `AGGREGATE_QUERY_KEY_PREFIX = ["aggregate"]` next to `aggregateQueryKey = (id) => [...AGGREGATE_QUERY_KEY_PREFIX, id]`) so cross-domain invalidation can target *all* instances with `invalidateQueries({ queryKey: PREFIX })` (TanStack Query prefix-matches by default) without knowing every concrete id.
- This is **not** limited to settings/profile screens - it applies to renames of denormalized entity names embedded elsewhere, rate/price changes embedded in computed totals, and parent-record edits embedded in derived/aggregate views. Whenever you add a new field to a serialized response by reaching into another entity, you are creating a new cross-domain dependency - update the owning mutation's invalidation list in the same change.

### i18n - file locations

| File / dir | Purpose |
| --- | --- |
| `src/lib/i18n.ts` | next-intl config in one file - `defineRouting` (locales, defaultLocale), `createNavigation` (exports `Link`, `redirect`, `usePathname`, `useRouter`), and `getRequestConfig` (server-side locale + message loading) |
| `src/i18n/en.json`, `src/i18n/fr.json` | Translation files, one per locale |

- `next.config.ts` points the next-intl plugin at `./src/lib/i18n.ts`.
- Dynamic import path: `` `../i18n/${locale}.json` `` (relative from `src/lib/i18n.ts`).
- Never put message files in `public/` or outside `src/i18n/`.
- Always import `Link`, `usePathname`, `useRouter`, `redirect` from `@/lib/i18n` - never from `next/link` or `next/navigation` in components that need locale awareness.

### ⚠️ Hook/Component Split - THE MOST CRITICAL RULE

**Every component with logic/state MUST call `use[ComponentName]`.** No exceptions for complex components.

- **Hook** (`use[ComponentName]`) contains **ALL** of:
	- `useState`, `useRef`, `useRouter`, `usePathname`, `useCallback`, `useMemo`
	- All handlers (`handleX`, `onX`)
	- All derived `const` values (e.g. `const isActive = item.status === "active"`)
	- All local constants and computed values
- **Component** contains **ONLY**:
	- The `use[ComponentName]` call
	- `useEffect` calls (stay in the component, NOT the hook) - each one a **one-liner** that calls a hook handler (see "Effects" below)
	- Early returns (`if (!isOpen) { return null; }`)
	- The JSX `return`
- **Every `useEffect` MUST have a `//` comment on the line above** explaining its intent. A bare `useEffect` with no comment is a convention violation.
- **Derived values include class names**: a class-name lookup or ternary driven by a prop or state (`statusClassNames[status]`, `isActive ? "a" : "b"`), a `positionClassName`, an `isEmpty` check - all computed in the hook and returned as a named value, never written in the JSX. When a tiny presentational component has such a value it still calls its `use[ComponentName]`; that hook may contain no React hook at all (plain derivation), so it stays callable from a component with no `"use client"`.
- **The props type lives in the component file; the hook aliases it.** The component declares and exports its props type (`export type TMyComponentProps = {...}`, at the bottom of `MyComponent.tsx`). The hook file imports it with `import type { TMyComponentProps } from "@/components/.../MyComponent"` and declares `type TUseMyComponentProps = TMyComponentProps;`, used as its argument type. The hook never redefines the props shape: no duplicated `{ ... }` literal, and no inversion where the component imports the props type from the hook file. When the hook needs only a subset of the props, alias that subset (`type TUseMyComponentProps = Pick<TMyComponentProps, "id">`). The component-to-hook and hook-to-component links are one runtime import and one type-only import, so there is no runtime cycle.
- **No inline arrow functions in JSX event attributes** (`onClick={() => doX()}`, `onLoad={() => setLoading(false)}`): use a named handler from the hook. Inside a `.map`, put the item's identity in a `data-*` attribute and read it from `event.currentTarget.dataset` in one handler (or render a small sub-component).
- **Module-level constants and maps only used to derive values** (`statusClassNames`, `REFRESH_INTERVAL_MS`, cookie names, ids) live in the hook file, below the hook, not in the component file.
- **Exception**: simple wrapper components (no state, no handlers, no derived values) can return JSX directly.

**Checklist - before writing/reviewing any component:**

- [ ] Component has state, handlers, or derived values? → Must call `use[ComponentName]`.
- [ ] Component just wraps JSX with props? → OK to skip hook.
- [ ] If hook exists: ZERO `const`, `let`, handler definitions in the component body.
- [ ] Only `useEffect` calls between the hook call and `return` - each a one-liner calling a hook handler (no `{ ... }` block with logic).
- [ ] No inline arrow function in a JSX event attribute, no class-name ternary or lookup in the JSX.
- [ ] Every `useEffect` has a `//` comment above it.
- [ ] The hook file is in a `hooks/` folder next to the component (see "Hook file placement"), never beside it.

```tsx
// ❌ WRONG - consts and logic in the component body
const MyComponent: React.FC<TMyComponentProps> = ({ item }) => {
	const isActive = item.status === "active";
	const handleClick = () => doSomething();
	return <div onClick={handleClick}>{isActive ? "yes" : "no"}</div>;
};

// ✅ CORRECT - everything in the hook
const MyComponent: React.FC<TMyComponentProps> = ({ item }) => {
	const { isActive, handleClick } = useMyComponent({ item });
	return <div onClick={handleClick}>{isActive ? "yes" : "no"}</div>;
};
```

### Hook file placement - every `use[ComponentName]` lives in a `hooks/` folder

**A component's hook is never a sibling of the component.** It goes in a `hooks/` folder next to the component, one hook per file, named after the component (`MyComponent.tsx` -> `hooks/useMyComponent.ts`). This applies to every component folder (`src/components/[domain]/`, `src/app/.../components/`) and to page and layout hooks (`src/app/.../hooks/use[PageName].ts`). Its test is not in that folder: it goes in the separate `tests/` folder (see "Test file placement").

| The hook is for... | It lives in |
| --- | --- |
| A reusable component | `src/components/[domain]/hooks/use[ComponentName].ts` |
| A component colocated with one page | `src/app/.../components/hooks/use[ComponentName].ts` |
| One page or layout | `src/app/.../hooks/use[PageName].ts` |
| Several pages or domains (data hooks such as `useProjects`) | `src/hooks/use[Domain].ts` |

Import it by its full path, as a default export: `import useMyComponent from "@/components/[domain]/hooks/useMyComponent";`.

```
src/components/lists/
├── ListDetail.tsx
├── SubscriberRow.tsx
└── hooks/
	├── useListDetail.ts
	└── useSubscriberRow.ts
```

- ❌ `src/components/lists/useListDetail.ts` - a hook next to its component.
- ❌ A `*.test.tsx` inside `src/` (including in `hooks/`): tests go in `tests/`.
- ✅ `src/components/lists/hooks/useListDetail.ts`.

### Effects - one-liner in the component, logic in the hook

A `useEffect` stays in the component, but it holds **no logic**. The listener, timer, subscription, condition, or fetch it runs is a `useCallback` handler in the hook (`handleStartX`, `handleCheckX`, `handleLoadX`), with stable dependencies, that returns the cleanup (or nothing). The effect only wires it to the lifecycle:

```tsx
// ❌ WRONG - the effect's logic lives in the component
useEffect(() => {
	const intervalId = setInterval(handleTick, REFRESH_INTERVAL_MS);

	return () => clearInterval(intervalId);
}, [handleTick]);

// ✅ CORRECT - one-liner; the interval and its cleanup live in the hook's handleStartTicking
// Periodically refresh the countdown while this component stays mounted
useEffect(() => handleStartTicking(), [handleStartTicking]);
```

```ts
// in the hook
const handleStartTicking = useCallback(() => {
	const intervalId = setInterval(() => setNow(new Date()), REFRESH_INTERVAL_MS);

	return () => clearInterval(intervalId);
}, []);
```

- A handler that must not return a Promise to the effect (an `async` fetch) is wrapped: `const handleLoad = useCallback(() => { handleFetch(); }, [handleFetch]);`.
- An effect that reacts to a prop or state (`if (!mercureData) { return; }`) gets that guard inside the hook handler, with the value in its dependency array.
- The hook's constants (intervals, thresholds, cookie names) stay private to the hook file unless another file needs them.

### Page-header-title hook call order

The page-header-title hook (e.g. `usePageHeaderTitle(t("title"), isPageLoading)`) must be called **immediately after** the component's main data/state hook destructuring - nothing in between.

```tsx
// ✅ correct
const { isPageLoading, stats, t, ... } = useDashboardStats();
usePageHeaderTitle(t("title"), isPageLoading);

// ❌ wrong - other code sits between the two hook calls
const { isPageLoading, stats, t, ... } = useDashboardStats();
useEffect(() => { ... }, []);
usePageHeaderTitle(t("title"), isPageLoading);
```

This keeps the title-setting call visually anchored to the `t`/`isPageLoading` values it depends on, regardless of how many `useEffect`s or early returns follow.

### Derived values belong in the hook, not the component

Any value derived from hook state (filtered lists, counts, booleans, formatted strings) must be computed inside the hook and returned - never derived inline in JSX or repeated across the component.

```ts
// ❌ wrong - derived inline in JSX, computed twice
{sidebarPeriods.filter(p => p.status === "sent").length > 0 && (
	<span>{sidebarPeriods.filter(p => p.status === "sent").length}</span>
)}

// ✅ correct - computed once in the hook, returned as a named value
const sentPeriodsCount = sidebarPeriods.filter(p => p.status === "sent").length;
return { ..., sentPeriodsCount };

// component just reads it
{sentPeriodsCount > 0 && <span>{sentPeriodsCount}</span>}
```

### Pure helper functions

Pure functions with no state or hook dependencies do NOT belong in a hook or a component file. Put them in `src/lib/utils.ts`.

- **Reusable across the app** → `src/lib/utils.ts` (exported).
- **Used only in one file** → still `src/lib/utils.ts` if it has no dependencies; moving it inline adds noise.
- **Never** define a stateless pure helper inside a hook body or at the bottom of a component file.
- **Date helpers are the exception: every helper that imports Moment.js lives in `src/lib/shared/dates.ts`, never in `src/lib/utils.ts`.** Nearly every file imports `utils.ts` (for `cn` alone), so a library imported there loads into every client bundle; `dates.ts` loads it only where a date is shown.

```ts
// ❌ wrong - pure helper inside a hook file
const useMyHook = () => { ... };
const initialOf = (name: string) => name.trim().charAt(0).toUpperCase(); // no state, no deps

// ✅ correct - in src/lib/utils.ts
export const initialOf = (name: string) => name.trim().charAt(0).toUpperCase();

// ❌ wrong - moment in src/lib/utils.ts loads it into every file that imports cn
import moment from "moment";
export const formatDate = (d: string) => moment(d).format("MMM D");

// ✅ correct - in src/lib/shared/dates.ts
import moment from "moment";
export const formatDate = (d: string) => moment(d).format("MMM D");
```

## State Management

| What | Tool | Rule |
|---|---|---|
| Server state (client pages) | TanStack Query | Never use in Server Components |
| Server state (SSR pages) | Native `fetch` in Server Components | No TanStack Query here |
| Global client state | Zustand stores in `src/store/` | `useUIStore` (the session is server state, not a store) |
| Form state | React Hook Form + Zod (`src/schemas/`) | See Forms below |
| Local UI state | `useState` | Toggles/modals only - never for API data |

- **Never** use `useState` for data that comes from the API.
- **Never** use `useContext` for state that belongs in Zustand.

## Forms (React Hook Form + Zod)

- Schemas in `src/schemas/` - one file per entity.
- `useForm<T>({ resolver: zodResolver(schema), defaultValues: {...} })`.
- Edit pages: `reset()` inside `useCallback` to populate on load.
- Field arrays: `useFieldArray({ control, name: "..." })`.
- Spread `{...register("fieldName")}` on inputs.
- `error={errors.fieldName?.message}` for validation messages.
- Hooks return `{ submitError, errors, isSubmitting, register, handleSubmit }` - **never expose raw `form` object**.

**Loading state on form submit**

- On success: **never** call `setIsLoading(false)` - keep disabled until navigation completes.
- On error: set `setSubmitError(...)` in catch - RHF resets `isSubmitting` automatically.
- Use `isNavigating`: set `true` before `router.push()`, never reset.
- Combine: `disabled={isSubmitting || isNavigating}`.
- **Never use `finally`** to reset loading on forms that navigate on success.

### Every component is `const X: React.FC` - pages, layouts and special files included

**No exception.** `page.tsx`, `layout.tsx` (root layout too), `loading.tsx`, `error.tsx`, `global-error.tsx`, `not-found.tsx`, `template.tsx`, providers and every shadcn/ui component are written as a typed arrow-function constant and exported with `export default` on the last line. Without props it is `React.FC` all the same. Pages and layouts take the route props types Next.js generates when it offers them (such as `PageProps<"/route">` and `LayoutProps<"/route">` from `pnpm exec next typegen`), and a declared props type otherwise. An async Server Component is `const Page: React.FC<...> = async (...) => { ...; return ...; }` (React's types allow the Promise). Every component, async or not, has a block body with an explicit `return`, never an expression body (`=> (...)` or `=> <X />`), so every component reads the same way.

```tsx
// ❌ WRONG
export default function ListDetailRoutePage() {
	return <ListDetail />;
}

// ❌ WRONG - typed props but no React.FC
const AuthLayout = ({ children }: TAuthLayoutProps) => <main>{children}</main>;

// ✅ CORRECT - page without props
const ListDetailRoutePage: React.FC = () => {
	return <ListDetail />;
};

export default ListDetailRoutePage;

// ✅ CORRECT - layout with props
const RootLayout: React.FC<LayoutProps<"/">> = ({ children }) => {
	return (
		<html lang="en">
			<body>{children}</body>
		</html>
	);
};

export default RootLayout;
```

Not components, so they stay plain functions: route handlers (`route.ts`: `export async function GET`), `generateMetadata`, `generateStaticParams`, `metadata`, the middleware/proxy, and the `icon`, `opengraph-image`, `sitemap`, `robots` and `manifest` file conventions. A reviewer treats any `function Component` declaration, any `export default function` page/layout and any untyped component constant as a violation and fixes it.

### One component per file - a sub-component gets its own file

**Every file declares exactly one component.** A component used only by a parent (`FeatureCard` in `Features.tsx`, `IllustrationNode` in `HeroIllustration.tsx`, a list row, a card, a menu item) is still a component: it lives in its own `PascalCase.tsx` file next to its parent, imported by the parent, with its own hook in `hooks/` when it needs one. Never define it below the parent in the same file, however small or single-use it is.

- The component's props type is defined and exported from its own file (`export type TFeatureCardProps = ...`), never kept private in the parent.
- Module-level constants, maps and pure helpers that feed a component follow the existing hook and `lib/` placement rules, not a sibling component declaration.
- **Only exception:** a file in `components/ui/` that was generated by `pnpm dlx shadcn@latest add <component>` and is intentionally multi-part (for example `card.tsx`, `dialog.tsx`, `dropdown-menu.tsx`) keeps its related parts together with a named `export { ... }`: shadcn bundles them on purpose, so never split such a file or force a single `export default`. The exception belongs to the generated file, not to the folder: a component written by hand follows the one-component-per-file rule even when it lives in `components/ui/`, and so does every application component.
- A reviewer treats a second component declaration (`const Foo: React.FC`, `function Foo`) in an application component file as a violation and moves it to its own file, updating imports.

```tsx
// ❌ WRONG - FeatureCard declared in Features.tsx
const Features: React.FC = () => {
	return <FeatureCard title="..." />;
};
const FeatureCard: React.FC<TFeatureCardProps> = ({ title }) => {
	return <h3>{title}</h3>;
};
type TFeatureCardProps = { title: string };
export default Features;

// ✅ CORRECT - components/landing/FeatureCard.tsx
const FeatureCard: React.FC<TFeatureCardProps> = ({ title }) => {
	return <h3>{title}</h3>;
};

export type TFeatureCardProps = { title: string };

export default FeatureCard;

// ✅ CORRECT - components/landing/Features.tsx
import FeatureCard from "@/components/landing/FeatureCard";

const Features: React.FC = () => {
	return <FeatureCard title="..." />;
};

export default Features;
```

### React component rules

- All clickable elements must have `cursor-pointer`.
- **Never put logic directly in JSX event attributes** - extract to a named handler: `onClick={handleClick}`, never `onClick={() => doX()}`.
- **Environment variables**: never read `process.env.NEXT_PUBLIC_*` directly in components. Extract to `src/lib/shared/constants.ts`.

### Domain modules - `src/lib/<domain>/` (no `services/` folder)

All data access and domain code for one backend domain lives in a single module, `src/lib/<domain>/` (kebab-case, one folder per business domain, named after its owning backend route/resource where it has one: `clients`, `reservations`, `therapeutes`…). Never one flat `lib/api.ts`/`lib/types.ts`/`lib/utils.ts` once there is more than a handful of domains: those grow unbounded and stop being navigable. Apply the split even to a small domain - consistency of shape beats saving a file for something small today. There is no `services/` layer: Server Components fetch through the domain's `server.ts`, Client Components through its `api.ts` via hooks.

Pick only the files the domain has content for (never an empty file to "complete the set"):

```
src/lib/<domain>/
├── types.ts       # domain/data-model types (T-prefixed), `export type { ... }`
├── constants.ts   # domain constants (messages, limits, enums-as-consts)
├── parsers.ts     # defensive parsers: `unknown` API payload -> typed value or `null`
├── api.ts         # browser-side calls (Client Components/hooks)
├── server.ts      # server-only fetchers (Server Components) - only when the domain has any
└── index.ts       # barrel: types, constants, parsers, api - never server.ts
```

- **`index.ts` is always present and is a pure barrel** (only the lines for files that exist): `export type * from "./types"; export * from "./constants"; export * from "./parsers"; export * from "./api";`. Every consumer imports from `@/lib/<domain>`, never a deeper path - except `server.ts` (below). Modules inside the domain import siblings by explicit path (`@/lib/<domain>/parsers`) to avoid cycles.
- **`server.ts` is server-only and deliberately not re-exported by the barrel**, because Client Components import the barrel. Server Components import it explicitly (`@/lib/<domain>/server`). It calls the backend directly (`process.env.API_URL`, forwarding the session cookie when the endpoint is authenticated), never imports from a `"use client"` module, and returns the typed value or `null` on any failure so the page decides (`notFound()`, empty state).
- **`api.ts` never throws.** It returns the typed result or an error kind (`"network"`, mapped HTTP status) from the shared helpers in `src/lib/shared/`, so hooks surface it through `error` state.
- **`parsers.ts` is the trust boundary for API data.** Never cast a response body to a type; parse it field by field and return `null` when it does not match. Pure functions only, so they are the first thing unit-tested under TDD.
- **`src/lib/shared/` is the one exception to "one domain per folder"**: cross-cutting helpers, types, and constants with no single owning domain (HTTP wrapper, error-kind mapping, date/format helpers), with the same file layout. Date formatting (anything that imports Moment.js) goes in `src/lib/shared/dates.ts`, never in `src/lib/utils.ts` (see "Pure helper functions"). Server-only infrastructure shared by Route Handlers (a backend-forwarding helper) stays a single flat file such as `src/lib/server-api.ts`.
- **Import direction** (keeps the graph acyclic): a domain may freely import `lib/shared`, and may import another domain's `types.ts`/`parsers.ts` content when it needs that data shape, through that domain's barrel - but never another domain's `api.ts` functions. Each domain only calls its own backend route(s); a component that needs two domains' API calls imports each domain directly and never goes through one domain to reach another.
- **Where logic lives**: Client Component logic stays in hooks (see the Hook/Component split below); server-side data fetching and shaping live in `server.ts`; pure transformations live in `parsers.ts` or `src/lib/utils.ts`.

### File and folder structure

- Pure helpers: `src/lib/utils.ts` - no `utils/` subfolder; date helpers in `src/lib/shared/dates.ts`.
- Domain types: in the domain's `types.ts` (`src/lib/<domain>/types.ts`, see "Domain modules" above) - never a catch-all `src/types/index.ts`. Domain types are for the data model only - a component's own props type (`TMyComponentProps`) and a hook's own return type stay in that component's/hook's own file, exported from there. Never derive a hook's return type in a separate shared file by importing the hook (`ReturnType<typeof useFoo>` written outside `useFoo.ts`) - that inverts the dependency, making the "types" file depend on the hook instead of the other way round.
- Constants have two homes and there is no `src/constants/` folder: one domain's constants in `src/lib/<domain>/constants.ts`; everything shared (app identity and environment-derived values such as `APP_NAME` and `NEXT_PUBLIC_*`, and wording or limits used by several domains) in `src/lib/shared/constants.ts`. Never duplicate a constant across domains - move it to `lib/shared`. Server-only secrets (`API_URL`, keys) never go in a constants file: read them in a `server.ts` or Route Handler.
- Config values (locales, etc.): `src/lib/i18n.ts` - translation files live in `src/i18n/`.

### Testing

### Test file placement - a separate `tests/` folder that mirrors `src/`

**Tests never live inside `src/`.** They sit in a top-level `tests/` folder next to `src/`, and its tree mirrors `src/` exactly: the test of `src/<path>/<Name>.ts(x)` is `tests/<path>/<Name>.test.ts(x)`. Hook tests mirror the `hooks/` folder too. The only exception is `tests/e2e/` (Playwright journeys, see below).

| File under test | Its test |
| --- | --- |
| `src/components/lists/hooks/useListDetail.ts` | `tests/components/lists/hooks/useListDetail.test.tsx` |
| `src/components/auth/LoginForm.tsx` | `tests/components/auth/LoginForm.test.tsx` |
| `src/hooks/useProjects.ts` | `tests/hooks/useProjects.test.tsx` |
| `src/lib/shared/http.ts` | `tests/lib/shared/http.test.ts` |
| `src/schemas/project.ts` | `tests/schemas/project.test.ts` |
| `src/app/(app)/app/[projectId]/hooks/useDashboard.ts` | `tests/app/(app)/app/[projectId]/hooks/useDashboard.test.ts` |

- Tests import the code under test through the `@/` alias (`@/lib/shared/http`), never a relative path, and the test runner only collects `tests/**/*.test.ts(x)` (`testMatch` / `include`). Shared setup (`jest.setup.ts`) stays at the frontend root.
- Playwright journeys live in `tests/e2e/` (`*.spec.ts`), never beside the Jest tests' mirrored `src/` tree and never inside `src/`. `tests/e2e/` is the only subfolder of `tests/` that does not mirror `src/`; `testMatch` never collects it (`*.test.ts(x)` only) and `playwright.config.ts` points `testDir` at it. No `e2e/` folder at the frontend root.
- ❌ `e2e/auth.spec.ts` (a second test folder at the frontend root), `tests/auth/login.spec.ts` (a journey inside the mirrored tree), `src/app/(auth)/login/login.spec.ts` (a journey inside `src/`).
- ✅ `tests/e2e/auth.spec.ts`.
- ❌ `src/lib/shared/http.test.ts`, `src/components/lists/hooks/useListDetail.test.tsx` - a test inside `src/`.
- ✅ `tests/lib/shared/http.test.ts`.

- **Jest + React Testing Library** (or the tool recorded in `## Testing` of `.context/architecture.md`). Tests live in a separate top-level `tests/` folder that mirrors `src/` (see "Test file placement"), never next to the code. Playwright for end-to-end user journeys, in `tests/e2e/`.
- Unit tests for **hooks**, schemas, and state logic that carry business rules, and for components with behavior (conditions, interaction), through their public interface.
- ✅ Test (TDD for business-logic hooks/schemas/state; component tests after the logic they use): everything above. ❌ Skip: trivial utilities and glue code, simple CRUD, pure markup/styling components, config files.
- **The TDD loop is MANDATORY** for business logic and bug fixes (`.context/coding-conventions/tdd.md`): the tests of one acceptance criterion, minimum code, refactor, next criterion. E2E tests cover only the journeys the spec marks as critical.

### Third-party libraries

| Library | Role |
|---|---|
| **BProgress** | Progress bar on route transitions; wrap in a client component, mount in root layout. |
| **next-intl** | i18n - all user-facing strings must go through it, never hardcode. |
| **react-cookie-consent** | Cookie consent - `CookieConsentBanner` in `src/components/layout/`; mount once in root layout. |
| **Moment.js** | Date/time formatting - never use raw `Date` methods for display or arithmetic. Date helpers live in `src/lib/shared/dates.ts`, never in `src/lib/utils.ts`. |

### Theme flash prevention (dark/light mode)

Inject a **blocking inline** `<script>` in `src/app/layout.tsx` inside `<head>`, **before any stylesheet**:

```tsx
<head>
	<script
		dangerouslySetInnerHTML={{
			__html: `
				(function() {
					try {
						var t = localStorage.getItem('theme');
						if (t === 'dark' || (!t && window.matchMedia('(prefers-color-scheme: dark)').matches)) {
							document.documentElement.classList.add('dark');
						}
					} catch(e) {}
				})();
			`,
		}}
	/>
</head>
```

- Script must be **inline and blocking** - never `async` or `defer`.
- First child of `<head>`, before any `<link>` or `<style>`.
- Wrap in `try/catch` - `localStorage` can throw in private browsing.
- Zustand `useUIStore` theme state must initialize from `localStorage` on mount (in a `useEffect`), never from SSR.
- Tailwind: make the `dark:` variant follow the `.dark` class, configured the way the installed version does it.
- **Never** read `document` or `localStorage` at module level - SSR will throw.

---

## Quick Reference

| You're about to... | Instead |
|---|---|
| Add a date helper (Moment.js) to `src/lib/utils.ts` | Put it in `src/lib/shared/dates.ts`: `utils.ts` is in every bundle |
| TanStack Query in a Server Component | Native `fetch` |
| Hardcode a user-facing string | Route through `next-intl` |
| Config values (locales…) in `lib/` | `src/i18n/routing.ts` |
| Put `const`/handler in component body | Move to `use[ComponentName]` |
| Create `use[ComponentName].ts` beside the component | Put it in a `hooks/` folder next to the component: `hooks/use[ComponentName].ts` |
| Create `*.test.ts(x)` inside `src/` | Put it in `tests/`, mirroring the source path: `tests/<path>/<Name>.test.ts(x)` |
| Create a Playwright `*.spec.ts` in an `e2e/` folder at the frontend root, inside `src/`, or in the mirrored `tests/` tree | Put it in `tests/e2e/`: `tests/e2e/<journey>.spec.ts` |
| `onClick={() => doX()}` inline | Named handler in hook → `onClick={handleClick}` |
| `export default function Page()` / `function Layout()` / untyped `const Layout = ({ children }: TProps) =>` | `const Page: React.FC<PageProps<"/route">> = ...; export default Page;` - `React.FC` on every component, special files included |
| Effect body with a listener/timer/subscription/condition in the component | One-liner `useEffect(() => handleStartX(), [handleStartX])`; the logic and cleanup live in the hook handler |
| Class-name ternary or lookup (`isActive ? ... : ...`) in the JSX | Compute it in the hook, return a `xClassName` value |
| `useState` for API data | TanStack Query (client) or native `fetch` (SSR) |
| `useContext` for auth/UI state | `useSession` for the session, a Zustand store for UI state |
| `setIsLoading(false)` after form success + navigation | Keep disabled; use `isNavigating` combined with `isSubmitting` |
| `finally { setIsLoading(false) }` on navigating form | Never - let RHF reset `isSubmitting` |
| `process.env.NEXT_PUBLIC_*` in a component | `src/lib/shared/constants.ts` |
| Pure helper at the bottom of a hook/component file | `src/lib/utils.ts` |
| `opengraph-image.*` in a route segment, route group or page folder, a per-page re-export, or a generated `opengraph-image.tsx` | ONE static `src/app/opengraph-image.png` at the app root; pages get it through the page metadata builder and its image constant |
| Domain types in a shared `src/types/` folder or a single catch-all file | `src/lib/<domain>/types.ts` |
| A `services/` folder for Server Components | `src/lib/<domain>/server.ts` |
| Casting an API response body to a type | A parser in `src/lib/<domain>/parsers.ts` returning `null` on mismatch |
| App-wide constants scattered in hooks, or a `src/constants/` folder | `src/lib/shared/constants.ts` (shared) or `src/lib/<domain>/constants.ts` (one domain) |
