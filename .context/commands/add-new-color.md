---
description: "Add a new design token to the project (global stylesheet + Tailwind theme + tailwind.md documentation)"
argument-hint: "<token-name> <hex>"
---

> Assumes a Tailwind design system built on CSS variables, whatever the Tailwind version. File names and syntax below are examples: use the project's global stylesheet and the installed version's way of declaring theme colors. Stop if the project doesn't use Tailwind.

Add a new design token. Args (optional): `$ARGS` (e.g. `accent-secondary #7C3AED`)

---

## Step 1 - Resolve inputs

**If `$ARGS` is provided**, parse:
- `token-name` = first word (e.g. `accent-secondary`) - should follow the existing semantic-role naming already used in `tailwind.md`'s Brand tokens table (`bg-*`, `text-*`, `accent-*`, `border-*`, `state-*`), not a `brand-*` prefix
- `hex` = second word (e.g. `#7C3AED`)

**Otherwise**, ask:
1. Token name? (e.g. `accent-secondary`) - should follow the existing semantic-role naming already used in `tailwind.md`'s Brand tokens table (`bg-*`, `text-*`, `accent-*`, `border-*`, `state-*`), not a `brand-*` prefix
2. Hex value? (e.g. `#7C3AED`)

Wait for answers before proceeding.

Normalize the hex to **lowercase** before proceeding (e.g. `#E12929` → `#e12929`).

---

## Step 2 - Add the CSS variable

In the project's global stylesheet (for example `frontend/src/app/globals.css`):

1. Under `:root { ... }`, add the new variable:
	```css
	--<token-name>: <hex>;
	```

2. Register it as a theme color the way the installed version does it: `@theme inline { ... }` in the stylesheet, or `theme.extend.colors` in the Tailwind config file. For example:
	```css
	--color-<token-name>: var(--<token-name>);
	```

This makes `bg-<token-name>`, `text-<token-name>`, `border-<token-name>` etc. available as Tailwind utility classes.

---

## Step 3 - Document in tailwind.md

In `.context/coding-conventions/tailwind.md`, find the **Brand tokens** table and add a new row:

```
| <Role label> | `--<token-name>` | `<hex>` |
```

---

## Step 4 - Confirm

Tell the user:
- The CSS variable and theme color added
- The Tailwind utilities now available (`bg-<token-name>`, `text-<token-name>`, `border-<token-name>`, etc., plus opacity modifiers such as `bg-<token-name>/50` where the installed version supports them on CSS variables)
- The tailwind.md row added
