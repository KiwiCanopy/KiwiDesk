---
paths:
  - "site/remark-*"
  - "site/astro.config*"
  - "site/package*"
---

# The docs plugins and the Markdown processor

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## The docs plugin rides `markdown.processor` (#985)

`remark-docs-links.mjs` is what lets one `docs/` file read
correctly on both surfaces: it drops the `# H1` Starlight already
renders from frontmatter, and rewrites relative `.md` cross-links
into Starlight routes. **Hand it to `unified({ remarkPlugins:
[...] })` on `markdown.processor`, never to the deprecated
`markdown.remarkPlugins` array, and keep
`@astrojs/markdown-remark` declared in `site/package.json`.**

That array is a compat shim, and it is easy to read as more
broken than it is — the issue that filed this did. It *migrates*
the plugins onto a unified processor when **none** is configured,
which is why it worked here for as long as it did; it
`console.warn`s and DROPS them only once something configures a
processor that is not unified (both branches run directly against
the installed astro 7.2.6, 2026-08-27). Which is a plausible next
edit rather than a hypothetical: `astro-mermaid` already branches
on `markdown.processor?.name` and carries a `satteri()` arm, and
Sätteri is the schema default the moment nothing else claims the
slot. A dropped plugin leaves the build green and every docs page
shipping two `<h1>`s and prose cross-links the host has no route
for.

Declaring the package is the smaller half, and it stands on its
own ground: this config now `import`s `unified` from it directly.
It reaches the tree over `@astrojs/starlight → @astrojs/mdx →
@astrojs/markdown-remark`, a hard edge at an exact version but
two `^` ranges deep, and it is an *optional* peer of `astro` and
Starlight themselves (astro 7.2.6 / starlight 0.41.8,
2026-08-27), so nothing there is obliged to keep supplying it.
Neither half fails quietly — an absent package is an unresolvable
import, and the old shim threw with the install command in its
message — which is why this is worth doing early rather than
urgently.

**Guard the artifact, not the config**, for the 404 check's
reason ([site-routes.md](site-routes.md)): the config API is
what keeps moving, and the next
upstream rearrangement takes this same shape whatever it renames.
`scripts/check-site-tokens.py` ▸ `check_markdown_pipeline` holds
every built page to exactly one `<h1>`, to no site-relative `.md`
href — an absolute one on another host is a link to the canonical
doc on GitHub and stays — and to every site-relative href
resolving against what the build actually emitted, which is what
catches the plugin rewriting links against the site root when its
slug derivation falls back to `""`. It also holds the docs corpus
to still carrying Starlight's heading anchors, because the
processor is ours to construct now and Starlight only `warn`s
when handed one it cannot drive. Reverting the config change
alone does not red it, by design: the invariant is what the
artifact says, not which API expresses it. On the site gate for
the reason the feed check is ([site-gate.md](site-gate.md)).

**A plugin-only edit does not invalidate Astro's content
store**, so `npm run build` re-emits `dist/` from the previous
render and a local check reads stale output as confirmation
(measured 2026-09-07, `guard-prover`: a mutation that dropped the
badge's title came back green twice). `rm -rf dist` is not
enough — the cache is `node_modules/.astro/data-store.json`,
keyed on the source file's digest. Delete that too when
verifying a change to `remark-unreleased.mjs` or
`remark-docs-links.mjs` by rebuilding. CI never hits it, which is
exactly why it costs a local afternoon rather than a red build.
