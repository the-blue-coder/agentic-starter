# Tailwind

### Class order - matters

Classes (and CSS properties) must follow this order, always:

1. **Position** - `position`, `top`, `right`, `bottom`, `left`, `inset-*`
2. **Display** - `block`, `inline-block`, `flex` (with `flex-direction`, `items-*`, `justify-*`, `gap-*`, etc.)
3. **Sizing** - `w-*`, `h-*`, `max-w-*`, `min-w-*`, `aspect-*`
4. **Margin / Padding** - `m-*`, `p-*`
5. **Text-align** - `text-left` / `text-center` / `text-right`
6. **Font-size** - `text-sm`, `text-lg`, `text-xl`, ...
7. **Line-height** - `leading-*`
8. **Font-family** - `font-sans`, `font-serif`, `font-mono`, ...
9. **Colors** - `bg-*`, text color, gradients (`from-*` / `via-*` / `to-*`)
10. **Borders** - `border-*`, `rounded-*`, `divide-*`
11. **Effects** - `shadow-*`, `opacity-*`, `blur-*`, etc.
12. **Animations / transitions** - `transition-*`, `animate-*`, `duration-*`, `ease-*`
13. **z-index** - always last, no exceptions

Responsive (`md:`, `lg:`, ...) and state (`hover:`, `focus:`, `disabled:`, ...) variants attach immediately after the base utility they modify - never grouped separately at the end.

```html
<!-- ✅ correct -->
<div class="absolute top-0 left-0 flex flex-col gap-2 w-full m-4 p-2 text-center text-sm leading-tight font-sans bg-surface border rounded-md transition-colors z-10">

<!-- ❌ wrong: z-index not last, display before position -->
<div class="flex z-10 absolute top-0 left-0 font-sans text-sm">
```

### CSS variables in classes - shortest syntax

Reference a CSS variable with the shortest syntax the installed Tailwind version offers, never a deprecated form:

```
// ❌ verbose or deprecated: border-[var(--border-default)]
// ✅ shorthand:             border-(--border-default)
```

Prefer the mapped Tailwind utility (e.g. `bg-surface`) when the token is registered as a theme color. Use the `(--var-name)` arbitrary-value shorthand only for tokens without a dedicated utility class.

### Hex colors - always lowercase

Write hex color values in lowercase: `#e12929`, not `#E12929`. Applies everywhere: CSS variables, Tailwind arbitrary values, design token tables.

### Brand tokens - never hardcode hex values

Always use brand token classes - no raw hex values in templates or CSS.

**⚠️ The share image does not follow the tokens.** Changing a brand token value (page background, accent, text colors), the logo or the app name ALSO requires re-exporting the static share image `src/app/opengraph-image.png` and committing it in the SAME change: the PNG holds a copy of the brand colors. See `nextjs.md` "Share image".

| Role | Tailwind class / CSS variable | Value |
| --- | --- | --- |
| Page background | `--bg-base` | `#[hex]` |
| Surface | `--bg-surface` | `#[hex]` |
| Primary text | `--text-primary` | `#[hex]` |
| Muted text | `--text-muted` | `#[hex]` |
| Primary accent | `--accent-primary` | `#[hex]` |
| Border | `--border-default` | `#[hex]` |
| Error | `--state-error` | `#[hex]` |
| Success | `--state-success` | `#[hex]` |

### Adding a design token - three places, same change

A new token is named after its semantic role, like the table above (`bg-*`, `text-*`, `accent-*`, `border-*`, `state-*`), never `brand-*`, and its hex is lowercase. It goes in three places:

1. The CSS variable under `:root` in the project's global stylesheet: `--<token-name>: <hex>;`.
2. Its registration as a theme color, the way the installed version does it (an `@theme inline` block with `--color-<token-name>: var(--<token-name>);`, or `theme.extend.colors` in the config file). This is what makes `bg-<token-name>`, `text-<token-name>` and `border-<token-name>` exist.
3. A row in the **Brand tokens** table above: `| <Role label> | --<token-name> | <hex> |`.

### Rebuilding the CSS output

