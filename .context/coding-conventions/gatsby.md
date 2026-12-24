# Gatsby

> Scope: `src/` - plain client-rendered React mounted by Gatsby (no server/client component split, no App Router). Pairs with `typescript.md` for language-level rules, `tailwind.md` for styling, and `tdd.md` for tests. Modeled on a Gatsby content site fed by a Markdown CMS.
>
> **Builds on `react.md`, which applies in full**: the hook/component split, one-liner effects, derived values in the hook, pure helpers, one component per file, component rules, state management, file and folder structure. This file holds only what Gatsby requires on top of it. Where `react.md` speaks of islands and their props, read pages and their GraphQL data.

### Data - GraphQL at build time

Content comes from Gatsby's GraphQL layer at build time (sourced from the CMS, for example Markdown under `content/`), never from a client-side fetch.

- **Page queries stay in the page or template file**: `export const query = graphql\`...\`` cannot move into a hook. Gatsby passes the result as the `data` prop; the component hands it to its hook (`usePostTemplate({ data })`).
- **`useStaticQuery` lives in a hook, one per file.** A query reused across components gets its own hook (`useSiteMetadata`); a component hook needing a second static query calls that hook instead of a second `useStaticQuery`.
- **Static queries take no variables**: data that depends on a parameter (a slug, a page number) belongs in a page query, with the variables passed by `createPage` in `gatsby-node.ts`.
- Shared GraphQL fragments live in `src/queries/`.

### Build-time rendering

Every page is rendered in Node.js during the build, where `window`, `document` and `localStorage` do not exist. Read them only inside a hook handler run by an effect or an event, never at module level or during render.

### Routing and links

- `src/pages/` holds the file-based routes; `src/templates/` holds the templates of pages created in `gatsby-node.ts`.
- Internal links use `Link` from `gatsby` (prefetching, client-side navigation), and programmatic navigation uses `navigate`; a plain `<a>` is only for external URLs or pages Gatsby does not handle.

### Assets and configuration

- Static assets are imported (`import img from "../images/x.jpg"`) so webpack processes them; `src/images/` replaces the folder of `react.md` → *Imported images*; never reference `src/images/` by string path. Images render through `gatsby-plugin-image` (see `performance/gatsby.md`).
- A value the browser reads comes from an environment variable prefixed `GATSBY_`, referenced in full (`process.env.GATSBY_API_URL`, never destructured from `process.env`, which Gatsby cannot replace), and exposed through the constants module `react.md` requires. Unprefixed variables exist only in Node.js code (`gatsby-node.ts`, `gatsby-config.ts`). A change needs a rebuild.
- CMS-authored raw HTML (`dangerouslySetInnerHTML`, `rehypeRaw` through a Markdown renderer) is a deliberate, reviewed pattern - see `security.md` before adding a new raw-HTML render path or wiring one to non-CMS input.

### Testing

`react.md` → *Testing* applies. `gatsby-*.ts` configuration, templates' page queries and GraphQL fragments are verified by running the build.

---

## Quick Reference

| You're about to... | Instead |
|---|---|
| Move a page query into a hook | Keep `export const query` in the page/template file; pass `data` to the hook |
| Call `useStaticQuery` twice in one file | Move the second query into its own reusable hook |
| Fetch build-time content in the browser | A page query or `useStaticQuery` |
| Read `window`/`localStorage` at module level or in render | A hook handler run by an effect |
| `<a href="/blog">` for an internal page | `Link` from `gatsby` |
| `const { GATSBY_API_URL } = process.env` | `process.env.GATSBY_API_URL`, through the constants module |
| Reference `src/images/x.jpg` by string path | `import x from "../images/x.jpg"` |
| Add a new `dangerouslySetInnerHTML`/raw-HTML path | Check `security.md` first - confirm the source is CMS-authored, trusted content |
