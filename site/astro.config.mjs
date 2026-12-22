// @ts-check
import { defineConfig } from "astro/config";
import starlight from "@astrojs/starlight";
import sitemap from "@astrojs/sitemap";
import icon from "astro-icon";
import mermaid from "astro-mermaid";
import { unified } from "@astrojs/markdown-remark";
import { cspInlineScripts } from "./csp-inline-scripts.mjs";
import { remarkDocsLinks } from "./remark-docs-links.mjs";
import { remarkUnreleased } from "./remark-unreleased.mjs";

// The public site URL. Override with SITE_URL at build time
// for a one-off local build; production uses the committed
// custom-domain default (#106).
const site =
  process.env.SITE_URL ?? "https://kiwidesk.kiwicanopy.com";

export default defineConfig({
  site,
  // Opt-in link prefetching (`data-astro-prefetch` on the link).
  // Added for the Simple↔Nerd mode links (2026-08-26 split): the
  // toggle became navigation, and prefetch-on-hover is what keeps
  // it feeling like the instant switch it replaced.
  prefetch: true,
  // Scope component styles with `:where()`, as Starlight forced
  // until 0.43 (#3613): global sheets such as landing.css's
  // `.card p` rely on outranking a component's scoped rules.
  scopedStyleStrategy: "where",
  // The voices' photos come from Sanity at build time (#2369) and
  // are re-emitted under dist/, so a visitor never asks cdn.sanity.io
  // (`check-site-tokens.py` ▸ `check_no_sanity_in_dist`). The id is
  // `SANITY_PROJECT` in `src/lib/voices.ts`, restated because importing
  // it would run that file's fetch at config load; a drift ships the
  // remote URL, which that check reds.
  image: {
    remotePatterns: [
      {
        protocol: "https",
        hostname: "cdn.sanity.io",
        pathname: "/images/k8d0znuy/**",
      },
      // The looks gallery's screenshots (#1740, `src/lib/looks.ts`),
      // re-emitted under dist/ like the voices' photos.
      {
        protocol: "https",
        hostname: "raw.githubusercontent.com",
        pathname: "/KiwiCanopy/KiwiDesk-Looks/main/**",
      },
    ],
  },
  // Rewrite the canonical docs' GitHub-style `.md` links to
  // Starlight routes and drop their duplicate H1 (see the plugin),
  // and badge a `:::unreleased` block (#1232). Starlight
  // registers `remark-directive` for its own asides, so the block
  // is already parsed by the time these transformers run; an
  // unhandled one renders as a bare <div> with no trace of the
  // marker, which is why check-site-tokens.py asserts on the
  // BUILT pages rather than on this list.
  //
  // On `markdown.processor`, never the deprecated
  // `markdown.remarkPlugins` array (#985): that shim drops the
  // plugins with a `console.warn` the day anything configures a
  // processor that is not unified, leaving a green build. The
  // argument is in .claude/rules/site-docs-pipeline.md ▸ "The docs plugin rides
  // `markdown.processor`", and the built pages are guarded by
  // scripts/check-site-tokens.py ▸ check_markdown_pipeline.
  markdown: {
    processor: unified({
      remarkPlugins: [remarkDocsLinks, remarkUnreleased],
    }),
  },
  integrations: [
    // Renders ```mermaid fenced blocks in docs as diagrams,
    // client-side, with light/dark synced to the site theme
    // (`autoTheme` reads the `data-theme` Starlight sets). Must
    // precede Starlight so its remark/rehype pass runs first
    // (astro-mermaid ordering requirement). GitHub renders the
    // same fenced blocks natively, so the source stays one form.
    // Dagre, because mermaid 12's default ELK adds about 540 KB of
    // compressed JS to every page carrying a diagram.
    mermaid({
      autoTheme: true,
      mermaidConfig: { layout: "dagre" },
    }),
    // Declared rather than inherited. Starlight registers
    // `@astrojs/sitemap` itself only when the integration list
    // does not already carry one, so naming it here is how its
    // options become reachable — and without options it swept up
    // every route, including the six locale marketing URLs that
    // `src/pages/sitemap.xml.ts` already submits *with* hreflang
    // alternates. Two sitemaps listing the same URL, one
    // annotated and one bare, is not redundancy a crawler
    // resolves in our favour; it is two answers. It also carried
    // the noindex legal pages, which is the opposite of what
    // noindex is for.
    //
    // So this one owns `/docs/**` and nothing else. A whitelist,
    // not a blacklist: a new docs page joins automatically, while
    // a new marketing route has to be added to that route's
    // `paths` list, which is where its alternates come from
    // anyway.
    sitemap({ filter: (page) => page.includes("/docs/") }),
    icon(),
    starlight({
      title: "KiwiDesk",
      description:
        "A tiling window manager for macOS — flat arrays, " +
        "Lua config, seven layouts.",
      // Icon-only mark in the header (the stacked wordmark is
      // too tall for the top bar); the "KiwiDesk" title sits
      // beside it. Masters are symlinked from repo-root assets/.
      // One mark in both themes (#479) — the symbol holds its
      // kiwi green, so there is no light/dark pair to declare.
      logo: { src: "./src/assets/brand/logo.svg" },
      favicon: "/favicon.svg",
      // The raster pair FaviconLinks.astro adds to the hand-written pages;
      // Google Search shows no SVG favicon.
      head: [
        { tag: "link", attrs: { rel: "icon", href: "/favicon.png", type: "image/png", sizes: "96x96" } },
        { tag: "link", attrs: { rel: "apple-touch-icon", href: "/apple-touch-icon.png" } },
      ],
      social: [
        {
          icon: "github",
          label: "GitHub",
          href: "https://github.com/KiwiCanopy/KiwiDesk",
        },
      ],
      // Append a quiet KiwiCanopy parent-brand mention below the
      // default docs footer (see src/components/Footer.astro).
      components: {
        Footer: "./src/components/Footer.astro",
        Head: "./src/components/DocsHead.astro",
      },
      customCss: ["./src/styles/theme.css"],
      // src/pages/404.astro owns the 404 (#635). A user page already
      // outranks an injected route, so Starlight's stock one loses
      // either way — but leaving it injected logs a duplicate-route
      // collision that Astro warns "will result in a hard error in
      // following versions". Withdrawing it here is the difference
      // between a working override and a future build failure.
      disable404Route: true,
      // Docs live under /docs/* (repo docs/ is symlinked into
      // src/content/docs/docs/). The landing page at / is a
      // custom Astro page, not Starlight.
      sidebar: [
        {
          label: "Start Here",
          items: [
            { label: "Overview", slug: "docs" },
            { label: "User Guide", slug: "docs/user-guide" },
            {
              label: "Spaces & Desktops",
              slug: "docs/spaces-and-desktops",
            },
          ],
        },
        {
          label: "Reference",
          items: [
            { label: "Lua Reference", slug: "docs/lua-reference" },
            { label: "CLI & IPC", slug: "docs/cli" },
            { label: "Actions", slug: "docs/commands" },
            {
              // A user-facing page of its own (bugs-by-design):
              // split out of the contributor Design Decisions doc
              // so it owns a real sidebar entry + active state.
              label: "Accepted Limitations",
              slug: "docs/accepted-limitations",
            },
            { label: "Performance", slug: "docs/performance" },
          ],
        },
        {
          label: "Recipes",
          items: [
            { label: "Overview", slug: "docs/recipes" },
            { label: "SketchyBar", slug: "docs/recipes/sketchybar" },
            {
              label: "JankyBorders",
              slug: "docs/recipes/jankyborders",
            },
            { label: "More Recipes", slug: "docs/recipes/misc" },
          ],
        },
        {
          label: "Contributing",
          items: [
            { label: "Architecture", slug: "docs/architecture" },
            {
              label: "Design Decisions",
              slug: "docs/design-decisions",
            },
            {
              label: "Settings UI Patterns",
              slug: "docs/ui-patterns",
            },
            {
              label: "Feature Name Policy",
              slug: "docs/localization-naming",
            },
            { label: "Translating", slug: "docs/translating" },
          ],
        },
      ],
    }),
    cspInlineScripts(),
  ],
});