Use the first build command that matches the stack in `.context/architecture.md`, run once without `--watch`, from the folder that owns the Tailwind entry (inside the container when commands run there): `php bin/console tailwind:build` with `symfonycasts/tailwind-bundle`, otherwise a dedicated Tailwind script in `package.json` (for example `build:css`), otherwise the framework's `build` script for Next.js or Gatsby. If none matches, say which command is missing instead of guessing one.

### Component-specific CSS - colocate, never in `globals.css`

`src/app/globals.css` holds only global concerns: the Tailwind import, theme tokens (the Tailwind theme, `:root`, `.dark`), `@layer base` resets. A keyframe animation or class tied to one component never lives inline there, no matter how small.

Most of the time this doesn't come up - Tailwind utilities (or an animation plugin / `framer-motion`) cover it. Arbitrary variants and properties cover pseudo-elements and properties without a utility, so they stay in Tailwind too: a custom stylesheet for them is one more file to keep in sync with its component.

```tsx
// ❌ wrong - a .module.css only to style a scrollbar
.content::-webkit-scrollbar { width: 8px; }
.content:hover::-webkit-scrollbar-thumb { background: #686868; }

// ✅ correct - the same in Tailwind, grouped in a named constant when the list is long
const SCROLLBAR_CLASS_NAME = [
	"[scrollbar-gutter:stable]",
	"[&::-webkit-scrollbar]:w-2",
	"hover:[&::-webkit-scrollbar-thumb]:bg-[#686868]",
].join(" ");
```

When a component genuinely needs custom CSS Tailwind can't express (a bespoke `@keyframes`, an `@supports` block), colocate a `<Component>.module.css` next to the component file and import it there directly:

```
// ❌ wrong - component animation buried in globals.css
@keyframes card-ping { ... }
.card-spinner { ... }

// ✅ correct - src/components/book-card/BookCard.module.css, imported only by BookCard.tsx
import styles from "./BookCard.module.css";
<span className={styles.spinner} />
```

**This rule gets violated in practice** - a one-line, single-component selector feels harmless enough to drop straight into `globals.css` "just this once." It isn't - before adding any selector, keyframe, or class to `globals.css`, name the single component or domain it belongs to. If you can name one, it does not belong in `globals.css`, no matter how small. Consider adding a banner comment at the top of `globals.css` itself pointing back at this rule, so it stays visible to whoever edits the file next, not just to whoever reads this doc.

### Form fields - label + input spacing

Always wrap a label and its input in `flex flex-col gap-1.5` - never rely on default browser spacing or `mt-*` on the input.

```tsx
// ❌ wrong
<div>
	<Label htmlFor="name">Name</Label>
	<Input id="name" />
</div>

// ✅ correct
<div className="flex flex-col gap-1.5">
	<Label htmlFor="name">Name</Label>
	<Input id="name" />
</div>
```

Error messages go directly after the input - no `mt-*` needed since the gap is already set by the parent.

```tsx
<div className="flex flex-col gap-1.5">
	<Label htmlFor="email">Email</Label>
	<Input id="email" />
	{errors.email && <p className="text-xs text-destructive">{errors.email.message}</p>}
</div>
```

### Arbitrary pixel values - convert to the spacing scale

Never write a pixel arbitrary value (`top-[105px]`, `w-[240px]`, ...) when it maps cleanly onto Tailwind's spacing scale (by default `1` unit = `4px`). Divide the pixel value by the unit and use the scale utility instead, when the installed version generates that step.

```html
<!-- ❌ wrong -->
<div class="lg:top-[105px]">

<!-- ✅ correct: 105px / 4 = 26.25 -->
<div class="lg:top-26.25">
```

Only fall back to an arbitrary value (`[Npx]`) when the value doesn't land on a clean scale step.

### Responsive - CRITICAL

**Always build mobile-first.** This is non-negotiable.

- Write the mobile layout first, no breakpoint prefix.
- Layer `md:` overrides for desktop. `md:` is the primary desktop breakpoint.
- Never write desktop-only styles and forget the mobile view.
- Every layout, every component, every new section: think mobile first.

```html
<!-- ✅ correct: mobile base, md: override -->
<div class="flex flex-col md:flex-row">

<!-- ❌ wrong: desktop assumed, mobile broken -->
<div class="flex flex-row">
```
