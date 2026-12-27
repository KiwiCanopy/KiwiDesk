#!/usr/bin/env python3
"""Guard the site's shared brand decisions (#635, #106).

The checks below all DERIVE what they assert from the tree rather
than restating it here — a literal in this file would just be one
more copy to drift. They are numbered as a reader's map, not as a
register: add one and give it a number, rather than keeping a
count in this sentence for the next author to falsify.

1. `brand-tokens.css` is the one raw brand-color layer. Its hexes
   appear nowhere else under `site/src`, and both role-mapping
   stylesheets import it.

2. The light-mode accent-as-text green equals the 50/50 midpoint of
   the brand's fill green and forest ink in that token layer.

   What this does NOT cover: it pins the *relationship*, and both
   endpoints are in-tree and mutable. Retune the fill green, then
   dutifully re-derive everything downstream here but not in
   kiwicanopy.com / KiwiCV, and this passes while the brand family
   splits — which is the most likely way it actually happens. So
   **any edit to the fill green or the forest ink still needs the
   cross-repo check by hand.**
3. That green clears WCAG AA (4.5:1) as text on both tokenized light
   backgrounds. Agreement alone would happily pass the raw fill
   green, which is ~2.3:1.
4. The built 404 is the branded page. `src/pages/404.astro` and
   `disable404Route: true` in astro.config.mjs must move together,
   and BOTH one-sided failures are silent: without the flag Astro
   only *logs* a duplicate-route collision (a log line fails no
   build), and with the flag but no user page Starlight's stock
   route is withdrawn and NOTHING is emitted — Cloudflare then
   serves its own generic 404 forever. Asserting on the artifact
   catches both, plus a rename of the page and an upstream rename
   of the option, which a config-pair check cannot.
5. The two sitemaps submit disjoint URL sets, and neither carries
   a noindex legal page. Also artifact-read: that contract lives
   between a `filter` callback in astro.config.mjs and a
   hand-maintained `paths` array, and nothing else can see the two
   disagree.
6. Every `:::unreleased` block in the docs corpus reached the
   reader as a badge (#1232). Artifact-read for the same reason as
   4: the marker dies both by shipping verbatim as prose and by
   rendering as a bare wrapper with no trace of itself, and both
   leave a green build. The marker's grammar is not restated here
   — `scripts/unreleased-strip` owns it and this loads it.
   `site/test-unreleased.mjs` is the other half; see that check's
   own note on what it cannot do alone.
7. The "Next on my list" file is served where the app fetches it,
   in a format the app reads (#1813). Artifact-read, with the name
   and the formats read off the app's own Swift source.
8. Every built page declares a raster favicon. Google Search takes
   no SVG favicon, so a head carrying only `/favicon.svg` shows a
   generic icon in results on a green build.
9. The /looks gallery draws at least one look in every locale
   (#1740), the watcher for `src/lib/looks.ts`'s silent fallback.
   The looks' own colors reach the built pages only, as inline
   custom properties, so rule 1's scan of `site/src` never meets
   them and needs no exemption; a look color written into source
   would be a brand-layer question like any other hex.
10. Every indexable page carries a link-preview card that exists,
   is the size its tags state, and is its page family's card in
   the page's own language, with that card's catalog alt text.
11. `site.yml`'s list of inputs names everything this gate runs,
   imports or reads from outside the site, because a wrong skip
   passes a required check with nothing built. It sees the build
   job's scripts and their repo imports, literal joins onto this
   file's repo root, symlinks under the site, and literal `../` paths
   that resolve out of the site from the file holding them, or
   `process.cwd(), "..", name, ...` from the site. A read through a helper
   or a computed path goes unseen, and so does `extract-keys`' own
   root, whose joins are mostly for the app mode the gate never takes.
12. No inline script runs without its hash: every page's own script
   policy precedes its first script, allows each inline script it
   carries, and no element uses an `on*` attribute, which a hash
   cannot allow.

13. `/llms.txt` lists the user-facing docs pages and nothing else
   (#3213): every link is a built raw copy under `/llms/` of the
   stated size, each copy is its `docs/` source past the frontmatter,
   the set is the sidebar minus its contributor group, and the
   prefix is noindex and in no sitemap. Both paths are permanent,
   so they are pinned here by name.

14. Every release image `changelog.json` names is served, and each
   changelog page draws it with its size, alt and lazy load; the
   update feed carries none, since Sparkle stays text-only
   (owner ruling 2026-11-19).

KNOWN LIMIT. This reads CSS with regexes, not a parser, so treat it
as a net for ordinary edits rather than proof. `CONSUMERS` names the
two role-mapping stylesheets by hand; add any future consumer there.

Usage: scripts/check-site-tokens.py --dist site/dist

Paths are resolved against the repo root, so it runs from
anywhere. --dist is required by the artifact checks and takes a path rather
than defaulting, so a missing build directory is an error instead
of a silently skipped assertion.
"""

# macOS still ships Python 3.9 as `python3`, which evaluates
# annotations eagerly and chokes on `str | None`. CI runs newer, so
# without this the script would pass there and fail on the machine
# a developer actually runs it from.
from __future__ import annotations

import argparse
import base64
import hashlib
import html.parser
import importlib.machinery
import importlib.util
import io
import json
import os
import pathlib
import re
import sys
import urllib.parse
import xml.etree.ElementTree as ET

REPO = pathlib.Path(__file__).resolve().parent.parent

# The exact namespace Sparkle binds its elements to.
SPARKLE_NS = (
    "http://www.andymatuschak.org/xml-namespaces/sparkle"
)
STYLES = REPO / "site" / "src" / "styles"
SRC = REPO / "site" / "src"
TOKENS = STYLES / "brand-tokens.css"
CONSUMERS = (STYLES / "theme.css", STYLES / "landing.css")
HEX = re.compile(r"#[0-9a-fA-F]{6}\b")
H1_TAG = re.compile(r"<h1[\s>]", re.I)
HREF = re.compile(
    r"""(?<![-\w])href\s*=\s*["']([^"']*)["']""", re.I
)
ABSOLUTE_URL = re.compile(r"[a-z][a-z0-9+.-]*:", re.I)
# The class Starlight puts on the anchor beside every heading
# its own remark/rehype pass rewrites.
STARLIGHT_ANCHOR = "sl-anchor-link"
# A <code> or <pre> element in a built page: where a marker is
# an example rather than a marker. The MARKDOWN side of that
# rule belongs to `scripts/unreleased-strip` and is read from
# there — see `unreleased_parser`.
MARKUP_CODE = re.compile(
    r"<(pre|code)\b.*?</\1>", re.I | re.S
)
TOKEN_DECL = re.compile(r"(--kiwi-[a-z0-9-]+)\s*:\s*([^;}]+)")
SCAN_SUFFIXES = {".css", ".astro", ".ts", ".js", ".mjs"}
LIGHT = (
    r"[^{}]*\[\s*data-theme\s*[|~^$*]?=\s*['\"]?light['\"]?"
    r"\s*[isIS]?\s*\][^{}]*\{"
)

def fail(msg: str) -> None:
    sys.exit(f"check-site-tokens: {msg}")


def source(path: pathlib.Path) -> str:
    """`path` with block and JSX comments stripped."""
    return re.sub(r"/\*.*?\*/", "", path.read_text(), flags=re.S)


def source_without_comments(path: pathlib.Path) -> str:
    """Source with block, JSX, and ordinary line comments removed."""
    text = source(path)
    return re.sub(r"(?<!:)//[^\n]*", "", text)


def token_map() -> dict[str, str]:
    if not TOKENS.is_file():
        fail(f"missing {TOKENS.relative_to(REPO)}")
    found = TOKEN_DECL.findall(source_without_comments(TOKENS))
    if not found:
        fail(f"{TOKENS.relative_to(REPO)} declares no brand tokens")
    tokens = {}
    for name, raw in found:
        value = raw.strip()
        if name in tokens:
            fail(f"{TOKENS.relative_to(REPO)} repeats {name}")
        if not HEX.fullmatch(value):
            fail(f"{TOKENS.relative_to(REPO)} declares {name} as "
                 f"`{value}`, not a six-digit hex")
        tokens[name] = value.lower()
    if len(tokens) != len(found):
        fail(f"{TOKENS.relative_to(REPO)} repeats a token name")
    return tokens


def check_token_layer(tokens: dict[str, str]) -> None:
    owners = {value: name for name, value in tokens.items()}
    for path in sorted(SRC.rglob("*")):
        if path == TOKENS or path.suffix not in SCAN_SUFFIXES:
            continue
        body = source_without_comments(path)
        declared = TOKEN_DECL.search(body)
        if declared:
            fail(f"{path.relative_to(REPO)} declares {declared.group(1)}; "
                 f"brand tokens belong in {TOKENS.relative_to(REPO)}")
        for hit in HEX.findall(body):
            if hit.lower() in owners:
                fail(
                    f"{path.relative_to(REPO)} repeats {owners[hit.lower()]} "
                    f"as {hit}; use var({owners[hit.lower()]})"
                )
    needle = f'@import "./{TOKENS.name}";'
    for path in CONSUMERS:
        body = source_without_comments(path).lstrip()
        if not body.startswith(needle):
            fail(f"{path.name}: `{needle}` must be its first rule")


def light_role(path: pathlib.Path, prop: str) -> str:
    """Return the cascade-winning light-theme value for `prop`."""
    values = []
    body = source(path)
    for match in re.finditer(LIGHT, body):
        block = body[match.end() :].split("}", 1)[0]
        found = re.findall(re.escape(prop) + r"\s*:\s*([^;}]+)", block)
        if found:
            values.append(found[-1].strip())
    if not values:
        fail(f"{path.name}: no light-theme {prop} declaration")
    if any("!important" in value for value in values):
        fail(f"{path.name}: {prop} must not use !important")
    return values[-1]


