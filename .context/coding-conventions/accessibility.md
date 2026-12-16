# Accessibility

> Applies to every UI this project renders - Twig templates, JSX/TSX, static HTML - and to the JavaScript that drives it (Stimulus controllers, React components). The target is **WCAG 2.2 level AA**, the level EN 301 549 (the standard behind the European Accessibility Act) aligns with. Markup basics live in `html.md` (`lang`, landmarks, headings, `alt`, labels, native elements over ARIA) and are not repeated here; the contrast of the token set is measured once by `/design-system` (`## Contrast Audit` in `.context/ui-context.md`).
>
> **Built in, never bolted on.** Every rule below is an attribute, an element choice or a CSS line written in the first pass: it costs seconds while writing and hours when retrofitted. Never plan a separate accessibility phase, and never add a library, an overlay or an abstraction for it.

## The rules that matter most

Six error types make up almost all failures detected on real sites, year after year (WebAIM Million): low-contrast text, missing `alt`, missing form labels, empty links, empty buttons, missing `lang`. Get these right first, every time:

- Text uses a color pair validated by the Contrast Audit (see *Visual*). `alt`, labels and `lang` follow `html.md`.
- Every link and button has an accessible name: its visible text, or an `aria-label` when it shows only an icon (see *Names, roles and states*).

## Keyboard and focus

- **Everything a pointer can do, the keyboard can do.** Use the native element - `<a href>`, `<button>`, form controls - and the keyboard comes free. Never a click handler on a `<div>` or `<span>`: no `role` and `tabindex` patch makes it a real button.
- **Focus is always visible.** Never remove the outline (`outline: none`, `outline-none` or equivalent) without a `:focus-visible` replacement from the tokens, at 3:1 contrast against what surrounds it. Style `:focus-visible`, not `:focus`, so mouse clicks show no ring.
- **Focus is never hidden** by a sticky header, a cookie banner or a chat widget: set `scroll-padding-top` (and `-bottom`) to the height of sticky bars.
- **Tab order follows reading order.** Never a positive `tabindex`. `tabindex="0"` only on a custom widget that must take focus, `tabindex="-1"` only on an element focused by script (a heading, an error summary).
- **Skip link.** On pages with repeated navigation, the first focusable element is a "Skip to main content" link to `<main id="main">`, visually hidden until focused.
- **Move focus with the user.** A dialog takes focus when it opens, keeps it inside, closes with Escape and gives focus back to its trigger: the native `<dialog>` with `showModal()` or the project's dialog primitive does all of it (`ui.md` → *Dialogs*). After a client-side navigation, focus the new page's `<h1>` unless the router already announces it. After deleting an item, focus its neighbour or the list heading, never `<body>`.
- **No keyboard trap:** Tab and Escape always lead out of a widget, except a modal dialog, which Escape closes.

## Names, roles and states

- **Icon-only controls carry `aria-label`**, and the icon itself is `aria-hidden="true"`. A decorative SVG or icon next to text is `aria-hidden="true"` too.
- **The accessible name contains the visible label** (a button showing "Send" is not named "Submit form"), so voice-control users can say what they see.
- **Repeated actions are distinct:** several "Edit" links in a list each say what they edit, through visually hidden text (`Edit <span class="sr-only">invoice 42</span>`) or `aria-label`.
- **States are exposed, not only drawn:** `aria-expanded` on a disclosure or menu trigger, `aria-pressed` on a toggle button, `aria-current="page"` on the current navigation link, `aria-selected` on the active tab. Use the native `disabled` attribute; `aria-disabled="true"` only when the element must stay focusable.
- **Custom widgets follow the ARIA Authoring Practices Guide pattern** (tabs, menu, combobox, listbox, accordion), roles and keys included. First prefer a native element (`<details>`/`<summary>`, `<select>`, `<dialog>`) or the project's accessible primitives, and never strip the ARIA attributes or keyboard handlers they ship.
- **Never the `title` attribute as the only name**: it is invisible to keyboard and touch users.

## Forms and errors

- Labels, `type`, `autocomplete` and `<fieldset>` as in `html.md`. Required fields carry the `required` attribute and a visible marker explained once ("* required"), not only a color.
- **An error is text next to its field**, linked with `aria-describedby`, the field marked `aria-invalid="true"`, and it says how to fix the value ("Enter a date after today"), not only that it is wrong. Help text is linked the same way.
- **On a failed submit, focus the first invalid field** (or an error summary listing every error as links to the fields). Never only a red border, never only a toast.
- **Never ask twice** for what the user already entered in the same process: prefill it or offer to reuse it (WCAG 3.3.7).
- **Sign-in never tests memory or puzzles:** paste is never blocked, password managers work (`autocomplete="current-password"`, `"new-password"`, `"one-time-code"`), and a CAPTCHA has a non-puzzle alternative. A magic link or a passkey qualifies (WCAG 3.3.8).

## Dynamic content

- **Messages that appear without moving focus are announced:** a toast ("Saved"), a result count, an async form result. Write their text into a live region that exists in the page from the first render - `role="status"` for information, `role="alert"` for errors only. A live region inserted together with its text is not read.
- Announce only what the user needs: one live region per layout, never every update.
- A region being refreshed gets `aria-busy="true"` until done; the submit button keeps its label (`ui.md` → *Submit button loading state*).
- **Tooltips and popovers** opened on hover or focus close with Escape, stay open while the pointer moves onto them, and never hold information that exists nowhere else.
- **No time limit** without a way to extend it, and anything that moves, scrolls or updates on its own for more than five seconds (carousel, ticker) has a pause control.

