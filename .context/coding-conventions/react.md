# React

> Scope: plain client-rendered React, such as a single-page app or isolated "islands" mounted into server-rendered pages (for example Twig pages through a `react--island` Stimulus controller; see `.context/architecture.md`). It is also the base of `nextjs.md` and `gatsby.md`, which build on it; where a framework file (`nextjs.md`, `gatsby.md`) says otherwise for its code, it wins. Paths below are relative to the React source root (for example `assets/react-islands/src/`). Pairs with `typescript.md` for language-level rules.

### ⚠️ Hook/Component Split - THE MOST CRITICAL RULE

**Every component with logic/state MUST call `use[ComponentName]`.** No exceptions for complex components.

- **Hook** (`use[ComponentName]`) contains **ALL** of:
	- `useState`, `useRef`, `useCallback`, `useMemo`
	- All handlers (`handleX`, `onX`)
	- All derived `const` values (e.g. `const isEmpty = conversations.length === 0`)
	- All local constants and computed values
- **Component** contains **ONLY**:
	- The `use[ComponentName]` call
	- `useEffect` calls (stay in the component, NOT the hook) - each one a **one-liner** that calls a hook handler (see "Effects" below)
	- Early returns (`if (!isOpen) { return null; }`)
	- The JSX `return`
- **Every `useEffect` MUST have a `//` comment on the line above** explaining its intent. A bare `useEffect` with no comment is a convention violation.
- **Derived values include class names**: a class-name lookup or ternary driven by a prop or state (`statusClassNames[status]`, `isActive ? "a" : "b"`), a `positionClassName`, an `isEmpty` check - all computed in the hook and returned as a named value, never written in the JSX. When a tiny presentational component has such a value it still calls its `use[ComponentName]`; that hook may contain no React hook at all (plain derivation), so it stays callable from a component with no `"use client"`.
- **No inline arrow functions in JSX event attributes** (`onClick={() => doX()}`, `onLoad={() => setLoading(false)}`): use a named handler from the hook. Inside a `.map`, put the item's identity in a `data-*` attribute and read it from `event.currentTarget.dataset` in one handler (or render a small sub-component).
- **Module-level constants and maps only used to derive values** (`statusClassNames`, `REFRESH_INTERVAL_MS`, cookie names, ids) live in the hook file, below the hook, not in the component file.
- **Exception**: simple wrapper components (no state, no handlers, no derived values) can skip the hook.
- **Every component has a block body with an explicit `return`** - never an expression body (`=> (<div>...</div>)` or `=> <h3>{title}</h3>`), even for a one-line wrapper, so every component reads the same way.

```tsx
// ❌ WRONG - expression body, no return
const FeatureCard: React.FC<TFeatureCardProps> = ({ title }) => <h3>{title}</h3>;

// ✅ CORRECT - block body with an explicit return
const FeatureCard: React.FC<TFeatureCardProps> = ({ title }) => {
	return <h3>{title}</h3>;
};
```

**Checklist - before writing/reviewing any component:**

- [ ] Component has state, handlers, or derived values? → Must call `use[ComponentName]`.
- [ ] Component just wraps JSX with props? → OK to skip hook, still with a block body and an explicit `return`.
- [ ] If hook exists: ZERO `const`, `let`, handler definitions in the component body.
- [ ] Only `useEffect` calls between the hook call and `return` - each a one-liner calling a hook handler (no `{ ... }` block with logic).
- [ ] No inline arrow function in a JSX event attribute, no class-name ternary or lookup in the JSX.
- [ ] Every `useEffect` has a `//` comment above it.

```tsx
// ❌ WRONG - consts and logic in the component body
const ConversationList: React.FC<TConversationListProps> = ({ conversations }) => {
	const isEmpty = conversations.length === 0;
	const handleSelect = (id: number) => onSelect(id);
	return <ul>{isEmpty ? <EmptyState /> : conversations.map(...)}</ul>;
};

// ✅ CORRECT - everything in the hook
const ConversationList: React.FC<TConversationListProps> = (props) => {
	const { conversations, isEmpty, handleSelect } = useConversationList(props);
	return <ul>{isEmpty ? <EmptyState /> : conversations.map(...)}</ul>;
};
```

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

### Derived values belong in the hook, not the component

