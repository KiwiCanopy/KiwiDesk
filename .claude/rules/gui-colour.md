---
paths:
  - "Sources/KiwiDesk/Settings/**"
  - "Sources/KiwiDesk/Onboarding/**"
  - "Sources/KiwiDesk/Shortcuts/**"
  - "Sources/KiwiDesk/Updates/**"
  - "Sources/KiwiDesk/BootNotice/**"
  - "Sources/KiwiDesk/CuePlate/**"
  - "Sources/KiwiDesk/Jump/**"
  - "Sources/KiwiDesk/LookPicker/**"
  - "Sources/KiwiDesk/SpaceOverview/**"
  - "Sources/KiwiDesk/NewScreenSetup/**"
  - "Sources/KiwiDesk/AppDelegate*.swift"
---

# GUI: colour and glass

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## Colour (#678 turn 16b)

Every surface, border and ink in the Settings tree comes from
`SettingsTheme`. The obligations that fall out of it:

- **A new colour goes through the theme.** A hex literal or a
  system colour beside a view is the drift the type exists to
  end. `SettingsThemeTokenTests` holds the only copy of the hex
  table (alphas included — `planeRing` is a construction that
  exists in dark only) and resolves each token under `.aqua` AND
  `.darkAqua`, so a token wired to one branch in both modes
  reds; `SettingsThemeWiringTests` puts every declared token in
  exactly one of two lists — wired at a named render site, or
  deferred with a reason — so a token nothing draws cannot ship
  quietly. Two lenses hold the pass-7 verdicts:
  `SettingsThemeContrastTests` computes WCAG ratios from the
  shipped tokens at the render's own alpha — its pairing list is
  hand-kept, so **a change drawing an ink on a surface it did
  not draw on before adds the pairing there in the same change
  set** —
  and `SettingsRawColorTests` bans
  fixed hues, RGB literals and fixed white/black outside its
  reasoned maps, with `SettingsFixedGroundTests` banning both
  hierarchical greys and ambient-inked controls on the
  FIXED-dark chrome families
  (stem-derived, so a §2.1 split cannot fall out of it) — on
  mode-varying surfaces `.secondary` still self-inverts and
  "prefer a concrete ink" stays a preference.