## Visual

- **Contrast:** text 4.5:1, large text (24px, or 18.66px bold) 3:1; borders of inputs, icons that carry meaning, focus rings and chart lines 3:1 against their background. Use only pairs from the Contrast Audit; measure any new pair before using it, and put text on images over an overlay that guarantees the ratio. Never lighten text with opacity: it silently breaks a validated pair.
- **Never color alone:** an error, a status or a required field also has text or an icon; links inside body text are underlined.
- **Targets are at least 24×24 CSS px** (or spaced so a 24px circle around each touches no other), and primary touch actions about 44×44. Icon buttons get the size on the button, not the icon.
- **Zoom and reflow:** the page works at 320px wide and at 200% text zoom without horizontal scrolling or clipped text. Font sizes in `rem`, no fixed heights with `overflow: hidden` on text containers, zoom never disabled (`html.md`), orientation never locked.
- **Motion:** every non-essential animation, parallax and autoplay stops under `prefers-reduced-motion: reduce`. Nothing flashes more than three times per second.

## Pointer

- **Every drag has a single-pointer alternative:** reorder buttons next to a sortable list, a click or an input next to a slider, zoom buttons on a map (WCAG 2.5.7).
- Actions fire on click (pointer up), never on `mousedown` or `pointerdown`, so a misplaced press can be cancelled by moving away.

## Media and content

- Video has captions, audio a transcript (`html.md`); nothing plays sound on load.
- A passage in another language than the page gets its own `lang` attribute.
- Navigation and the help or contact link sit in the same place on every page: put them in the shared layout.

## Implementation by stack

### Twig and Stimulus

- The base layout holds the skip link, the landmarks, the `{% block title %}` and one empty `role="status"` live region; Stimulus controllers write their messages into that region instead of creating their own.
- A partial that renders a control takes a required `label` param (no `|default`) and, for icon-only variants, renders it as `aria-label`: no partial can output an unnamed button.
- A Stimulus action that shows or hides a target updates the trigger's `aria-expanded` and the target's `hidden` attribute together, in the same method.
- Render form fields through the project's form theme, which links help and error text with `aria-describedby` and sets `aria-invalid`: check what the installed theme already outputs and add only what is missing, never hand-write field markup per form.

### React and Next.js

- Accessible primitives (shadcn/ui on Radix) ship focus management, roles and keys: keep them, never remove their ARIA props. Every dialog has a `DialogTitle` (and a description or `aria-describedby={undefined}`), visually hidden with `sr-only` when the design shows none.
- When the project lints with ESLint, the `jsx-a11y` recommended rules are on: they catch missing `alt`, labels and click handlers on non-interactive elements while typing.
- The Next.js App Router announces route changes itself; other client routers move focus to the new page's `<h1>` as in *Keyboard and focus*.

### Tailwind

- `sr-only` for visually hidden text, `not-sr-only` on the skip link's focus state, `focus-visible:` for focus rings, `motion-safe:` / `motion-reduce:` for animations, `underline` on prose links.
- Never an outline-removing utility without a `focus-visible:` ring next to it.

## Check in the browser

The agent's browser verification after UI work (`tdd.md` → *Visual and browser verification*) includes, on the changed screens only: Tab through them (everything reachable, focus visible, logical order, Escape closes overlays), view them at 320px wide, and run the browser's automated accessibility check (for example axe DevTools or Lighthouse) with zero violations on the changed parts. Automated checks find only part of the issues; they never replace the rules above.

## What not to do

- No accessibility overlay or widget script: it fixes nothing in the code and adds its own barriers.
- No ARIA to turn a `<div>` into a button or a link, and no ARIA that repeats what the element already says (`<button role="button">`).
- No positive `tabindex`, no hidden focus ring, no `title` as a label, no placeholder as a label.
- No `aria-hidden="true"` on anything focusable.

## Quick Reference

| You're about to... | Instead |
|---|---|
| Put `onClick` on a `<div>` or `<span>` | `<button type="button">` (or `<a href>` when it navigates) |
| Write an icon-only button or link | `aria-label` on the control, `aria-hidden="true"` on the icon |
| Remove the focus outline | Keep it, or replace it with a `:focus-visible` ring at 3:1 |
| Show an error as a red border or a toast only | Text next to the field, `aria-describedby` + `aria-invalid`, focus the first invalid field |
| Show "Saved" in a toast | Write it into the layout's `role="status"` live region |
| Use a color pair not in the Contrast Audit, or lower text opacity | Measure it first: 4.5:1 for text, 3:1 for UI parts |
| Make a 16px icon button | Size the button to at least 24×24 (44×44 for primary touch actions) |
| Build tabs, a menu or a combobox by hand | Native element or the accessible primitive; else the ARIA APG pattern, keys included |
| Make a drag-only interaction | Add buttons or inputs doing the same with one click |
| Add an accessibility overlay script | Fix the markup |

## References

[WCAG 2.2](https://www.w3.org/TR/WCAG22/) and [What's new in 2.2](https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/) · [ARIA Authoring Practices Guide](https://www.w3.org/WAI/ARIA/apg/) · [WebAIM Million](https://webaim.org/projects/million/)