Any value derived from hook state (filtered lists, counts, booleans, formatted strings) must be computed inside the hook and returned - never derived inline in JSX or repeated across the component.

```ts
// ❌ wrong - derived inline in JSX, computed twice
{conversations.filter(c => c.unread).length > 0 && (
	<span>{conversations.filter(c => c.unread).length}</span>
)}

// ✅ correct - computed once in the hook, returned as a named value
const unreadCount = conversations.filter(c => c.unread).length;
return { ..., unreadCount };

// component just reads it
{unreadCount > 0 && <span>{unreadCount}</span>}
```

### Pure helper functions

Pure functions with no state or hook dependencies do NOT belong in a hook or a component file. Put them in `lib/utils.ts`.

- **Reusable across features** → `lib/utils.ts` (exported).
- **Used only in one feature folder** → still `lib/utils.ts` if it has no dependencies; moving it inline adds noise.
- **Never** define a stateless pure helper inside a hook body or at the bottom of a component file.

```ts
// ❌ wrong - pure helper inside a component file
const ConversationThread: React.FC<...> = (...) => { ... };
const groupBySender = (messages: TMessage[]) => { ... }; // no state, no deps

// ✅ correct - in lib/utils.ts
export const groupBySender = (messages: TMessage[]) => { ... };
```

### State management

By default no client-side state library (no Redux/Zustand/TanStack Query): state lives in local `useState`/hook state and data is fetched with plain `fetch()`. An island seeds its state from the props the server passes in, and fetches from the endpoints those props point to.

- **Never** fetch data the island's own props already provided on mount - seed state from props first, refresh via `fetch()`/polling afterwards, so the first render never flashes empty before the initial data arrives.
- If a future island's complexity genuinely warrants a state or data-fetching library, propose it and get explicit validation first - per `.context/coding-conventions/global.md`'s "never add a new library on your own initiative" rule. Don't reach for one preemptively.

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

