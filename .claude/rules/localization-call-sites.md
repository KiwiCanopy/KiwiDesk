---
paths:
  - "Sources/KiwiDeskCore/Localization/**"
  - "Sources/KiwiDesk/LocaleScopedRoot.swift"
  - "Sources/KiwiDesk/BrandAssets.swift"
  - "Sources/KiwiDesk/Settings/Components/AI/AISetup*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/NavCommand*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Language*.swift"
  - "Sources/KiwiDesk/Updates/UpdateNotes*.swift"
  - "Sources/KiwiDesk/Updates/UpdateSpotlight*.swift"
  - "Sources/KiwiDesk/Updates/NextOnMyList*.swift"
---

# How a localized string is written

Part of [localization.md](localization.md), which holds the
family's shared rules and its index.

## Call sites

Every GUI string routes through `L("key", "English")`
(`LocalizationManager.swift`). English is the source of truth,
inlined at the call site, with per-key fallback when a locale
omits a key. Two exceptions are ruled. Everything drawn INSIDE
an update-notes card — headings, dates, links — reads
`UpdateNotesEnglish` and never `L()`, because the notes it frames
are English (#1849); the strip, the title and the buttons around
the cards stay `L()` (`NextOnMyListTests` ▸
`cardsSpellNoLocalizedString`). The AI page's setup prompt is
the second ruled exception (#1685): it is copied for an AI app's
model, which needs its command path and JSON verbatim, so it is
English with a "Reply in <language>." line and never `L()`
(`AISetupRowWiringTests` ▸ `setupPromptStaysEnglish`).

A value interpolated into a sentence (a name, a count) MUST go
through the `L(key, english, args...)` overload with **positional**
`%1$@` / `%1$d` specifiers, never `+`-concatenated fragments — a
translation can't reorder pieces stitched together in Swift, and
many languages need to.

**An interpolated value must not have to AGREE with the sentence it
lands in.** A name and a number never do (a COUNT carries its own
bullet in [localization-labels.md](localization-labels.md) — nothing
may have to agree with that either). A word that does — an
adjective, a noun in a case the frame sets — must not be handed
around as one shared value: the translator of that value never sees
the frame, and two frames wanting different cases cannot both be
served. Author one key per resulting sentence instead. English is
where this hides, since its adjectives do not inflect and always
precede their noun, so the call site reads correctly in the one
language the author checks. Nothing scans for it; what is held are
the sub-classes fixed so far — #1110's four track rows, pinned by
`TrackRowSentenceTests`, and #1287's App Bar cross-reference, where
a shared `common.on` participle went into two frames whose noun is
feminine in four catalogs, pinned by `AppBarXrefSentenceTests`.

Ask whether the value must change form BETWEEN the frames it
serves, not whether it is a word. `keybinding.dir.*` next door
is words and is not this defect: "Focus window %1$@" and "Swap
with window %1$@" put the value in the same role, so whatever
form a locale finds serves both (`de` "links", `ru` "слева",
`ja` "左"). A second frame that puts the value somewhere else
is what a shared value cannot survive.

#1110 is the worked case: `keybinding.seq.next` / `.prev` —
"next" / "previous" standing alone — went into "Move window to
%1$@ track" and "Swap with %1$@ track". Five catalogs rendered a
row ungrammatically from the day it shipped — `de` "in den
nächste Track", `it` "sul track successiva", `ja` "トラック 次 に
移動", `ko` "트랙 다음(으)로 이동", `zh-Hans` "轨道 下一个". `ru`
paid the other half of the cost, and it is the half worth
knowing about: no form of «следующий» serves both frames, so
that catalog escaped by REWRITING the swap row as a coordination
— "Поменять местами текущий и следующий Track", naming the
current Track only to dodge the instrumental the natural
sentence wants. A frame like this does not always ship a visible
defect; it can instead spend the translator's only way out.

A key joins `common.` only when the same ENGLISH names the same
ACTION at every call site, **checked at each site rather than
inferred from the two values being byte-identical**. Identical
English is the symptom that prompts the look; two surfaces
happening to say "Open" is not one key. Where the test passes,
merge with `scripts/rename-key` — one key cannot disagree with
itself across ten locales, and a twin can, silently, at the next
round that touches one of them. Where it fails, an area-owned
key in each namespace is correct even when the two read alike.
Say in the merge which call sites you verified: nothing can
re-derive that they route to the same behavior, and `common.`
is one careless merge away from being a drawer.

Because the same English text can in principle be authored at two
call sites for one key, `extract-keys` fails loudly on any such
drift rather than silently picking one.

**A localized value is COMPUTED per read, never stored in a
`static let`.** A `static let` is a lazily-initialised global: it
resolves `L()` once, at first touch, and caches for the life of
the process. `LocaleScopedRoot` rebuilds the whole view tree on a
language switch, so every per-read call follows — but it cannot
recompute a stored value, which keeps whichever locale was live
at that first read. The symptom is order-dependent, not
page-dependent, which is what made #1311 read as "only the Bars
page": the page visited while German froze German, and its twin,
first opened after the switch, was correct. Reach for a computed
`static var`; where an expensive value must stay cached, cache
the value and apply the localized part per read
(`BrandAssets.menuBarIcon`). Storing a CLOSURE that resolves
`L()` later is the sanctioned deferral, and `NavCommand` is the
one type that does it — its `displayLabel` / `help` /
`unavailable` are resolved by `resolvedLabel` at read.
`LocalizedStaticStorageTests` holds this over both source trees,
and an entry added to its `allowed` map must name what makes
that survivor safe. Know the reach: it follows a helper only
within ONE file, so a store fed by another file's localized
helper is review's, not the guard's.

The GUI language pick persists in `UserDefaults`
(`LocalizationPreference`), never `gui.json` — it is documented as
side-effect-free and must never create a sidecar or flip
`KiwiCore.isGuiManaged`.