- **A plane's edge is `hairline`; a rule that is no plane's edge
  is `hairlineSubtle`** — between a card's groups or entries,
  between chips in a strip. `hairline` is the stronger in both
  modes (`SettingsThemeTokenTests`): in dark a rule at the edge's strength competes with the
  edge of what holds it, and in light the edge has to shape a white
  card on a pale page (#3040). No scan tells a rule from an edge, so
  this is review's.
- **A dark plane on a dark ground takes the `planeRing` seam**
  (16b's one non-swap construction): where a fixed-dark surface
  meets a mode-varying one — the plate, the save pill, the
  search panel, a drag lift whose black shadow dies in dark —
  the inset light line is the edge, drawn OVER any hairline,
  transparent in light by the token itself, never by a
  `colorScheme` branch. The light plate (#2859) is not a dark
  plane: its edge is its own token, `lightEdge`, carried in the
  resolved paint (`SchematicPalette.edge`), and `planeRing`
  stays the dark seam unchanged.
- **`Color.accentColor` is not the accent.** It reads the user's
  *system* accent and is unaffected by `.tint`, so in this
  window it renders the app's own decoration in a hue the app did
  not choose. Retired outright, along with the two `NSColor`
  window surfaces, by the lens in `SettingsThemeWiringTests` —
  which carries no exemption map on purpose.
- **A focus RING is the exception, and stays the platform's**
  (#833). `NSColor.keyboardFocusIndicatorColor` reads the user's
  system accent and ignores `.tint` exactly as
  `Color.accentColor` does, but here that is right: a focus ring
  follows their accent AND their "Increase contrast" and
  focus-ring settings, which is behavior, and the north star
  binds behavior to the platform. So **leave a `TextField`'s
  ring alone** — converting one to `.plain` to paint it kiwi
  removes the platform's indicator, and a control that does that
  owes an indicator of its own plus the contrast the platform's
  had — the search chip is the worked example, which took
  `.plain` for the chip shape and then owed itself an indicator
  (its accent at 0.55 measured 1.52:1 on `sunken` and had to go
  to full strength). The argument is in
  `docs/design-decisions.md` ▸ a focus ring is the platform's.
- **The accent marks control FILLS, never text naming a value.**
  A checked checkbox, a selected segment, a prominent Save.
  **A control style that colours its label from the tint owes a
  neutralisation a guard can count** — the menus pair it per
  call site, `.menuStyle(.borderlessButton)` →
  `neutralMenuLabel()`, or `neutralIconMenuLabel()` where the label
  is only an icon (`IconMenuInkTests`), and the menu-style pickers
  pair `.pickerStyle(.menu)` → `neutralMenuLabel()`,
  because macOS 27 draws a picker's label from the tint while
  the window is key where macOS 26 did not — a style the census
  does not count is one the next OS can turn green, and a
  `Picker` with NO style is the pop-up on macOS and counted
  nowhere, so a pop-up picker names `.pickerStyle(.menu)`
  explicitly (#1502, `SettingsLabelNeutralityTests`; a menu on a
  tinted panel states the panel's ink instead, listed in its
  `panelInk`, #4167) — and a
  `.bordered` action button takes `settingsActionButton()`,
  which seals the style to `neutralButtonLabel()` by
  construction (#771) after per-call-site pairing shipped the
  same defect in a second style (#759). So treat the style as the unit, not the
  site: the fix is never a local recolour. A raw
  `.buttonStyle(.bordered)` is legal only in
  `SettingsBorderedSealTests`' `borderedExempt` map — the one
  copy of who may, whose entries name the source token that IS
  each reason, so an exemption whose grounds have gone reds —
  and a direct `.neutralButtonLabel()` on any other style stays
  enumerated in `SettingsLabelNeutralityTests`'
  `neutralisedDirectly`. A button with no `.buttonStyle` at all
  renders bordered on macOS and takes the tint identically
  while matching no needle — give an action button an explicit
  style, which is what brings it under the guards
  (`SettingsButtonStyleConventionTests`, whose arithmetic
  counts a seal as naming one).
- **A button carrying an accent FILL takes the second seal.**
  `.borderedProminent` picks its own label colour, and on macOS
  that is white — which `SettingsTheme.accentInk`'s docstring
  rules out on kiwi, and whose legal replacement
  `SettingsThemeContrastTests` measures. So an
  accent-filled primary action takes `kiwiProminentButton()`,
  which pairs the fill with `accentInk` by construction exactly
  as `settingsActionButton()` pairs the bordered rank with its
  neutralisation one rank down; both spellings count as naming a
  style in `SettingsButtonStyleConventionTests`. Read neither
  seal as a finished sweep: a site still on `.borderedProminent`
  is drawing white on the accent, and adopting the seal there is
  its own change and its own eye-confirm.
- **A button that opens a pop-up of its own takes the third
  seal, `settingsPopUpTrigger()`** — the Font and app pickers'
  triggers and the profile chip — so from outside it reads as the
  native pop-up beside it (a compact `IconPicker`, a shortcut row's
  or a narrow Space row's, is an icon button instead, #4152): a
  capsule with no edge on the chip fill ladder, still lifting under
  the pointer (owner ruling 2026-10-17). It drops `chipEdge` for these triggers alone; an
  action button keeps the edge. The seal pairs
  `PopUpTriggerStyle` with `neutralButtonLabel()` by
  construction, and that style is spelled nowhere else
  (`PopUpTriggerTests`); it counts as naming a style in
  `SettingsButtonStyleConventionTests` and is banned on fixed-dark
  grounds with the others (`SettingsFixedGroundTests`).
- **`UpdateAlertButtonStyle` is the two update alerts' alone**
  (#3937): a full-width capsule with no edge, standing in there for
  both `settingsActionButton()` and `kiwiProminentButton()`, and
  pairing the accent with `accentInk` as the latter does. A further
  surface wanting it asks for its own ruling
  (`UpdateAlertLayoutTests` ▸ `styleStaysInTheAlerts`).
- **`LookWallpaperButtonStyle` is the look picker's "Wear with
  Wallpaper" button's alone** (#4180): a capsule over a wallpaper,
  filled only with the caption's ink at rest 0, hover and press,
  never the `chip*` tokens tuned for the Settings page. Never fold
  it into `ButtonChipStyle`; a further surface wanting it asks for
  its own ruling (`LookWallpaperButtonStyleTests` ▸
  `styleStaysInThePicker`).
- **A state on the accent seal is a FILL swap, never an opacity
  over the ground.** A translucent state composites against
  whatever the button sits on, so one modifier pressed darker on
  the tour's page and lighter on the save pill and drained the
  label the seal exists to keep readable — the #1198 defect one
  layer in. Each state names its own opaque token, which is what
  lets the style promise a ratio it can measure;
  `KiwiProminentButtonStateTests` holds the spelling and the
  rest > pressed > disabled rank, and `AccentStateSeparationTests`
  holds the colour-vision floors. **A new site taking the seal
  adds the ground it sits on to that first suite's hand-kept
  list**, the same obligation the contrast suite's pairing list
  carries — a ground nothing lists is one the disabled fill's
  legibility is measured on by nobody.
- **Where the ground is fixed, the ink must be fixed too.**
  The hierarchical-grey ban below is one half of this; the
  control side is the other, and it bites hardest in the state
  nothing renders in a test — an inactive window. Owning the
  ink is NOT the test, which is the trap: `settingsActionButton()`
  states its own `SettingsTheme.ink`, and `ink`'s light value is
  byte-identical to `savePill`, so it collapses exactly as
  AppKit's own pick does. Both spellings are therefore banned on
  these families by `SettingsFixedGroundTests`'
  `fixedGroundsBanAmbientButtonInk`, along with the two
  neutralisations, which carry the same token (#1198;
  `docs/ui-patterns.md` ▸ the accent-fill exception carries the
  measurements, and is the one place they are stated).
- **A `.plain` control on a fixed-dark family states its own
  ink.** `.plain` draws none, so it is the one legal way through
  that arm — and a site that then names no `foregroundStyle`
  inherits the ambient `.primary` and reopens #1198 one control
  over. No needle can see that, which is why it is written here
  as an obligation rather than left to the guard.
- **A file family whose GROUND is a fixed-dark token joins
  `fixedGroundStems` in the same change set.** That list now
  governs two invariants, and `expectEveryStemMatched` only
  proves a DECLARED family still matches a file — a family that
  never joined is silently outside both bans. The list holds
  file stems, so what joins it is the family, not the token:
  a file that merely draws a fixed-dark plate as ONE element on
  a mode-varying ground is deliberately outside the model —
  widening the stems there would ban an ambient ink across a
  file whose own ground does move. **Whatever such a file draws
  ON that plate still states a fixed ink**, and only review can
  see it; `SettingsFixedGroundTests`' docstring names the
  shipped cases. A plate counts as fixed here: a picture reads its
  paint (#2859, #3041), so its ink is the resolved paint's, never an
  ambient grey, and Advanced's Layouts sketch files sit in the
  stems for it.
- **A warning takes `WarningBox`, never a `warningSurface` fill of
  its own** (#2982, `WarningBoxSeamTests` ▸ `oneFill`,
  `WarningBoxSeamTests` ▸ `sitesTakeTheBox`).
- **Prefer a concrete ink to `.secondary` wherever an ancestor
  may set a foreground.** `.secondary` and `.tertiary` are
  *hierarchical* — derived from the enclosing foreground, not from
  a fixed grey — so one container-level `.foregroundStyle` turns
  every caption beneath it into a translucent shade of that
  colour. A container-level foreground plus a tinted row is how
  the header and the empty-icon placeholder both shipped
  green-on-green for an afternoon.
- **No `foregroundStyle` with a secondary layer on a container
  holding a native bezel control** — a checkbox, a radio group, a
  switch, a pop-up (#3734). A checkbox paints its unchecked face
  with the secondary layer of a hierarchical style set above it:
  a window-wide `.foregroundStyle(.primary, .secondary)` drew the
  New Screen Setup window's unchecked box as a solid dark grey
  square (macOS 27.2, 2026-11-30). The others are unmeasured and
  take the same rule. Set the ink on each `Text`
  from `SettingsTheme` instead, and leave a native control's own
  label its system ink. A tinted panel's styles (the bullet on
  `panelGlassChrome` below) sit over a text field, which paints
  no secondary face, so they are outside this. The Update and New
  Screen Setup windows' ground, `updateWindowGround()`, is
  `SettingsTheme.card` and sets no style
  (`UpdateWindowGroundTests`); their folders spell no hierarchical
  style, and only a notes card holding no native control sets a
  two-layer one (`UpdateWindowInkTests`). Any other container is
  held by review.

## This tree draws glass through one modifier

`glassChrome(in:)` is the SwiftUI home for the Liquid Glass
branch, the way `GlassPlate.swift`'s docstring is the AppKit
one. Same platform feature, same `macOS 26` line, different call
— so a second `#available` spelled at a call site is how the two
halves of one idea come to disagree.

Obligations:

- **A surface adopting glass calls `glassChrome(in:)`**, never
  `.glassEffect` beside it, and gets the fallback and the clip
  for free. `GlassChromeSeamTests` holds both — the call's one
  home, and the clip OUTSIDE the availability branch, which the
  first cut got wrong: `glassEffect(_:in:)` draws in a shape
  without clipping to it, so the modifier built to stop the two
  halves disagreeing shipped them disagreeing. Content that draws
  past the shape takes the glass as a `.background` layer, since the
  modifier clips what it wraps (#4280, `SearchPanelClickTests` ▸
  `glassIsAGround`).
- **A popover wears `settingsPopoverChrome()`**, the one Settings
  popover surface (#2503), or is ruled out with its reason in
  `SettingsPopoverChromeCensusTests`' `exempt` map — the one copy
  of who may — by #2399's test: a popover whose meaning rides in
  fills or hues stays on the material
  (`docs/design-decisions.md` ▸ the search results entry).
- **The fallback keeps today's design**, not a glass-adjacent
  approximation (owner, 2026-09-07). *Keep the old design* and
  *keep the design language* are different answers and the first
  is ours: a surface degrading to something nearly glass claims a
  finish the machine cannot draw. **A fallback carries a Fill
  only by ruling**: KiwiHub and the cue plates wear it flat over
  their material, minted by `KiwiShelf.frostFill(opaque:)` and
  drawn by `panelGlassChrome` alone, with no fade and no rim
  (#2569 ▸ amendment; `PanelGlassTests`, `PanelGroundTests`). A
  further fallback wearing a colour argues its own entry in
  `docs/design-decisions.md`; no scan holds a second reader of
  `PanelGround.frost` in this tree, so that half is review's.
- **Glass here carries a Fill only by ruling, and only as the
  `tint` parameter's `GlassPaint`** — minted by `GlassTint.paint`
  alone, nil for an untinted surface (bars-glass-tint.md ▸ A stored Fill
  becomes a colour on glass in ONE place). The ruled surfaces are
  KiwiHub and the cue plates while Core's pure
  `KiwiShelf.panelGround(glassDrawn:reduceTransparency:)` answers
  `.glass` (#2569), drawn
  through the one `panelGlassChrome`, which picks the Fill, the
  variant, the inks and KiwiHub's paint from `PanelGlass`'s ground
  under the live Reduce transparency (`PanelGlassTests`), each
  plate on an `ActiveGlassPanel` whose rim is glass's alone
  (#2569; input-and-animation-space-motion.md for Core's plates); otherwise
  they hand `tint` nil,
  as does every surface no ruling names. Never reach for
  `Glass.tint(_:)`: it is a **dimmer** — measured 2026-09-07, a
  neutral tint took a plate from luminance 144 to 134 with chroma
  rising, which is what AppKit's `tintColor` does ▸ #390 — so it
  neither lightens a plate nor colours it. A further tinted
  surface argues its own entry in `docs/design-decisions.md` (▸
  the shortcuts panel carries the ruling and its amendment).
- **The variant is a legibility decision, per surface**, and so
  is the fallback: both are required parameters, never
  defaulted, so the compiler holds that every call names them.
  Glass carrying text on bare glass draws `.regular` (the boot
  notice, and KiwiHub and the cue plates while they wear no Fill), a
  surface with nothing to read may take `.clear` (the dragged
  slider knob, #1527), and glass carrying a Fill draws `.clear` —
  the bars, and KiwiHub and the cue plates while they wear it,
  whose variant `PanelGlass` derives from it (#2569,
  `PanelGlassTests`). How the two variants differ per toolkit and
  macOS is measured in `docs/design-decisions.md` ▸ the shortcuts
  panel, never restated here. Moving either is a device sitting,
  not a tidy-up; `GlassChromeSeamTests` holds that both
  parameters reach the branch.
- **A tinted panel's text takes the hierarchical styles `panelGlassChrome`
  sets, never an ink by name.** While the panel wears the Fill, on
  glass or over its material (`PanelGlass.shelf`), it sets
  `KiwiShelf.panelInk(increaseContrast:)` as the `.primary` / `.secondary` /
  `.tertiary` styles beneath the glass, and the reading floor is measured on
  exactly those (`GlassPaintTests`). So content inside KiwiHub or a cue plate
  writes `.primary` / `.secondary` / `.tertiary`; a `SettingsTheme` ink or a
  system label colour spelled there draws the untinted panel's ink on the
  user's Fill, unmeasured. These inks are the look's hex, not
  `SettingsTheme`'s — the ground beneath them is the user's Fill, which the
  theme cannot know — so they are this section's exception to *Colour*'s
  first bullet, and only while the panel wears the Fill. A selected or
  hovered item takes `KiwiHubPaint` from the environment instead
  (`kiwiHubRowInk`): untinted, its theme tokens, which
  `SettingsThemeContrastTests` measures; tinted, the shelf's highlight, whose
  ink `PanelHighlightTests` measures, and hover pair, held to the reading
  floor by `GlassPaintTests` ▸ `hubInksHoldTheFloor` (`PanelGlassTests` ▸
  `rowsReadThePaint`). **A selection or hover fill there draws through
  `KiwiHubPaint.fill`** (#2721), along the panel's axis to the share
  `KiwiShelf.highlightFadeShare` solves for its own ink and for a
  filled row's hover lift, which the paint reads from the shelf
  (`HighlightFadeContrastTests`, `KiwiHubPaintFadeTests`); a ground
  drawn over a fade fill joins that solver, since the one share fades
  every fill (#3264); the scope
  switch, rows, chips and tiles take it, and a button chip on a
  `PanelGlass` surface draws through `ChipFace`, which fades it, never
  a style of its own (#2725). A divider in KiwiHub or a cue plate is a
  `PanelDivider`, which draws the paint's hairline tinted and the system
  separator untinted, never a bare `Divider()` (#2596,
  `KiwiHubDividerTests`, which scans `Jump/` and `CuePlate/`;
  `PanelDividerContrastTests`).
- **A panel held open over the settings draws them live**
  (#2604). KiwiHub reads its glass, Fill and tiles from its
  model's `settings`, which `AppDelegate.settingsReadersChanged`
  refreshes off Core's one `onSettingsChange`; a further surface
  that stays up over `TilingSettings` joins that fan-out rather
  than drawing a copy taken when it opened, and never assigns the
  hook a second time (`JumpPanelLiveSettingsTests` ▸
  `hookIsWiredOnce`). A cue plate is up for a moment and keeps
  the settings it was shown with.
- **A surface states its `.tint` BELOW its glass**, so the
  ground is not inside the tinted environment. Otherwise
  "untinted" rests on `glassEffect` not reading the environment's
  `.tint`, which nobody has measured, and no guard in this tree
  can see it either way.
- **Reduce transparency takes the OFF branch, read LIVE from
  the environment, in the one `GlassChrome` modifier** (#1374).
  The modifier `glassChrome(in:)` applies hands `glassGround`
  `enabled && !reduceTransparency`, so the setting lands on the
  caller's `fallback`, the same one its off state and the pre-26
  branch draw — measured opaque under the setting, 2026-09-13 —
  and the stored `liquid_glass` value is untouched. A panel
  wearing the Fill paints it at full alpha there, asked of
  `PanelGlass.ground(reduceTransparency:)` (`PanelGlassTests` ▸
  `reduceTransparencyMovesTheFill`). The glass
  BRANCH has that one gate; the Liquid Glass row reads the same
  value only to grey with its reason (#1418,
  `GreyOutParityTests`, `GreyOutAnchorTests`), a further reader
  of `accessibilityReduceTransparency` joins
  `ReduceTransparencySeamTests`' allowed map with its reason,
  and a second gate on the branch cannot. The bars' half is
  bars-glass-gate.md's, at `LiquidGlassGate`.
- **A hosted Core overlay view is an engine picture, not
  chrome** (#1645): a preview may host one — glass and tint
  included — rather than re-draw it, and the host draws no shape
  of its own over the hosted view. Which hosted views may carry glass
  is `HostedEnginePictureTests`' register, keyed by the view's
  name, since the SwiftUI scan above cannot see inside one.