def midpoint(a: str, b: str) -> str:
    """Per-channel 50/50 blend, rounding half up (as #506c37 does)."""
    ca = [int(a[i : i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i : i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{(x + y + 1) // 2:02x}" for x, y in zip(ca, cb))


def relative_luminance(color: str) -> float:
    def channel(value: int) -> float:
        c = value / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (channel(int(color[i : i + 2], 16)) for i in (1, 3, 5))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(fg: str, bg: str) -> float:
    a, b = relative_luminance(fg), relative_luminance(bg)
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)


def badge_ground(css_class: str) -> str:
    """The token `.<css_class>` paints its background with.

    Derived from the rule itself so the contrast clause below
    measures the ground the badge is actually drawn on — naming
    the token here instead is how a guard keeps passing after the
    thing it watches has moved (#1232).
    """
    text = source(STYLES / "theme.css")
    rule = re.search(
        rf"\.{re.escape(css_class)}\s*\{{([^}}]*)\}}", text
    )
    if not rule:
        fail(
            f"theme.css carries no `.{css_class}` rule — the "
            "unreleased badge's ground is read from it (#1232)"
        )
        return ""
    paint = re.search(
        r"background\s*:\s*var\(\s*(--[a-z0-9-]+)\s*\)",
        rule.group(1),
    )
    if not paint:
        fail(
            f"theme.css: `.{css_class}` no longer paints its "
            "background from a var() — this check reads the "
            "badge's ground off that declaration rather than "
            "naming a token of its own (#1232)"
        )
        return ""
    return paint.group(1)


def check_accent(tokens: dict[str, str]) -> None:
    fill = tokens.get("--kiwi-flesh")
    ink = tokens.get("--kiwi-ink")
    text = tokens.get("--kiwi-flesh-text")
    if not fill or not ink or not text:
        fail("token layer needs --kiwi-flesh, --kiwi-ink, and "
             "--kiwi-flesh-text")
    expected = midpoint(fill, ink)
    if text != expected:
        fail(f"--kiwi-flesh-text is {text}, not the {expected} midpoint "
             f"of {fill} and {ink} (#635)")
    expected_role = "var(--kiwi-flesh-text)"
    roles = (
        (STYLES / "theme.css", "--sl-color-accent"),
        (STYLES / "landing.css", "--accent"),
    )
    for path, prop in roles:
        value = light_role(path, prop)
        if value != expected_role:
            fail(f"{path.name}: light {prop} is `{value}`, not "
                 f"`{expected_role}`")
    for surface in ("--kiwi-cream", "--kiwi-snow"):
        bg = tokens.get(surface)
        if not bg:
            fail(f"token layer needs {surface} for the contrast check")
        ratio = contrast(text, bg)
        print(f"contrast {ratio:.2f}:1 on {surface} {bg}")
        if ratio < 4.5:
            fail(f"{text} is {ratio:.2f}:1 on {bg}, below WCAG AA")

    # The unreleased badge's title is the accent as TEXT on a
    # Starlight gray, a pairing the brand tokens above cannot see
    # (#1232). The GROUND is read off the badge's own rule rather
    # than named here: a check that hand-wrote the token would
    # keep measuring it after the badge moved to a darker one, and
    # `guard-prover` proved exactly that against the first draft —
    # switching the rule to gray-6 (4.32:1, below AA) left this
    # output byte-identical.
    # The WRAPPER paints the ground; the title is the text on it.
    wrapper, _ = unreleased_classes()
    ground_token = badge_ground(wrapper)
    ground = light_role(STYLES / "theme.css", ground_token)
    if not ground.startswith("#"):
        fail(
            f"theme.css: light {ground_token} is `{ground}`, and "
            "the unreleased badge's title is drawn on it — this "
            "check needs a hex to measure"
        )
    ratio = contrast(text, ground)
    print(f"contrast {ratio:.2f}:1 on {ground_token} {ground}")
    if ratio < 4.5:
        fail(
            f"the unreleased badge's title is {text} on {ground} "
            f"({ground_token}), {ratio:.2f}:1 — below WCAG AA "
            "(#1232). Either move the badge to a lighter ground "
            "or retune the accent."
        )


def check_branded_404(dist: pathlib.Path) -> None:
    page = dist / "404.html"
    if not page.is_file():
        fail(
            f"{page} is missing. Static hosting serves it for every "
            "unmatched path, so with no artifact Cloudflare falls "
            "back to its own generic 404. Either src/pages/404.astro "
            "was removed or renamed while astro.config.mjs still "
            "sets disable404Route (which withdraws Starlight's stock "
            "route), or the build did not run (#635)."
        )
    # A class only the branded page emits. Starlight's stock 404 and
    # Cloudflare's fallback carry no such marker, so this separates
    # "a 404 exists" from "OUR 404 shipped".
    if "nf__code" not in page.read_text():
        fail(
            f"{page} exists but is not the branded page — no "
            "`nf__code` marker. Starlight's stock 404 outranking "
            "ours, or disable404Route lost to an upstream rename "
            "(#635)."
        )
    print(f"{page.relative_to(REPO)} is the branded 4-kiwi-4 page")


def check_appcast(dist: pathlib.Path) -> None:
    """Sparkle's feed must be served, at the URL every build bakes in.

    This lives on the SITE gate rather than in the Swift suite, and
    that placement is the whole point. `site/**` is on
    `.github/ci-ignore.txt`, so a change confined to the site skips
    the macOS jobs — which is exactly the change that could delete
    this file. A guard in a suite that does not run for the edit it
    is watching guards nothing; `site.yml` runs on every `site/**`
    PR, so it is the gate that can actually catch it
    (`CiPathFilterTests` is what refused the other placement), and
    `changelog.yml` runs it again on the sync PR, which fires no
    workflows of its own.

    Read from the BUILT output, not from `public/`: what matters is
    the file Cloudflare serves, and `public/` reaching `dist/` is an
    Astro behaviour rather than a promise this repo controls.

    Losing this is unrecoverable in the strict sense — an installed
    copy reads one URL forever, so a 404 here is an error dialog on
    the screen of every user who ever installed KiwiDesk, with no
    way to reach them (docs/design-decisions.md, "No distribution
    channel without an update path").

    **What it does NOT check: that the feed offers anything.** An
    itemless channel is well-formed and passes here, deliberately —
    it is the correct state before the first signed release. The
    guard that a PUBLISHED release actually reaches the feed is
    `appcast-sync --release`, run by `changelog.yml`; this one
    answers "is it served, and is it a feed".
    """
    # `.read_text()`, never `source()`. That helper strips JSX
    # block comments, and a shell script opens one every time it
    # globs — `for locale_file in "$LOCALES"/*.json` begins a
    # span that swallows the plist and everything else up to the
    # next `*/`. Read through it, this reported "no SUFeedURL
    # declared" for a plist that was plainly there.
    build = (REPO / "scripts" / "build-app.sh").read_text(
        encoding="utf-8"
    )
    match = re.search(
        r"<key>SUFeedURL</key>\s*<string>(?P<url>[^<]+)</string>",
        build,
    )
    if not match:
        fail(
            "scripts/build-app.sh declares no SUFeedURL, so the "
            "feed this checks for has no shipped URL to answer."
        )
    url = match.group("url")
    parts = urllib.parse.urlsplit(url)

    # The WHOLE path, not the basename. Checking only the last
    # component means a feed URL that ever gains a directory
    # segment is looked for at the wrong place, found, and passes
    # green while the shipped URL 404s — the exact false green
    # this check exists to make impossible.
    relative = parts.path.strip("/")
    if not relative:
        fail(f"SUFeedURL names no path to serve: {url}")
    served = dist.joinpath(*relative.split("/"))

    # The host, too. Nothing else covers it: `build-app.sh` is
    # outside site.yml's path filter, so a host typo would ship
    # with no gate having read it. One derivation, in
    # `canonical_host` — three readings of the same regex is how
    # they end up disagreeing.
    expected_host = canonical_host()
    if parts.netloc != expected_host:
        fail(
            f"SUFeedURL points at {parts.netloc} but the site "
            f"is published at {expected_host}. Every build ever "
            "shipped reads that host and no other."
        )

    if not served.is_file():
        fail(
            f"{served} is missing, but every KiwiDesk build ships "
            f"SUFeedURL={url}. An installed copy reads that URL and "
            "no other, so this file 404ing is a permanent update "
            "error for everyone who already installed. It is "
            "generated by scripts/appcast-sync — rebuild it rather "
            "than writing one by hand."
        )

    # PARSED, not grepped. Substring checks for `<rss` and the
    # namespace are satisfied by a truncated file — a half-written
    # feed keeps both and still fails in Sparkle, which parses it
    # with NSXMLDocument and then runs XPath /rss/channel/item.
    text = served.read_text(encoding="utf-8")
    try:
        root = ET.fromstring(text)
    except ET.ParseError as error:
        fail(
            f"{served} is not well-formed XML ({error}). Sparkle "
            "reports a malformed feed as an update error, which "
            "is the same failure as a 404 with a more confusing "
            "message."
        )
    if root.tag != "rss" or root.find("channel") is None:
        fail(
            f"{served} parses but is not an appcast — Sparkle "
            "looks for /rss/channel/item and would find nothing."
        )
    # The DECLARED namespaces, collected from the parse rather
    # than matched as a substring. `SPARKLE_NS in text` looked
    # equivalent and is not: a feed declaring
    # `…/xml-namespaces/sparkle-v2` contains the correct URI as a
    # prefix of a wrong one and passed, while Sparkle would bind
    # nothing and silently ignore every `sparkle:` element in the
    # file — the signatures among them.
    declared = {
        uri
        for _, (_, uri) in ET.iterparse(
            io.StringIO(text), events=("start-ns",)
        )
    }
    if SPARKLE_NS not in declared:
        fail(
            f"{served} declares {sorted(declared) or 'no'} "
            f"namespace(s), not {SPARKLE_NS}. Without the exact "
            "URI Sparkle binds no sparkle: element, signatures "
            "included."
        )
    items = root.findall("./channel/item")
    print(
        f"{served.relative_to(REPO)} answers the shipped "
        f"SUFeedURL ({url}), {len(items)} item(s)"
    )


def check_promoted_download(dist: pathlib.Path) -> None:
    """The download the site promotes is the one the data names,
    and nothing offers a download the data does not carry (#904).

    This lives on the SITE gate rather than in a Swift suite for
    the reason `check_appcast` does: `site/**` is on
    `.github/ci-ignore.txt`, so a change confined to the site
    skips the macOS jobs — and a change confined to the site is
    exactly the one that could drop the button or point it
    somewhere else. `CiPathFilterTests` refuses the other
    placement outright.

    It reads the BUILT pages, not the components: a guard over
    rendered output that greps the source proves the source says
    something, never that a visitor receives it.

    Two directions, asserted over different things on purpose:

    - **Offered.** Every landing and guide page must carry the
      promoted URL as an anchor `href`. Asserting it merely
      APPEARS on the page is vacuous — the JSON-LD graph embeds
      the same URL as metadata, so a page that had lost every
      button would still contain the string and pass. The first
      draft of this check did exactly that.
    - **No strays.** Every `.dmg` URL anywhere in any built page
      — anchors, JSON-LD, inline scripts, data attributes — must
      be one the data RECORDS. Not the promoted one: the
      changelog page offers each release its own image, so the
      second release to ship one would otherwise fail this check
      inside `changelog.yml`'s own build step and strand the
      notes and the appcast on the release that just published.
      Membership is the rule; equality belongs only to the pages
      that promote.

    **The promoted release is chosen by DATE here, deliberately
    not by position.** `download.ts` takes the first entry with a
    download because `changelog-sync` emits newest-first; if this
    guard re-derived it the same way, both would pick the same
    wrong release the day that ordering changed and stay green.
    Picking independently is what makes the agreement evidence.

    What it does not see, stated rather than implied: presence is
    per PAGE, not per affordance. A page carrying three download
    buttons still passes with two removed. The page-level
    question — did this locale stop offering the download at all
    — is the one whose failure is silent and total; a single
    button lost among several is a visible layout change that
    review catches. A per-site count would pin a number that
    legitimately moves.
    """
    data = REPO / "site" / "src" / "data" / "changelog.json"
    try:
        releases = json.loads(
            data.read_text(encoding="utf-8")
        )["releases"]
    except (OSError, KeyError, json.JSONDecodeError) as error:
        fail(f"cannot read {data} ({error})")
        return

    carriers = [
        r
        for r in releases
        if isinstance(r.get("download"), str) and r["download"]
    ]
    recorded = {r["download"] for r in carriers}

    def newest(entry: dict) -> tuple:
        """Sort key: date, then version numerically.

        The version tiebreak is not decoration. `max` returns the
        FIRST maximal element, so keying on date alone would fall
        back to the file's own order the moment two releases
        shared a date — which is the newest-first assumption this
        derivation exists to avoid, coming back through a side
        door. A same-day patch release is the ordinary case that
        would trigger it.
        """
        parts = str(entry.get("version", "")).split(".")
        number = tuple(
            int(part) if part.isdigit() else 0 for part in parts
        )
        return (str(entry.get("date", "")), number)

    promoted = (
        max(carriers, key=newest)["download"] if carriers else None
    )

    # Landing and guide pages are found by markers only their own
    # components emit, never by enumerating locales: `site/**`
    # already hand-lists the locale set in about a dozen places
    # (`docs/translating.md` owns that grep), and a thirteenth
    # would let a new locale ship an unchecked page silently.
    every = sorted(dist.rglob("*.html"))
    html = {p: p.read_text(encoding="utf-8") for p in every}
    landing = [p for p in every if 'id="modeToggle"' in html[p]]
    guides = [p for p in every if "learn-install" in html[p]]
    for label, pages in (("landing", landing), ("guide", guides)):
        if not pages:
            fail(
                f"no built {label} pages found — the marker this "
                "check finds them by has moved"
            )
            return

    anchor = re.compile(r'href="([^"]*\.dmg)"')
    anywhere = re.compile(r'https?://[^\s"\'<>\\]+\.dmg')

    for page in every:
        strays = {
            url
            for url in anywhere.findall(html[page])
            if url not in recorded
        }
        if strays:
            fail(
                f"{page.relative_to(dist)} names a disk image the "
                f"data does not record: {sorted(strays)}"
            )

    if promoted is None:
        print("no promoted download recorded; no page offers one")
        return

    missing = [
        str(p.relative_to(dist))
        for p in landing + guides
        if promoted not in set(anchor.findall(html[p]))
    ]
    if missing:
        fail(
            "these pages do not link the promoted download: "
            f"{missing}"
        )
    print(
        f"promoted download {promoted} linked from "
        f"{len(landing)} landing and {len(guides)} guide page(s); "
        f"{len(recorded)} recorded image(s) allowed elsewhere"
    )


def check_guide_routes(dist: pathlib.Path) -> None:
    """Every guide and gallery route the APP links is one the site
    serves (#1019, #1740).

    The tour's closing card and Settings' first-run banner point at
    `/guide/`, and Browse looks… at `/looks/`, in the reader's own
    language where the site has that route.
    `SupportLinks.guideRoutes` and `SupportLinks.looksRoutes` are
    the app's copies of which locales those are — a list in one tree naming pages in
    another, which is where a hand-kept claim rots.

    On the SITE gate for `check_promoted_download`'s reason:
    `site/**` is on `.github/ci-ignore.txt`, so a change confined
    to the site skips the macOS jobs — and a site restructure
    that drops `/de/guide/` is exactly the change that would
    otherwise land with the app still linking it, silently, into
    a 404 reached from the first window every user sees.
    `CiPathFilterTests` refuses the Swift placement outright.

    ONE direction, deliberately. A locale the site GAINS does not
    fail: the app keeps sending that reader to a live English
    page until someone widens the Swift list, which is the safe
    way to be stale. Only claiming a route that does not exist
    costs the reader anything.

    Reads the BUILT pages rather than `src/pages/`, for
    `check_promoted_download`'s reason again: a route can exist
    in the tree and not be emitted.
    """
    source = (REPO / "Sources/KiwiDesk/SupportLinks.swift").read_text(
        encoding="utf-8"
    )
    linked = {}
    for name, set_name in (("guide", "guideRoutes"), ("looks", "looksRoutes")):
        match = re.search(
            set_name + r":\s*Set<String>\s*=\s*\[([^\]]*)\]", source
        )
        if match is None:
            raise SystemExit(
                "check-site-tokens: could not read "
                f"SupportLinks.{set_name} — the app's {name} link is "
                "unguarded until this parser is fixed"
            )
        linked[name] = re.findall(r'"([^"]+)"', match.group(1))

    # The HOST first, because a wrong one fails every route at
    # once and no route check can see it: this walks `dist`, so a
    # link to another domain passes with all three pages present.
    # It is also the most typo-prone half — the routes are two
    # short words, the host is a whole domain, and an installed
    # copy keeps whatever it was built with.
    host = re.search(
        r'site\s*=\s*URL\(\s*\n?\s*string:\s*"https://([^/"]+)',
        source,
    )
    if host is None:
        raise SystemExit(
            "check-site-tokens: could not read SupportLinks' own "
            "host — the app's guide link is unguarded until this "
            "parser is fixed"
        )
    # Through `canonical_host` rather than a substring test over
    # the raw file, which a host named only in a COMMENT would
    # have satisfied — and which was a third reading of one
    # derivation.
    if host.group(1) != canonical_host():
        raise SystemExit(
            f"check-site-tokens: the app links {host.group(1)}, "
            "which astro.config.mjs does not publish — every "
            "guide and gallery link in every shipped copy is dead"
        )

    # English is the fallback every other catalog lands on, so it
    # is checked whether or not the list names it.
    count = 0
    for name, routes in linked.items():
        for route in ["", *routes]:
            page = dist / route / name / "index.html"
            if not page.is_file():
                raise SystemExit(
                    "check-site-tokens: the app links "
                    f"/{route + '/' if route else ''}{name}/, which "
                    "this build does not serve "
                    f"({page.relative_to(dist)} is missing)"
                )
            count += 1
    print(
        f"app routes: {host.group(1)} serves the app's "
        f"{count} linked page(s)"
    )


def check_locales(dist: pathlib.Path) -> None:
    """The locale list is one list, and every hreflang link lands.

    `site/src/lib/locales.ts` is the list the head metadata and the
    sitemap derive from. It must name exactly the catalogs in
    `site/src/i18n/`: a catalog the list omits is a language no
    page advertises, and a list entry with no catalog advertises
    pages that do not exist. Then, on the BUILT pages: every page
    the marketing sitemap lists, and every page carrying any
    hreflang link, names every locale plus x-default and nothing
    else, each link points at a page this build emits on the
    published host, the page's canonical is one of them, and its
    og:locale tags name every locale's value exactly once. The
    sitemap's own clusters are held the same way.
    """
    lib = source_without_comments(REPO / "site/src/lib/locales.ts")
    match = re.search(r"export const locales\s*=\s*\[([^\]]*)\]", lib)
    og_match = re.search(r"ogLocales[^=]*=\s*\{([^}]*)\}", lib)
    if match is None or og_match is None:
        fail("could not read the locale list in site/src/lib/locales.ts")
    locales = re.findall(r'"([^"]+)"', match.group(1))
    og_values = dict(re.findall(r'(\w+):\s*"([^"]+)"', og_match.group(1)))
    if sorted(og_values) != sorted(locales):
        fail(f"locales.ts ogLocales names {sorted(og_values)}, not "
             f"the list {locales}")
    catalogs = sorted(
        p.stem for p in (REPO / "site/src/i18n").glob("*.json")
    )
    if sorted(locales) != catalogs:
        fail(f"locales.ts lists {locales} but site/src/i18n holds "
             f"catalogs {catalogs}")
    want = set(locales) | {"x-default"}
    host = canonical_host()

    def page_for(href: str, where: str) -> pathlib.Path:
        url = urllib.parse.urlparse(href)
        if url.netloc != host:
            fail(f"{where}: link {href} is not on {host}")
        if not url.path.endswith("/"):
            fail(f"{where}: link {href} lacks its slash")
        page = dist / url.path.lstrip("/") / "index.html"
        if not page.is_file():
            fail(f"{where}: link {href} names a page this build "
                 "does not emit")
        return page

    ns = {
        "s": "http://www.sitemaps.org/schemas/sitemap/0.9",
        "x": "http://www.w3.org/1999/xhtml",
    }
    root = ET.parse(dist / "sitemap.xml").getroot()
    required = set()
    urls = root.findall("s:url", ns)
    for entry in urls:
        loc = entry.findtext("s:loc", namespaces=ns) or ""
        where = f"sitemap.xml {loc}"
        alternates = {
            link.get("hreflang"): link.get("href")
            for link in entry.findall("x:link", ns)
            if link.get("rel") == "alternate"
        }
        if set(alternates) != want:
            fail(f"{where}: hreflang names {sorted(alternates)}, "
                 f"not {sorted(want)}")
        required.add(page_for(loc, where))
        for href in alternates.values():
            page_for(href, where)
    if not urls:
        fail("sitemap.xml lists no URL, so no hreflang was checked")

    class Head(html.parser.HTMLParser):
        def __init__(self) -> None:
            super().__init__()
            self.alternates: dict[str, str] = {}
            self.canonical: str | None = None
            self.og: list[str] = []

        def handle_starttag(self, tag, attrs):
            a = {k.lower(): v or "" for k, v in attrs}
            rel = a.get("rel", "").lower()
            if tag == "link" and rel == "alternate" and "hreflang" in a:
                self.alternates[a["hreflang"]] = a.get("href", "")
            elif tag == "link" and rel == "canonical":
                self.canonical = a.get("href")
            elif tag == "meta" and a.get("property", "") in (
                "og:locale", "og:locale:alternate"
            ):
                self.og.append(a.get("content", ""))

    pages = 0
    for page in sorted(dist.rglob("*.html")):
        head = Head()
        head.feed(page.read_text(encoding="utf-8"))
        where = str(page.relative_to(dist))
        if not head.alternates and page not in required:
            continue
        pages += 1
        if set(head.alternates) != want:
            fail(f"{where}: hreflang names {sorted(head.alternates)}, "
                 f"not {sorted(want)}")
        for href in head.alternates.values():
            page_for(href, where)
        if head.canonical not in head.alternates.values():
            fail(f"{where}: canonical {head.canonical} is not among "
                 "its own hreflang alternates")
        if sorted(head.og) != sorted(og_values.values()):
            fail(f"{where}: og:locale tags name {sorted(head.og)}, "
                 f"not {sorted(og_values.values())}")
    if pages < len(required):
        fail("fewer pages carry hreflang than sitemap.xml lists")
    print(
        f"locales: {', '.join(locales)} match the catalogs; hreflang "
        f"clusters land on {pages} page(s) and {len(urls)} sitemap URL(s)"
    )

def check_sitemaps_disjoint(dist: pathlib.Path) -> None:
    """The site ships two sitemaps, and they must not overlap.

    `src/pages/sitemap.xml.ts` hand-rolls the locale marketing
    URLs *with* hreflang alternates; `@astrojs/sitemap` covers
    `/docs/**`, filtered to that in `astro.config.mjs`. Submitting
    one URL from both — annotated in one file and bare in the
    other — is not redundancy a crawler resolves in our favour,
    and it is what shipped between #656 and #660.

    Read off the artifact rather than the config, because the
    contract is between a `filter` callback and a hand-maintained
    `paths` array and nothing else can see them disagree.
    """
    locs = {}
    for name in ("sitemap.xml", "sitemap-0.xml"):
        page = dist / name
        if not page.is_file():
            fail(
                f"{page} is missing. Both sitemaps are declared in "
                "robots.txt, so a missing one is a 404 handed to "
                "every crawler that follows it."
            )
        locs[name] = set(
            re.findall(r"<loc>(.*?)</loc>", page.read_text())
        )

    overlap = locs["sitemap.xml"] & locs["sitemap-0.xml"]
    if overlap:
        fail(
            "the two sitemaps both submit "
            f"{len(overlap)} URL(s): {sorted(overlap)[:4]}. Either "
            "the @astrojs/sitemap `filter` in astro.config.mjs "
            "widened, or a route was added to the hand-rolled "
            "sitemap that the filter does not exclude."
        )

    legal = {u for u in locs["sitemap.xml"] | locs["sitemap-0.xml"]
             if "/imprint/" in u or "/privacy/" in u}
    if legal:
        fail(
            f"noindex legal pages are in a sitemap: {sorted(legal)}."
        )

    print(
        f"sitemaps disjoint: {len(locs['sitemap.xml'])} marketing + "
        f"{len(locs['sitemap-0.xml'])} docs URLs, no overlap"
    )


# Starlight's own custom-property layer. Exempt by NAMESPACE
# rather than by file, because the point is whose layer it is: we
# do not author these, we cannot fix a dangling one, and Starlight
# ships several (`--sl-text-h6`, `--sl-icon-size`) that its own
# bundle references without declaring. Ours are the ones this
# guard is for, and none of ours may hide behind this prefix.
THIRD_PARTY_PREFIX = "--sl-"


def check_var_references(dist: pathlib.Path) -> None:
    """Every `var(--x)` in the built CSS resolves to a `--x:`
    declaration in the same artifact.

    An undeclared custom property is the quietest failure this
    tree has: the build stays green, the page still renders, and
    every rule using it silently drops. A colour falls back to
    the inherited one, so a muted tier collapses into the body
    text; worse, `border: 1px solid var(--nope)` is invalid at
    computed-value time, so the whole shorthand unsets and
    `border-style` becomes `none` — the rule simply is not there.

    That is not hypothetical. The release-notes page (#873)
    shipped its first draft against `--fg-1`, `--fg-2` and
    `--line`, none of which exists here (`--text`, `--text-dim`,
    `--border` do). Its section eyebrows, dates and back link all
    rendered at full body strength, its separators and its BETA
    pill had no border at all, and the only link out to the
    GitHub release was the same colour as the paragraph above it
    with no underline — a WCAG 1.4.1 failure that no build, test
    or lint noticed.

    Reads the ARTIFACT rather than `site/src`, so it also covers
    an Astro component's scoped `<style>` block and anything a
    dependency emits."""
    declared: set[str] = set()
    used: dict[str, str] = {}
    sheets = sorted(dist.rglob("*.css"))
    inline = sorted(dist.rglob("*.html"))
    if not sheets:
        fail(
            f"no CSS found under {dist} — this check would pass "
            "for having looked at nothing."
        )
    blocks: list[tuple[str, str]] = [
        (str(path.relative_to(dist)), path.read_text(encoding="utf-8"))
        for path in sheets
    ]
    for path in inline:
        text = path.read_text(encoding="utf-8")
        where = str(path.relative_to(dist))
        for match in re.finditer(
            r"<style[^>]*>(.*?)</style>", text, re.DOTALL
        ):
            blocks.append((where, match.group(1)))
        # An inline `style="--depth: 0"` IS a declaration, and it
        # is how a component hands a per-element value to CSS —
        # Starlight's sidebar nesting does exactly this. Scanning
        # only stylesheets would report those as dangling.
        for match in re.finditer(r'style="([^"]*)"', text):
            blocks.append((where, match.group(1)))
    for where, text in blocks:
        declared.update(re.findall(r"(--[\w-]+)\s*:", text))
        # Only the NO-FALLBACK form. `var(--x, 1em)` survives an
        # undeclared `--x` by design — that is what the fallback
        # is — so flagging it would be flagging correct CSS, and
        # Starlight's own layer uses that form throughout.
        for name in re.findall(
            r"var\(\s*(--[\w-]+)\s*\)", text
        ):
            used.setdefault(name, where)
    if not used:
        fail(
            "no `var(--x)` references found in the built CSS — "
            "this check would pass for having looked at nothing."
        )
    missing = sorted(
        name
        for name in set(used) - declared
        if not name.startswith(THIRD_PARTY_PREFIX)
    )
    if missing:
        listed = "\n".join(
            f"    - {name}  (first seen in {used[name]})"
            for name in missing
        )
        fail(
            "CSS custom propert(ies) used but never declared. "
            "Every rule referencing one is silently dropped:\n"
            f"{listed}\n"
            "  Declared names live in site/src/styles/*.css — "
            "text is --text / --text-dim / --text-faint, borders "
            "are --border / --border-strong."
        )
    print(
        f"var(--x) references resolve: {len(used)} name(s) across "
        f"{len(blocks)} stylesheet(s)/block(s)"
    )


def canonical_host() -> str:
    """The host `astro.config.mjs` publishes the site at.

    The SOURCE default, `process.env.SITE_URL ?? "…"` — a build
    overriding SITE_URL serves a host no check here sees, which is
    deliberate: the override exists for preview deploys and the
    shipped build is the one whose default this is.

    A miss FAILS rather than skipping. Hanging a host check on
    `if canonical:` meant that the day astro.config.mjs stopped
    matching, the callers would switch themselves off while still
    printing their success lines — a guard that stops guarding
    with no signal. The site cannot build without a canonical URL,
    so not finding one is a defect, not an absence.
    """
    found = re.search(
        r'SITE_URL\s*\?\?\s*"(?P<site>[^"]+)"',
        source_without_comments(REPO / "site" / "astro.config.mjs"),
    )
    if not found:
        fail(
            "site/astro.config.mjs declares no `SITE_URL ?? \"…\"`, "
            "so the host every build bakes into SUFeedURL — and "
            "every link claiming to be off-site — is unguarded."
        )
    host = urllib.parse.urlsplit(found.group("site")).netloc
    if not host:
        fail(
            f"site/astro.config.mjs's SITE_URL "
            f"({found.group('site')}) has no host."
        )
    return host


def served_paths(dist: pathlib.Path) -> set[str]:
    """Every path this artifact answers, in href form.

    Astro's default `directory` build format emits
    `docs/cli/index.html` and the host serves it at `/docs/cli/`,
    so an index file contributes its directory — with and without
    the trailing slash — as well as its own filename.
    """
    served = set()
    for path in dist.rglob("*"):
        if not path.is_file():
            continue
        href = "/" + str(path.relative_to(dist))
        served.add(href)
        if path.name == "index.html":
            directory = href[: -len("index.html")]
            served.add(directory)
            served.add(directory.rstrip("/") or "/")
    return served


def check_markdown_pipeline(dist: pathlib.Path) -> None:
    """The docs Markdown pipeline ran, and ran correctly (#985).

    `remarkDocsLinks` (site/remark-docs-links.mjs) is what makes
    one `docs/` file readable on two surfaces. The canonical files
    open with a `# H1` and cross-link in relative `.md` paths
    because that is what GitHub renders; Starlight synthesizes its
    own H1 from frontmatter and rewrites no link. Without the
    plugin every docs page ships two H1s and every prose
    cross-link 404s — on a build that is green, complete, and
    wrong on every page under /docs/.

    Guard the ARTIFACT, not the config, because the config is what
    keeps moving. The plugin rode astro's deprecated
    `markdown.remarkPlugins` array until #985; that array is a
    compat shim which migrates the plugins onto a unified
    processor when none is configured — which is why it worked —
    and `console.warn`s and DROPS them the day anything configures
    a processor that is not unified. `astro-mermaid` already
    branches on `markdown.processor?.name` and has a `satteri()`
    arm, so a processor arriving from some other direction is a
    plausible next edit rather than a hypothetical.

    Four clauses, because three ways of losing the pipeline leave
    a green build and the fourth is the one the plugin warns about
    in its own source:

    1. every built page has exactly one `<h1>` — two is the
       plugin not running, zero is a page with no title at all;
    2. no page carries a site-relative `.md` href, which the
       static host has no route for;
    3. every site-relative href RESOLVES to something this
       artifact emitted. The plugin's slug derivation has a
       fallback that rewrites links against the site root, and its
       own comment calls that "silent 404s that CI can't catch" —
       clauses 1 and 2 both pass through it;
    4. the docs corpus still carries Starlight's heading anchors.
       The processor is ours to construct now, and Starlight only
       `logger.warn`s when handed one it cannot drive.

    Reverting #985's config change alone does NOT red this, and
    that is the point rather than a gap: the invariant is what the
    artifact says, not which API expresses it. What reds it is the
    pipeline actually stopping, and the two ways it can stop red
    DIFFERENT clauses — which is why all four are here. Dropping
    `remarkDocsLinks` from `markdown.processor` reds 1 and 2 and
    leaves 3 and 4 green; forcing the plugin's slug fallback reds
    3 alone, with 1, 2 and 4 green. Measured both ways, #985.

    On the SITE gate for `check_promoted_download`'s reason.
    """
    pages = sorted(dist.rglob("*.html"))
    if not pages:
        fail(
            f"no HTML found under {dist} — this check would pass "
            "for having looked at nothing."
        )
    docs = [p for p in pages if p.is_relative_to(dist / "docs")]
    if not docs:
        # Marketing pages alone satisfy every clause below while
        # the subtree the plugin exists for is missing entirely —
        # a broken `docs/` symlink builds exactly that.
        fail(
            f"{dist} carries no page under docs/ — the symlink "
            "into site/src/content/docs/ or the Starlight sidebar "
            "is broken, and every clause below would pass on the "
            "marketing pages alone (#985)."
        )
    html = {
        page: page.read_text(encoding="utf-8") for page in pages
    }
    host = canonical_host()
    served = served_paths(dist)
    problems: list[str] = []

    wrong_h1 = [
        (str(page.relative_to(dist)), len(H1_TAG.findall(text)))
        for page, text in html.items()
        if len(H1_TAG.findall(text)) != 1
    ]
    if wrong_h1:
        listed = "\n".join(
            f"    - {where}  ({count} found)"
            for where, count in sorted(wrong_h1)
        )
        problems.append(
            "built page(s) without exactly one `<h1>`:\n"
            f"{listed}\n"
            "  Two means remarkDocsLinks stopped running and "
            "Starlight's frontmatter title now sits beside the "
            "doc's own `# H1` — check `markdown.processor` in "
            "site/astro.config.mjs. Zero means a page that "
            "renders no title at all."
        )

    dangling: list[tuple[str, str]] = []
    unresolved: list[tuple[str, str]] = []
    resolved = 0
    for page, text in html.items():
        where = str(page.relative_to(dist))
        for raw in HREF.findall(text):
            target = raw.split("#")[0].split("?")[0]
            if not target:
                continue
            if target.startswith("//"):
                continue
            if ABSOLUTE_URL.match(target):
                parts = urllib.parse.urlsplit(target)
                # An absolute `.md` on ANOTHER host is a link to
                # the canonical doc on GitHub, which is a real
                # page. One pointing back at us 404s exactly as
                # the relative form does.
                if parts.netloc != host:
                    continue
                target = parts.path
            if target.endswith(".md"):
                dangling.append((where, raw))
            elif target.startswith("/"):
                # Count the branch clause 3 actually resolves, not
                # every href reached: a floor that counts hrefs it
                # never resolves can loosen with nobody noticing.
                resolved += 1
                if urllib.parse.unquote(target) not in served:
                    unresolved.append((where, raw))
    if not resolved:
        # Clauses 2 and 3 both read this loop, so an href shape
        # HREF stops spelling would make both pass for having
        # matched nothing while clause 1 kept the check green.
        fail(
            f"no site-relative href resolved across {len(pages)} "
            "built page(s) — clauses 2 and 3 would pass for "
            "having looked at nothing. Check the `HREF` pattern "
            "against what the build now emits."
        )
    if dangling:
        listed = "\n".join(
            f"    - {where}  →  {url}"
            for where, url in sorted(dangling)
        )
        problems.append(
            "built page(s) carrying a `.md` href this site has no "
            f"route for:\n{listed}\n"
            "  remarkDocsLinks rewrites those to Starlight routes; "
            "if it stopped running, every prose cross-link in the "
            "docs 404s while the build stays green (#985)."
        )
    if unresolved:
        listed = "\n".join(
            f"    - {where}  →  {url}"
            for where, url in sorted(unresolved)
        )
        problems.append(
            "built page(s) linking a path this artifact does not "
            f"emit:\n{listed}\n"
            "  If these are docs cross-links, remarkDocsLinks "
            "derived the wrong slug and rewrote them against the "
            "site root — the failure its own source calls silent "
            "404s that CI can't catch (#985)."
        )

    anchors = sum(
        html[page].count(STARLIGHT_ANCHOR) for page in docs
    )
    if not anchors:
        problems.append(
            "no Starlight heading anchor "
            f"(`{STARLIGHT_ANCHOR}`) anywhere under docs/.\n"
            "  Two causes. Starlight pushes its own transforms "
            "onto whatever `markdown.processor` holds and only "
            "`logger.warn`s when handed one it cannot drive, so a "
            "processor it does not recognize silently costs every "
            "heading anchor, aside and RTL code block. Or "
            "Starlight renamed the class, in which case this "
            "clause is what needs the edit (#985)."
        )

    if problems:
        fail("\n".join(problems))
    print(
        f"markdown pipeline ran: {len(pages)} built page(s) "
        f"({len(docs)} under docs/), one <h1> each, "
        f"{resolved} site-relative href(s) all resolving, "
        f"{anchors} heading anchor(s)"
    )


def unreleased_parser():
    """`scripts/unreleased-strip`, loaded as a module.

    The marker's grammar — its spelling, which fences make an
    example, how container directives nest — is that script's, and
    reading it from here rather than restating it is the same rule
    `check_appcast` follows with the shipped feed URL. Two copies
    with different coverage is not a theory: the first draft of
    this check saw ``` fences and not `~~~`, so a `~~~`-fenced
    EXAMPLE would have redded the site build with the diagnosis
    "the plugin stopped running" (architect review, #1232).
    """
    path = REPO / "scripts" / "unreleased-strip"
    spec = importlib.util.spec_from_loader(
        "unreleased_strip",
        importlib.machinery.SourceFileLoader(
            "unreleased_strip", str(path)
        ),
    )
    if spec is None or spec.loader is None:
        fail(f"cannot load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def unreleased_classes() -> tuple[str, str]:
    """The badge's CSS classes, read off the plugin.

    The DIRECTIVE beside them is the strip's to read; these are
    the artifact's, and the only things this check needs that the
    parser does not already answer.
    """
    src = REPO / "site" / "remark-unreleased.mjs"
    try:
        text = src.read_text(encoding="utf-8")
    except OSError as error:
        fail(f"cannot read {src} ({error})")
        return ("", "")
    found = {}
    for name in ("CLASS", "TITLE_CLASS"):
        match = re.search(
            rf'export const {name}\s*=\s*"([^"]+)"', text
        )
        if not match:
            fail(
                f"{src} no longer exports {name} — this check "
                "reads the badge's spelling from there rather "
                "than restating it."
            )
            return ("", "")
        found[name] = match.group(1)
    return (found["CLASS"], found["TITLE_CLASS"])


def check_unreleased_markers(dist: pathlib.Path) -> None:
    """Every `:::unreleased` block in the corpus reached the
    reader as a badge (#1232).

    `.claude/rules/site-unreleased.md` ▸ *Unreleased docs mark themselves*
    owns the design. What this holds is the half no fixture can:
    the REAL pipeline — Starlight's processor, the docs symlink,
    `dist/` — still delivers.

    1. **No literal marker shipped.** `remark-directive` reaches
       the pipeline through Starlight's own asides, not through
       anything we declare, so a Starlight change can withdraw it
       and the block then ships verbatim as prose.
    2. **The corpus and the artifact agree, by count.** An
       unhandled container directive renders as a bare <div>
       carrying its children and no trace of the marker (astro
       7.2.9 / starlight 0.42, 2026-09-07), which is what a
       plugin that stopped running looks like.
    3. **Every badge carries its visible title.** Counting the
       wrapper alone passed on an aside rendering with no
       "Unreleased" text in it at all.

    Clause 2 is also the only thing that can catch a SWEEP whose
    grammar is narrower than remark's — `scripts/unreleased-strip`
    re-reads through its own parser, so a marker it cannot see is
    invisible to its own postcondition too. `changelog.yml` builds
    the site after the sweep for exactly this reason.

    **What this cannot do alone.** Between releases the corpus is
    usually EMPTY of markers, and on an empty corpus both clauses
    pass for having looked at nothing — the shape
    rule-authoring.md ▸ "Prove a new guard reds" names as its
    sharpest instance. `site/test-unreleased.mjs` is the plugin's
    own subject and is where its behavior is pinned; this is the
    pipeline's.

    On the SITE gate for `check_promoted_download`'s reason.
    """
    parser = unreleased_parser()
    css, title_css = unreleased_classes()
    try:
        directive = parser.directive()
    except parser.Malformed as error:
        fail(str(error))
        return

    docs = REPO / "docs"
    expected = 0
    for source_file in sorted(docs.rglob("*.md")):
        try:
            expected += len(
                parser.markers(
                    source_file.read_text(encoding="utf-8"),
                    directive,
                )
            )
        except parser.Malformed as error:
            fail(f"{source_file.relative_to(REPO)}: {error}")
            return

    pages = sorted(dist.rglob("*.html"))
    if not pages:
        fail(
            f"no HTML found under {dist} — this check would pass "
            "for having looked at nothing."
        )
        return

    aside = re.compile(
        rf'<aside\b[^>]*\bclass="[^"]*\b{re.escape(css)}\b[^"]*"'
        r"[^>]*>",
        re.I,
    )
    # The badge's VISIBLE half, counted separately. An aside that
    # renders with no title in it says nothing to the reader,
    # which is the whole point of the feature — and counting the
    # wrapper alone passed on exactly that (guard-prover, #1232).
    titled = re.compile(
        rf'class="[^"]*\b{re.escape(title_css)}\b[^"]*"', re.I
    )
    rendered = 0
    visible = 0
    literals: list[str] = []
    for page in pages:
        html = page.read_text(encoding="utf-8")
        # A documented example lives inside <code>/<pre>, where
        # the literal is the point rather than a leak.
        if f":::{directive}" in MARKUP_CODE.sub("", html):
            literals.append(str(page.relative_to(dist)))
        rendered += len(aside.findall(html))
        visible += len(titled.findall(html))

    problems = []
    if literals:
        problems.append(
            f"built page(s) shipping a raw `:::{directive}` "
            f"marker as prose: {sorted(literals)}\n"
            "  The block was never parsed as a directive — "
            "`remark-directive` reaches the pipeline through "
            "Starlight's asides, so a Starlight change can "
            "withdraw it (#1232)."
        )
    if rendered != expected:
        problems.append(
            f"the docs corpus carries {expected} :::{directive} "
            f"marker(s) and the built pages badge {rendered}.\n"
            "  remark-unreleased.mjs stopped running, or stopped "
            "reaching the docs (#1232). An unhandled container "
            "directive renders as a bare <div> with no trace of "
            "the marker."
        )
    if visible != rendered:
        problems.append(
            f"{rendered} badge wrapper(s) in the built pages "
            f"carry {visible} visible title(s).\n"
            "  A badge with no title in it tells the reader "
            "nothing, which is the whole of what the marker is "
            "for (#1232)."
        )
    if problems:
        fail("\n".join(problems))

    print(
        f"unreleased markers: {expected} in the corpus, "
        f"{rendered} badged (all titled) across {len(pages)} "
        "built page(s)"
    )


def check_typed_changelog(dist: pathlib.Path) -> None:
    """Every typed release in `changelog.json` reached each
    changelog page with its counts, and its scripting section
    folded (#1542).

    Reads the data the page was built from and the built pages,
    never a restated list of titles: the page branches on each
    section's `type`, which `scripts/changelog-sync` writes.

    **Vacuous until the first typed release is published.** Before
    2.0.0 the corpus holds no typed entry and this checks nothing;
    it goes live on the 2.0.0 sync PR, which `changelog.yml`
    builds, so a broken render reds the one PR that would ship it.
    The render was checked by hand against a synthetic entry when
    the page learned the grammar.
    """
    data = json.loads(
        (REPO / "site" / "src" / "data" / "changelog.json")
        .read_text(encoding="utf-8")
    )
    typed = [
        entry
        for entry in data.get("releases", [])
        if any("type" in s for s in entry.get("sections") or [])
    ]
    if not typed:
        print("typed changelog: no typed release yet (checks from 2.0.0)")
        return
    pages = [
        dist / "changelog" / "index.html",
        dist / "de" / "changelog" / "index.html",
        dist / "ja" / "changelog" / "index.html",
    ]
    for page in pages:
        if not page.is_file():
            fail(f"typed changelog: {page} was not built")
        html = re.sub(
            r"\s+data-astro-cid-\w+", "", page.read_text(encoding="utf-8")
        )
        for entry in typed:
            anchor = f'id="v-{entry["tag"]}"'
            start = html.find(anchor)
            if start < 0:
                fail(f"typed changelog: {entry['tag']} missing on {page}")
            end = html.find('class="rel"', start + len(anchor))
            block = html[start : end if end > 0 else len(html)]
            for section in entry.get("sections") or []:
                title = (
                    section["title"]
                    .replace("&", "&amp;")
                    .replace("<", "&lt;")
                )
                heading = f"{title} · {len(section['items'])}"
                if heading not in block:
                    fail(
                        f"typed changelog: {entry['tag']} on {page} "
                        f"has no heading {heading!r}"
                    )
                if section.get("type") == "scripting":
                    fold = block.find("<details")
                    if fold < 0 or block.find(heading) < fold:
                        fail(
                            f"typed changelog: {entry['tag']}'s "
                            f"scripting section on {page} is not "
                            "folded"
                        )
            if entry.get("heads") and "rel__heads" not in block:
                fail(
                    f"typed changelog: {entry['tag']}'s Before you "
                    f"update paragraph is missing on {page}"
                )
    print(
        f"typed changelog: {len(typed)} typed release(s) rendered "
        f"on {len(pages)} page(s)"
    )


def check_release_images(dist: pathlib.Path) -> None:
    """Item 14. Vacuous until a synced entry carries `image`."""
    feed = dist / "appcast.xml"
    # The GitHub asset URLs share the `/releases/` segment.
    if feed.is_file() and re.search(
        r"/releases/[^\s\"'<>/]+\.png", feed.read_text("utf-8")
    ):
        fail("release images: appcast.xml names a release image")
    data = json.loads(
        (REPO / "site" / "src" / "data" / "changelog.json")
        .read_text(encoding="utf-8")
    )
    imaged = [
        entry
        for entry in data.get("releases", [])
        if entry.get("image")
    ]
    # Every locale's page, so a new locale is held without an edit.
    pages = sorted(dist.glob("**/changelog/index.html"))
    if imaged and not pages:
        fail("release images: no changelog page was built")
    for entry in imaged:
        route = entry["image"]
        file = dist / route.lstrip("/")
        if not file.is_file():
            fail(f"release images: {route} is not in the build")
        head = file.read_bytes()[:24]
        if head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
            fail(f"release images: {route} is not a PNG")
        width = int.from_bytes(head[16:20], "big")
        height = int.from_bytes(head[20:24], "big")
        for page in pages:
            html = page.read_text(encoding="utf-8")
            if f'href="{route}"' not in html:
                fail(
                    f"release images: {entry['tag']} on {page} does "
                    "not link its full image"
                )
            tags = [
                tag
                for tag in re.findall(r"<img\b[^>]*>", html)
                if f'src="{route}"' in tag
            ]
            want = (
                f'alt="KiwiDesk {entry["version"]}"',
                'loading="lazy"',
                f'width="{width}"',
                f'height="{height}"',
            )
            if len(tags) != 1 or not all(w in tags[0] for w in want):
                fail(
                    f"release images: {entry['tag']} on {page} does "
                    "not draw its image once, sized, lazy, with alt"
                )
    print(f"release images: {len(imaged)} release(s) carry an image")


def check_roadmap_feed(dist: pathlib.Path) -> None:
    """The What's new window's "Next on my list" is served beside
    the appcast, in a format the app reads (#1813).

    On the SITE gate for `check_appcast`'s reason: a change
    confined to the site skips the macOS jobs, and the endpoint's
    rename is exactly such a change. `NextOnMyList.swift` is the
    app's copy of the file name and the formats it reads, so both
    are read from it rather than restated, and `site.yml` runs on
    that file too.
    """
    source = (
        REPO / "Sources/KiwiDesk/Updates/NextOnMyList.swift"
    ).read_text(encoding="utf-8")
    name = re.search(r'static let fileName = "([^"]+)"', source)
    formats = re.search(
        r"static let knownFormats: Set<Int> = \[([\d,\s]+)\]", source
    )
    if name is None or formats is None:
        raise SystemExit(
            "check-site-tokens: could not read NextOnMyList's file "
            "name or formats; the app's roadmap fetch is unguarded "
            "until this parser is fixed"
        )
    served = dist / name.group(1)
    if not served.is_file():
        fail(
            f"roadmap: the app fetches /{name.group(1)} beside "
            "/appcast.xml, which this build does not serve"
        )
    data = json.loads(served.read_text(encoding="utf-8"))
    known = {int(f) for f in re.findall(r"\d+", formats.group(1))}
    if data.get("format") not in known:
        fail(
            f"roadmap: /{name.group(1)} is format "
            f"{data.get('format')!r}; the app reads {sorted(known)}"
        )
    items = data.get("items")
    if not isinstance(items, list) or not all(
        isinstance(item, str) for item in items
    ):
        fail(f"roadmap: /{name.group(1)} carries no list of items")
    # What the app needs to draw the card; an empty list is the
    # section left empty on purpose.
    if items and not re.fullmatch(
        r"\d{4}-\d{2}-\d{2}", str(data.get("as_of", ""))
    ):
        fail(f"roadmap: /{name.group(1)} lists items with no date")
    print(
        f"roadmap: /{name.group(1)} served, {len(items)} item(s), "
        f"as of {data.get('as_of', 'never')}"
    )


def sidebar_groups() -> dict[str, list[str]]:
    """The Starlight sidebar's groups and their page slugs, read
    from `astro.config.mjs` by pattern: a group is a `label`
    followed by `items`, and no item nests a bracket.

    The trade: a group or an item spelled any other way is lost,
    which fails here on the slug count, or in the caller as a
    disagreement that blames the page list."""
    config = source_without_comments(REPO / "site" / "astro.config.mjs")
    groups = {
        label: re.findall(r'slug:\s*"([^"]+)"', items)
        for label, items in re.findall(
            r'label:\s*"([^"]+)",\s*items:\s*\[(.*?)\]', config, re.S
        )
    }
    if not groups or not all(groups.values()):
        fail(
            "llms: read no sidebar group, or an empty one, from "
            "site/astro.config.mjs; the page list is unguarded "
            "until this pattern is fixed"
        )
    grouped = sum(len(slugs) for slugs in groups.values())
    spelled = len(re.findall(r'slug:\s*"', config))
    if grouped != spelled:
        fail(
            f"llms: site/astro.config.mjs spells {spelled} slug(s) "
            f"and the sidebar pattern placed {grouped} in a group"
        )
    return groups


def check_llms_txt(dist: pathlib.Path) -> None:
    """`/llms.txt` and the raw copies under `/llms/` (#3213).

    An agent caches both paths, so they are permanent and named
    here rather than derived: a rename must red. What IS derived
    is the page set, from the sidebar, read here by pattern and by
    `site/src/lib/llms.ts` from Starlight's resolved config, so
    the two readings hold each other.

    A copy is compared with its `docs/` source as bytes past the
    frontmatter. That holds the passthrough, an `:::unreleased`
    marker included, without reading the marker's grammar.

    Not covered: that Cloudflare applies the header, since
    `_headers` is read as text; that a relative link in a copy
    reaches another copy; and the titles and descriptions,
    which only a YAML reader could compare with the frontmatter.

    On the SITE gate for `check_appcast`'s reason.
    """
    index_name, prefix, contributor = "llms.txt", "/llms/", "Contributing"
    index = dist / index_name
    if not index.is_file():
        fail(f"llms: this build serves no /{index_name}")
    host = canonical_host()
    entry = re.compile(
        r"- \[[^\]]+\]\((\S+)\): \S.* \((\d+) bytes\)"
    )
    lines = index.read_text(encoding="utf-8").splitlines()
    links = [
        entry.fullmatch(line) for line in lines if line.startswith("- ")
    ]
    if not links:
        fail(f"llms: /{index_name} lists no page")
    if not all(links):
        fail(
            f"llms: /{index_name} carries a list line that is not "
            "`- [title](url): description (N bytes)`"
        )
    listed: set[str] = set()
    fence = b"\n---\n"
    for url, size in (match.groups() for match in links):
        parts = urllib.parse.urlsplit(url)
        if (
            parts.scheme != "https"
            or parts.netloc != host
            or not parts.path.startswith(prefix)
        ):
            fail(f"llms: {url} is not under https://{host}{prefix}")
        relative = parts.path[len(prefix):]
        copy = dist / prefix.strip("/") / relative
        origin_path = REPO / "docs" / relative
        if (
            not re.fullmatch(r"[A-Za-z0-9._/-]+\.md", relative)
            or ".." in relative
            or not copy.is_file()
            or not origin_path.is_file()
        ):
            fail(
                f"llms: {url} resolves to no built Markdown file "
                "with a source under docs/"
            )
        raw = copy.read_bytes()
        if len(raw) != int(size):
            fail(
                f"llms: {url} is {len(raw)} bytes, listed as {size}"
            )
        origin = origin_path.read_bytes()
        # The first fence after the opening one closes the
        # frontmatter; a later `---` is the body's own rule.
        _, closed, body = origin.partition(fence)
        if (
            not origin.startswith(b"---\n")
            or not closed
            or raw != body.strip()
        ):
            fail(
                f"llms: {url} is not docs/{relative} past its "
                "frontmatter, so the copy is no longer raw"
            )
        slug = "docs/" + relative[: -len(".md")]
        slug = re.sub(r"/index$", "", slug)
        listed.add(slug)

    if len(listed) != len(links):
        fail(f"llms: /{index_name} lists a page twice")
    named = {
        path.relative_to(dist).as_posix()
        for path in dist.rglob("llms*")
    }
    if named != {index_name, prefix.strip("/")}:
        fail(
            f"llms: only /{index_name} and {prefix} may carry the "
            f"name, with no locale twin; found {sorted(named)}"
        )

    groups = sidebar_groups()
    if contributor not in groups:
        fail(f"llms: the sidebar has no {contributor!r} group")
    excluded = set(groups[contributor])
    wanted = {
        slug
        for label, slugs in groups.items()
        if label != contributor
        for slug in slugs
    }
    if listed != wanted:
        fail(
            f"llms: /{index_name} and the sidebar disagree; "
            f"unlisted {sorted(wanted - listed)}, "
            f"not user-facing {sorted(listed - wanted)}. If the "
            "list is right, `sidebar_groups` misread the config"
        )
    built = {
        path.relative_to(dist / prefix.strip("/")).as_posix()
        for path in (dist / prefix.strip("/")).rglob("*")
        if path.is_file()
    }
    if len(built) != len(listed):
        fail(
            f"llms: {prefix} holds {len(built)} file(s) and "
            f"/{index_name} lists {len(listed)}: {sorted(built)}"
        )
    for slug in sorted(excluded):
        name = slug.partition("/")[2] or "index"
        if f"{name}.md" in built or f"{name}/index.md" in built:
            fail(f"llms: contributor page {slug} is under {prefix}")

    sitemaps = sorted(dist.glob("sitemap*.xml"))
    if not sitemaps:
        fail("llms: found no sitemap to hold the copies out of")
    for sitemap in sitemaps:
        if prefix.rstrip("/") in sitemap.read_text(encoding="utf-8"):
            fail(
                f"llms: {sitemap.name} submits /{index_name} or a "
                f"page under {prefix}"
            )
    headers = (dist / "_headers").read_text(encoding="utf-8")
    # One rule on the prefix, its value exact, and no detach line
    # anywhere: `! X-Robots-Tag` under any pattern can remove the
    # header, and a `bot: noindex` value reaches one crawler.
    rules = re.findall(
        r"^" + re.escape(prefix) + r"\*\n((?:[ \t]+\S.*\n?)+)",
        headers,
        re.M,
    )
    under = re.findall(
        r"^\S*" + re.escape(prefix.rstrip("/")) + r".*$", headers, re.M
    )
    if (
        len(rules) != 1
        or [line.strip().lower() for line in rules[0].splitlines()]
        != ["x-robots-tag: noindex"]
        or under != [prefix + "*"]
        or re.search(r"^[ \t]+!\s*x-robots-tag", headers, re.M | re.I)
    ):
        fail(
            f"llms: _headers must carry one `{prefix}*` rule "
            "sending `X-Robots-Tag: noindex` and nothing else, or "
            "each copy is indexed as a duplicate of its /docs/ page"
        )
    print(
        f"llms: /{index_name} lists {len(listed)} page(s), each a "
        f"raw copy under {prefix}; {len(excluded)} contributor "
        "page(s) absent, prefix noindex"
    )


def check_raster_favicon(dist: pathlib.Path) -> None:
    """Every built page links a PNG favicon, not only the SVG.

    Google Search's favicon guidelines list BMP, GIF, ICO, PNG, JPEG,
    PPM and TIFF and no SVG (observed 2026-10-02), so the PNG is what
    search results show. The hand-written heads take it from
    `FaviconLinks.astro`, the docs from Starlight's `head` config; a
    new head that copies the old bare SVG link passes everything else.
    """
    icon = re.compile(r"<link\b[^>]*\brel=\"icon\"[^>]*\btype=\"image/png\"")
    pages = sorted(dist.rglob("*.html"))
    missing = [p for p in pages if not icon.search(p.read_text())]
    if missing:
        listed = ", ".join(str(p.relative_to(dist)) for p in missing[:5])
        fail(
            f"{len(missing)} built page(s) declare no PNG favicon "
            f"(e.g. {listed}). Use FaviconLinks.astro in a hand-written "
            "head; Google Search shows no SVG favicon."
        )
    print(f"raster favicon: declared on all {len(pages)} built page(s)")


class _ScriptAudit(html.parser.HTMLParser):
    """Collects a page's script policies, inline scripts and `on*` attributes,
    with a real parser so it cannot share a misparse with the build step."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=False)
        self.policies: list[str] = []
        self.first_script_after_policy = True
        self.inline: list[str] = []
        self.handlers: list[str] = []
        self._body: list[str] | None = None

    def handle_starttag(self, tag, attrs) -> None:
        named = dict(attrs)
        self.handlers += [n for n, _ in attrs if n.startswith("on")]
        if tag == "meta":
            if (named.get("http-equiv") or "").lower() == (
                "content-security-policy"
            ):
                self.policies.append(named.get("content") or "")
        elif tag == "script":
            if not self.policies:
                self.first_script_after_policy = False
            self._body = None if "src" in named else []

    def handle_data(self, data) -> None:
        if self._body is not None:
            self._body.append(data)

    def handle_endtag(self, tag) -> None:
        if tag == "script" and self._body is not None:
            body = "".join(self._body)
            if body.strip():
                self.inline.append(body)
            self._body = None


def check_inline_scripts_hashed(dist: pathlib.Path) -> None:
    """Every inline script runs by hash, on every built page (#3021).

    A page whose script is missing from its policy loses that script with
    only a console error to show for it, so a build stays green while theme
    switching or a page's controls stop working.
    """
    pages = sorted(dist.rglob("*.html"))
    problems: list[str] = []
    total = 0
    for page in pages:
        audit = _ScriptAudit()
        audit.feed(page.read_text())
        audit.close()
        name = page.relative_to(dist)
        if len(audit.policies) != 1:
            problems.append(f"{name}: {len(audit.policies)} script policies")
            continue
        policy = audit.policies[0]
        if "'unsafe-inline'" in policy:
            problems.append(f"{name}: policy allows 'unsafe-inline'")
        if not audit.first_script_after_policy:
            problems.append(f"{name}: a script precedes the policy")
        if audit.handlers:
            problems.append(f"{name}: inline handler {audit.handlers[0]}")
        for body in audit.inline:
            total += 1
            digest = base64.b64encode(
                hashlib.sha256(body.encode()).digest()
            ).decode()
            if f"'sha256-{digest}'" not in policy:
                problems.append(f"{name}: unhashed {body.strip()[:40]!r}")
    if not total:
        fail("script policy: no inline scripts found, so nothing was checked")
    if problems:
        listed = "; ".join(problems[:5])
        fail(
            f"{len(problems)} script policy problem(s): {listed}. "
            "site/csp-inline-scripts.mjs writes these policies at build."
        )
    print(f"script policy: {total} inline script(s) hashed "
          f"across {len(pages)} page(s)")


def check_no_sanity_in_dist(dist: pathlib.Path) -> None:
    """No built page loads an image from another host, and no built
    file names a Sanity host (#2369).

    The CSP (`public/_headers`) and the privacy policy promise a
    visitor's page asks no third party, so every `<img>` `src` and
    `srcset` entry is site-relative or `data:` — the class, which
    also covers a later `image.remotePatterns` host. The voices'
    photos come from Sanity at BUILD time and must reach dist/
    through astro:assets; a photo handed to a bare `<img>`, or a
    fetch moved into a client script, still builds, so the artifact
    is what is held.
    """
    remote = []
    img = re.compile(r"<img\b[^>]*>")
    attr = re.compile(r"\b(?:src|srcset)=\"([^\"]*)\"")
    for page in sorted(dist.rglob("*.html")):
        for tag in img.findall(page.read_text()):
            for value in attr.findall(tag):
                for entry in value.split(","):
                    url = entry.strip().split(" ")[0]
                    if url and not url.startswith(("/", "data:", ".")):
                        remote.append(f"{page.relative_to(dist)}: {url}")
    if remote:
        fail(
            f"{len(remote)} <img> source(s) load from another host "
            f"(e.g. {remote[0]}). Route the image through astro:assets "
            "so the page serves it itself."
        )
    host = re.compile(r"(?:cdn|api|apicdn)\.sanity\.io")
    texts = (".html", ".css", ".js", ".mjs", ".json", ".xml", ".txt")
    hits = [
        p for p in sorted(dist.rglob("*"))
        if p.suffix in texts and p.is_file()
        and host.search(p.read_text(errors="ignore"))
    ]
    if hits:
        listed = ", ".join(str(p.relative_to(dist)) for p in hits[:5])
        fail(
            f"{len(hits)} built file(s) name a Sanity host (e.g. "
            f"{listed}). Voice photos must go through astro:assets so "
            "the page serves them itself."
        )
    print("third-party images: none, and no Sanity host in dist/")


LANDINGS = ("index.html", "nerd/index.html")


def check_voices_rendered(dist: pathlib.Path) -> None:
    """Every landing page draws the voices section with a voice in it.

    `voices.ts` reads Sanity at build time and, on any failure, draws
    NO section so a Pages deploy never breaks on it (#2369). That
    leniency is silent by construction, so this gate is the watcher:
    a broken read — a dataset turned private, a renamed field in the
    Studio, a retired API version — reds the site gate instead of
    quietly emptying production. Every photo it draws is self-served.
    """
    voice = re.compile(r"<figure\b[^>]*\bclass=\"[^\"]*\bvoice\b")
    avatar = re.compile(
        r"<img\b[^>]*\bclass=\"[^\"]*\bvoice__avatar\b[^>]*>"
    )
    pages = [
        dist / locale / landing
        for locale in ("", "de", "ja")
        for landing in LANDINGS
    ]
    drawn = 0
    for page in pages:
        if not page.exists():
            fail(f"landing page {page.relative_to(dist)} was not built")
        html = page.read_text()
        count = len(voice.findall(html))
        if count == 0:
            fail(
                f"{page.relative_to(dist)} draws no voice. The build's "
                "Sanity read failed or returned nothing; its "
                "`[voices]` warning in the build log says why."
            )
        for tag in avatar.findall(html):
            if not re.search(r"\bsrc=\"/_astro/", tag):
                fail(
                    f"{page.relative_to(dist)}: a voice photo is not "
                    f"served from /_astro/: {tag[:120]}"
                )
        drawn += count
    print(f"voices: {drawn} drawn across {len(pages)} landing page(s)")


LOOKS_PAGE = "looks/index.html"


def check_looks_rendered(dist: pathlib.Path) -> None:
    """Every locale's /looks page draws the gallery (#1740).

    `src/lib/looks.ts` reads the KiwiDesk-Looks index at build time
    and, on any failure, draws NO look so a Pages deploy never
    breaks on it. That leniency is silent by construction, so this
    is the watcher: a renamed field, a format bump or a moved repo
    reds the site gate instead of quietly emptying the gallery.
    The trade is the voices check's: an emptied gallery or a GitHub
    outage during the build reds every site PR until it clears.
    Each card owes a detail section at `look-<id>`, so its title
    link lands, and a page is noindex exactly when no sitemap lists
    it, so hiding or listing the gallery is one change to both.
    """
    tag = re.compile(r"<(li|article|meta)\b([^>]*)>")
    attr = re.compile(r'([\w:-]+)\s*=\s*"([^"]*)"')

    def elements(html: str, name: str) -> list[dict[str, str]]:
        return [
            dict(attr.findall(attrs))
            for kind, attrs in tag.findall(html)
            if kind == name
        ]

    def classes(el: dict[str, str]) -> list[str]:
        return el.get("class", "").split()

    listed = set()
    for name in ("sitemap.xml", "sitemap-0.xml"):
        page = dist / name
        if page.is_file():
            for loc in re.findall(r"<loc>(.*?)</loc>", page.read_text()):
                listed.add(urllib.parse.urlparse(loc).path)
    drawn = 0
    pages = [dist / locale / LOOKS_PAGE for locale in ("", "de", "ja")]
    for page in pages:
        where = page.relative_to(dist)
        if not page.exists():
            fail(f"looks page {where} was not built")
        html = page.read_text()
        cards = [
            el["data-look"]
            for el in elements(html, "li")
            if "look-card" in classes(el) and "data-look" in el
        ]
        if not cards:
            fail(
                f"{where} draws no look card. The build's read of the "
                "KiwiDesk-Looks index failed or returned nothing; its "
                "`[looks]` warning in the build log says why."
            )
        details = {
            el.get("id", "")
            for el in elements(html, "article")
            if "detail" in classes(el)
        }
        missing = {c for c in cards if f"look-{c}" not in details}
        if missing:
            fail(f"{where}: no detail section at look-<id> for "
                 f"{sorted(missing)}")
        noindex = any(
            el.get("name") == "robots"
            and "noindex" in el.get("content", "")
            for el in elements(html, "meta")
        )
        path = "/" + str(where.parent) + "/"
        if noindex and path in listed:
            fail(f"{where} is noindex but a sitemap lists {path}")
        if not noindex and path not in listed:
            fail(f"{where} is indexable but no sitemap lists {path}")
        drawn += len(cards)
    print(f"looks: {drawn} card(s) drawn across {len(pages)} page(s)")


def check_looks_teaser(dist: pathlib.Path) -> None:
    """Every landing page draws the looks teaser (#1740).

    `LooksTeaser.astro` draws no section when the looks read fails,
    like the voices, so this is its watcher: each landing must
    carry `section#looks` with at least one card, every card must
    land on a detail section its locale's /looks page builds, and
    the Nerd page must quote a look file. Its subject is the
    teaser's own markup, not the gallery's, so an emptied teaser
    reds here even while /looks still draws.
    """
    section = re.compile(
        r'<section\b[^>]*\bid="looks"[^>]*>(.*?)</section>', re.S
    )
    card = re.compile(
        r'<a\b[^>]*\bclass="[^"]*\blt-card\b[^"]*"[^>]*>'
    )
    href = re.compile(r'\bhref="([^"#]*)#([^"]+)"')
    drawn = 0
    for locale in ("", "de", "ja"):
        looks_page = dist / locale / LOOKS_PAGE
        details = (
            set(re.findall(r'<article\b[^>]*\bid="([^"]+)"',
                           looks_page.read_text()))
            if looks_page.exists() else set()
        )
        for landing in LANDINGS:
            page = dist / locale / landing
            where = page.relative_to(dist)
            if not page.exists():
                fail(f"landing page {where} was not built")
            match = section.search(page.read_text())
            if not match:
                fail(
                    f"{where} draws no looks teaser. The build's read of "
                    "the KiwiDesk-Looks index failed or offered no look; "
                    "its `[looks]` warning in the build log says why."
                )
            cards = card.findall(match.group(1))
            if not cards:
                fail(f"{where}: the looks teaser draws no card")
            for tag in cards:
                link = href.search(tag)
                want = "/" + (f"{locale}/" if locale else "") + "looks/"
                if not link or link.group(1) != want:
                    fail(f"{where}: a teaser card does not link {want}: "
                         f"{tag[:120]}")
                if link.group(2) not in details:
                    fail(f"{where}: teaser card #{link.group(2)} has no "
                         f"detail section on {want}")
            if landing.startswith("nerd/") and (
                "data-look-excerpt" not in match.group(1)
            ):
                fail(f"{where}: the looks teaser quotes no look file")
            drawn += len(cards)
    print(f"looks teaser: {drawn} card(s) across "
          f"{3 * len(LANDINGS)} landing page(s)")


# The page families that wear their own link-preview card, by the
# route under each locale's root; every other page wears the
# banner. `site/src/lib/ogCard.ts` is the page side of this map.
OG_FAMILY_ROUTES = {"/looks/": "looks", "/compare/": "compare"}
OG_DEFAULT_FAMILY = "banner"
OG_SINGLE_TAGS = (
    "og:image", "og:image:width", "og:image:height", "og:image:alt",
    "twitter:card", "twitter:image", "twitter:image:alt",
)


def jpeg_size(path: pathlib.Path) -> tuple[int, int] | None:
    """(width, height) read off a JPEG's SOF marker, or None."""
    data = path.read_bytes()
    if data[:2] != b"\xff\xd8":
        return None
    i = 2
    while i + 9 < len(data):
        if data[i] != 0xFF:
            return None
        marker = data[i + 1]
        length = int.from_bytes(data[i + 2:i + 4], "big")
        if marker in (0xC0, 0xC1, 0xC2):
            height = int.from_bytes(data[i + 5:i + 7], "big")
            width = int.from_bytes(data[i + 7:i + 9], "big")
            return width, height
        i += 2 + length
    return None


def check_og_images(dist: pathlib.Path) -> None:
    """Every indexable page carries its own link-preview card.

    A share card fails silently: a page with no `og:image`, or one
    pointing at another family's or another language's card, still
    builds green and only looks wrong in someone else's chat. So
    each built page without a robots noindex owes exactly one each
    of `OG_SINGLE_TAGS`; the image is on the published host, exists
    in `dist`, and is as large as its width/height tags say; the
    twitter tags repeat the og ones; the file is its family's card
    in the page's own `<html lang>` (`og-looks.de.*.jpg` on
    /de/looks/); and the alt is that card's catalog string. The
    families are read off `ogCard.ts`, so a family the helper gains
    without a route here reds instead of being skipped.
    """
    lib = source_without_comments(REPO / "site/src/lib/ogCard.ts")
    block = re.search(r"const cards[^=]*=\s*\{(.*?)\n\};", lib, re.S)
    if block is None:
        fail("could not read the card map in site/src/lib/ogCard.ts")
    families = set(re.findall(r"^\s*(\w+):\s*\{", block.group(1), re.M))
    routed = set(OG_FAMILY_ROUTES.values()) | {OG_DEFAULT_FAMILY}
    if families != routed:
        fail(f"ogCard.ts names card families {sorted(families)}, but "
             f"check_og_images routes {sorted(routed)}; give a new "
             "family its route in OG_FAMILY_ROUTES")
    locales = sorted(p.stem for p in (REPO / "site/src/i18n").glob("*.json"))
    catalogs = {
        lang: json.loads(
            (REPO / f"site/src/i18n/{lang}.json").read_text("utf-8"))
        for lang in locales
    }
    host = canonical_host()

    class Head(html.parser.HTMLParser):
        def __init__(self) -> None:
            super().__init__(convert_charrefs=True)
            self.lang = ""
            self.meta: dict[str, list[str]] = {}

        def handle_starttag(self, tag, attrs):
            a = {k.lower(): v or "" for k, v in attrs}
            if tag == "html":
                self.lang = a.get("lang", "")
            elif tag == "meta":
                key = a.get("property") or a.get("name") or ""
                self.meta.setdefault(key, []).append(a.get("content", ""))

    seen: set[tuple[str, str]] = set()
    checked = 0
    for page in sorted(dist.rglob("*.html")):
        head = Head()
        head.feed(page.read_text(encoding="utf-8"))
        where = str(page.relative_to(dist))
        if any("noindex" in c for c in head.meta.get("robots", [])):
            continue
        checked += 1
        for name in OG_SINGLE_TAGS:
            count = len(head.meta.get(name, []))
            if count != 1:
                fail(f"{where}: carries {count} {name} tag(s), not one")
        tag = {name: head.meta[name][0] for name in OG_SINGLE_TAGS}
        if tag["twitter:card"] != "summary_large_image":
            fail(f"{where}: twitter:card is {tag['twitter:card']!r}")
        if tag["twitter:image"] != tag["og:image"]:
            fail(f"{where}: twitter:image {tag['twitter:image']} is not "
                 f"og:image {tag['og:image']}")
        if tag["twitter:image:alt"] != tag["og:image:alt"]:
            fail(f"{where}: twitter:image:alt differs from og:image:alt")
        lang = head.lang
        if lang not in catalogs:
            fail(f"{where}: <html lang={lang!r}> is not a site locale")
        sub = "/" + where.removesuffix("index.html")
        if lang != "en" and sub.startswith(f"/{lang}/"):
            sub = sub[len(lang) + 1:]
        family = OG_FAMILY_ROUTES.get(sub, OG_DEFAULT_FAMILY)
        url = urllib.parse.urlparse(tag["og:image"])
        if url.scheme != "https" or url.netloc != host:
            fail(f"{where}: og:image {tag['og:image']} is not an "
                 f"absolute URL on {host}")
        image = dist / urllib.parse.unquote(url.path).lstrip("/")
        if not image.is_file():
            fail(f"{where}: og:image {url.path} is not in the build")
        stem = f"og-{family}" + ("" if lang == "en" else f".{lang}")
        if not re.fullmatch(re.escape(stem) + r"\.[\w-]+\.jpg", image.name):
            fail(f"{where}: wears {image.name}, not the {family} card "
                 f"in {lang} ({stem}.jpg)")
        size = jpeg_size(image)
        stated = (tag["og:image:width"], tag["og:image:height"])
        if size is None or tuple(map(str, size)) != stated:
            fail(f"{where}: og:image:width/height say {'x'.join(stated)} "
                 f"but {image.name} is {size}")
        want_alt = catalogs[lang].get(f"og_alt_{family}", "")
        if not want_alt or tag["og:image:alt"] != want_alt:
            fail(f"{where}: og:image:alt is not the og_alt_{family} "
                 f"string of the {lang} catalog")
        seen.add((family, lang))
    # Docs are English-only, so only the banner owes every locale.
    owed = {(f, lang) for f in families for lang in locales}
    if not owed <= seen:
        fail(f"no built page wears {sorted(owed - seen)}")
    print(f"og images: {checked} indexable page(s) wear their family's "
          f"card in their own language, {len(owed)} card(s) in use")


def check_look_format() -> None:
    """The gallery's "Needs a newer KiwiDesk" line compares against
    the look format the app reads, `LookDocument.currentFormat`.

    Equal on main, not tied to the release stamp: KiwiDesk-Looks'
    `lookcheck.py` refuses a look newer than its `keys.json`, which
    syncs only at a release, so an early bump mislabels no look.
    """
    swift = (
        REPO / "Sources/KiwiDeskCore/Appearance/LookDocument.swift"
    ).read_text(encoding="utf-8")
    site = (REPO / "site/src/lib/looks.ts").read_text(encoding="utf-8")
    app = re.search(r"static let currentFormat = (\d+)", swift)
    shown = re.search(
        r"export const APP_LOOK_FORMAT = (\d+);", site
    )
    if app is None or shown is None:
        raise SystemExit(
            "check-site-tokens: could not read LookDocument.currentFormat "
            "or APP_LOOK_FORMAT; the gallery's newer-app label is "
            "unguarded until this parser is fixed"
        )
    if app[1] != shown[1]:
        fail(
            f"looks: APP_LOOK_FORMAT is {shown[1]} but "
            f"LookDocument.currentFormat is {app[1]}, so the gallery "
            "misjudges which looks need a newer KiwiDesk"
        )
    print(f"looks: gallery and app agree on look format {app[1]}")


def listed_inputs(workflow: str) -> list[str]:
    """The workflow's `paths:` list, in the filter step's grammar."""
    entries: list[str] = []
    inside = False
    for line in workflow.splitlines():
        if line == "    paths:":
            inside = True
        elif inside and not re.fullmatch(r"[ \t]*(#.*)?", line):
            if not line.startswith("      "):
                break
            entry = re.fullmatch(
                r'      - "([A-Za-z0-9._/-]+(?:/\*\*)?)"', line
            )
            if not entry:
                fail(
                    f"site.yml: {line.strip()!r} is neither a plain "
                    'path nor "dir/**", which the filter cannot compare'
                )
            if (REPO / entry[1]).is_dir():
                fail(
                    f'site.yml: "{entry[1]}" is a directory, and only '
                    f'"{entry[1]}/**" matches what is inside it'
                )
            entries.append(entry[1])
    if not entries:
        fail("site.yml's list of inputs read empty")
    return entries


def is_listed(path: str, entries: list[str]) -> bool:
    return any(
        path == entry
        or (
            entry.endswith("/**")
            and (path + "/").startswith(entry[:-2])
        )
        for entry in entries
    )


def gate_scripts(roots: list[str]) -> list[str]:
    """`roots` and every repo module they import, transitively."""
    seen: list[str] = []
    work = list(roots)
    while work:
        script = work.pop()
        if script in seen:
            continue
        seen.append(script)
        text = (REPO / script).read_text("utf-8")
        modules = re.findall(r"^\s*from (\w+)", text, re.M)
        for spelled in re.findall(r"^\s*import ([\w ,.]+)", text, re.M):
            modules += [
                name.split()[0] for name in spelled.split(",") if name.strip()
            ]
        for module in modules:
            path = f"scripts/{module}.py"
            if (REPO / path).exists():
                work.append(path)
    return seen


def site_outside_reads(root: str) -> tuple[list[str], list[str]]:
    """Symlink targets and `../` paths leading out of the site."""
    site = REPO / root
    links: list[str] = []
    climbs: list[str] = []

    def out_of_site(target: str) -> str | None:
        target = os.path.normpath(target)
        inside = target.startswith(str(REPO) + os.sep)
        if not inside or target.startswith(str(site) + os.sep):
            return None
        return os.path.relpath(target, REPO)

    for folder, dirs, files in os.walk(site):
        if pathlib.Path(folder) == site:
            dirs[:] = [
                name for name in dirs
                if name not in {"node_modules", "dist", ".astro", ".cache"}
            ]
        for name in dirs + files:
            path = pathlib.Path(folder) / name
            if path.is_symlink():
                target = out_of_site(
                    os.path.join(folder, os.readlink(path))
                )
                if target:
                    links.append(target)
        for name in files:
            path = pathlib.Path(folder) / name
            if path.is_symlink() or path.suffix not in SCAN_SUFFIXES:
                continue
            text = source_without_comments(path)
            found = [
                os.path.join(folder, literal)
                for literal in re.findall(
                    r"""["'`]((?:\.\./)+[^"'`\s?]+)(?:\?\w+)?["'`]""",
                    text,
                )
            ] + [
                os.path.join(
                    site, "..", *re.findall(r'''["']([^"']+)["']''', segments)
                )
                for segments in re.findall(
                    r'''process\.cwd\(\),\s*["']\.\.["']'''
                    r'''((?:,\s*["'][^"']+["'])+)''',
                    text,
                )
            ]
            for target in map(out_of_site, found):
                if target and (REPO / target).exists():
                    climbs.append(target)
    return links, climbs


def check_gate_inputs() -> None:
    workflow_path = ".github/workflows/site.yml"
    workflow = (REPO / workflow_path).read_text("utf-8")
    entries = listed_inputs(workflow)
    job = re.search(
        r"^  build:\n(.*?)(?=^  \S|\Z)", workflow, re.M | re.S
    )
    if not job:
        fail("site.yml has no build job")
    body = "\n".join(
        line for line in job[1].splitlines()
        if not line.lstrip().startswith("#")
    )
    root = re.search(r"working-directory: (\S+)", body)
    if not root:
        fail("site.yml's build job names no working directory")
    roots = re.findall(r"\.\./(scripts/[\w.-]+)", body)
    scripts = gate_scripts(roots)
    joins = [
        "/".join(re.findall(r'"([^"]+)"', spelled))
        for script in scripts
        for spelled in re.findall(
            r'REPO((?:\s*/\s*"[^"]+")+)(?!\s*/)',
            (REPO / script).read_text("utf-8"),
        )
    ]
    links, parents = site_outside_reads(root[1])
    # An empty family means its scan stopped seeing the tree, which
    # would pass for having found nothing to hold.
    for name, family in (
        ("script run by the build job", roots),
        ("repo module import", scripts[len(roots):]),
        ("repo join", joins),
        ("symlink under the site", links),
        ("read above the site", parents),
    ):
        if not family:
            fail(f"found no {name}: this check no longer reads the gate")
    required = {root[1], workflow_path, *scripts, *joins, *links, *parents}
    missing = sorted(p for p in required if not is_listed(p, entries))
    if missing:
        fail(
            "the site gate reads these but site.yml's list of inputs "
            f"does not name them, so a PR on one skips: {missing}"
        )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--dist",
        required=True,
        help="path to the built site (for the artifact checks)",
    )
    args = parser.parse_args()

    tokens = token_map()
    check_token_layer(tokens)
    check_accent(tokens)
    check_gate_inputs()
    check_look_format()
    dist = pathlib.Path(args.dist).resolve()
    check_branded_404(dist)
    check_appcast(dist)
    check_promoted_download(dist)
    check_guide_routes(dist)
    check_sitemaps_disjoint(dist)
    check_locales(dist)
    check_var_references(dist)
    check_markdown_pipeline(dist)
    check_unreleased_markers(dist)
    check_typed_changelog(dist)
    check_release_images(dist)
    check_roadmap_feed(dist)
    check_llms_txt(dist)
    check_raster_favicon(dist)
    check_inline_scripts_hashed(dist)
    check_no_sanity_in_dist(dist)
    check_voices_rendered(dist)
    check_looks_rendered(dist)
    check_looks_teaser(dist)
    check_og_images(dist)


if __name__ == "__main__":
    main()