- All clickable elements must have `cursor-pointer` (through the project's styling system).
- **Never put logic directly in JSX event attributes** - extract to a named handler: `onClick={handleClick}`, never `onClick={() => doX()}`.
- **Configuration values** (API endpoints, feature flags, current-user data): never hardcode or read them from a global - they come from the project's constants module, and in an island they arrive as props from the server template (for example `data-react--island-props-value`). If a value isn't already a prop, add it to the mounting template's props rather than inventing a client-side default.

### File and folder structure

- One feature folder per feature or island under `components/` (e.g. `Messaging/`), containing its top-level component, its sub-components, and a colocated `types.ts` for types shared only within that feature.
- **A component's props type and a hook's return type are defined and exported from that component's/hook's own file - never centralized in the feature's `types.ts`.** A `TFooProps`/`TUseFooReturn` type belongs next to the thing it describes; a hook's return type is `export type TFoo = ReturnType<typeof useFoo>` at the bottom of `useFoo.ts`, not re-derived in `types.ts` by importing the hook there. Importing implementation files (hooks, components) into a `types.ts` inverts the dependency direction - `types.ts` is meant to be a leaf other files import, not something that itself depends on hooks/components. The feature's `types.ts` is reserved for types with no single owning file (e.g. a shared union/enum used across several sibling components).
- Pure helpers shared across features: `lib/utils.ts` - no `utils/` subfolder.
- With islands, every island is registered in one shared `registry` in the bundle's entry file: one shared React runtime, one dynamic import.

### Imported images - one `assets/images/` folder

An image a component imports (logo, avatar, illustration) lives in `src/assets/images/`, never beside the component, and is imported through the path alias. When the React code itself lives under `assets/` (islands), the folder is `assets/images/`. Files the framework finds by their location (favicon, share image, `public/`) and lucide icons (`ui.md`) keep their own place.

- ❌ `src/components/brand/logo.webp`, imported by `src/components/brand/Logo.tsx`.
- ✅ `src/assets/images/logo.webp`, imported with `import logo from "@/assets/images/logo.webp"`.

### Testing

Use the frontend test tools recorded in `## Testing` of `.context/architecture.md`; hooks, schemas, and state logic carrying business rules follow the TDD loop in `.context/coding-conventions/tdd.md`, components with behavior get component tests, and only the journeys the spec marks as critical get Playwright e2e tests. If no JS/TS test runner is wired in yet (check `package.json`), `/architecture` must record one in `## Testing` before this logic is written; adding a runner needs explicit validation per the library-usage rule.

#### Test file placement - a separate `tests/` folder that mirrors `src/`

**Tests never live inside `src/`.** They sit in a top-level `tests/` folder next to `src/`, and its tree mirrors `src/` exactly: the test of `src/<path>/<Name>.ts(x)` is `tests/<path>/<Name>.test.ts(x)`. Hook tests mirror the `hooks/` folder too. The only exception is `tests/e2e/` (Playwright journeys, see below). When the React code lives under `assets/` (islands in a server-rendered app, whose `tests/` belongs to the backend), its tests mirror `assets/` under `tests/assets/` instead. An existing project with another layout (for example tests next to their file) keeps it and records it in the `## Testing` section of `.context/architecture.md`, until a refactor of its own moves them.

| File under test | Its test |
| --- | --- |
| `src/components/lists/hooks/useListDetail.ts` | `tests/components/lists/hooks/useListDetail.test.tsx` |
| `src/components/auth/LoginForm.tsx` | `tests/components/auth/LoginForm.test.tsx` |
| `src/hooks/useProjects.ts` | `tests/hooks/useProjects.test.tsx` |
| `src/lib/shared/http.ts` | `tests/lib/shared/http.test.ts` |
| `src/schemas/project.ts` | `tests/schemas/project.test.ts` |

- Tests import the code under test through the project's path alias (`@/lib/shared/http`), never a relative path, and the test runner only collects `tests/**/*.test.ts(x)` (`testMatch` / `include`). Shared setup (`jest.setup.ts`, `vitest.setup.ts`) stays at the frontend root.
- Playwright journeys live in `tests/e2e/` (`*.spec.ts`), never beside the unit tests' mirrored `src/` tree and never inside `src/`. `tests/e2e/` and the gitignored `tests/test-results/` (Playwright's failure screenshots and traces) are the only subfolders of `tests/` that do not mirror `src/`; `testMatch` never collects them (`*.test.ts(x)` only) and `playwright.config.ts` points `testDir` at the first and `outputDir` at the second. No `e2e/` or `test-results/` folder at the frontend root.
- ❌ `e2e/auth.spec.ts` (a second test folder at the frontend root), `tests/auth/login.spec.ts` (a journey inside the mirrored tree), `src/app/(auth)/login/login.spec.ts` (a journey inside `src/`).
- ✅ `tests/e2e/auth.spec.ts`.
- ❌ `src/lib/shared/http.test.ts`, `src/components/lists/hooks/useListDetail.test.tsx` - a test inside `src/`.
- ✅ `tests/lib/shared/http.test.ts`.

---

## Quick Reference

| You're about to... | Instead |
|---|---|
| Put `const`/handler in component body | Move to `use[ComponentName]` |
| `onClick={() => doX()}` inline | Named handler in hook → `onClick={handleClick}` |
| Effect body with a listener/timer/subscription/condition in the component | One-liner `useEffect(() => handleStartX(), [handleStartX])`; the logic and cleanup live in the hook handler |
| Class-name ternary or lookup (`isActive ? ... : ...`) in the JSX | Compute it in the hook, return a `xClassName` value |
| Fetch data an island prop already provided | Seed state from the prop, `fetch()` only for refresh/polling |
| Add Redux/Zustand/TanStack Query "just in case" | Plain `useState` + `fetch()` until complexity genuinely warrants a library - then propose it |
| Hardcode an API endpoint or feature flag in a component | The constants module, or an island prop from the server template |
| Create `*.test.ts(x)` inside `src/` | Put it in `tests/`, mirroring the source path: `tests/<path>/<Name>.test.ts(x)` |
| Create a Playwright `*.spec.ts` in an `e2e/` folder at the frontend root, inside `src/`, or in the mirrored `tests/` tree | Put it in `tests/e2e/`: `tests/e2e/<journey>.spec.ts` |
| Put an image beside the component that imports it | `src/assets/images/<name>.<ext>` |
| Pure helper at the bottom of a hook/component file | `lib/utils.ts` |
| A clickable `<div>`/`<span>` with no pointer cursor | Add `cursor-pointer` |
