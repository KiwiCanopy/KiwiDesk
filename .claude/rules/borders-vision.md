---
paths:
  - "Sources/KiwiDeskCore/Vision/**"
  - "Sources/KiwiDeskCore/App/KiwiCore+Vision*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp.swift"
---

# Borders: KiwiVision's plate

Part of [borders.md](borders.md), which holds the
family's shared rules and its index.

## KiwiVision's plate stacks with the ring (#2103)

One plate per screen dims everything below the focused window. It
is an AppKit `.transient` panel joining every Desktop, ordered
only through AppKit, so the `.transient` section
([borders.md](borders.md)) and the #1962 one
([borders-ring-panel.md](borders-ring-panel.md)) bind it too (`StickyOverlaySpanTests` ▸ `plateJoinsAllSpaces`).
Obligations:

- **Stack the plate under the target's ring where the ring draws
  behind its window, and under the window otherwise** — the anchor
  is the one `BorderManager.ringPanel(of:)` reading, taken by the
  sync and kept for the restack, never re-derived beside either
  (`KiwiVisionCoreTests`).
- **The plate stays a child window of its `cornerPanel`, and every
  order and the hide's order-out go to that parent**, or macOS's
  window-sharing picker offers no window under the plate
  (`VisionPlateCornerTests`; the measurement and the routes that
  failed are in `docs/design-decisions.md` ▸ *KiwiVision's plate is a
  child window, so a window under it can be shared*). A new
  screen-sized panel that stands takes the same shape; one that only
  plays is on screen only while it plays
  ([input-and-animation-space-motion.md](input-and-animation-space-motion.md)). That the
  picker still skips a child is a device check.
- **The plates stand down while macOS's window-sharing picker is
  open, and the window list alone says whether it is** (#3968). A
  WindowServer create or destroy only owes a look at `listWindows`,
  through the one `noteVisionPickerChange`, and a create's only
  where a new window sits on the picker's layers: macOS repeats both
  for a window that stays, so never count them. Nothing looks while
  KiwiVision is off or no picker is open, and an open one is looked
  for again on its own, or a lost destroy leaves the plates down for
  good
  (`KiwiVisionPickerTests`). The sign itself — Control Center's
  windows on `pickerLayers` — is a device check on a new
  macOS.
- **Re-stack a plate only from the ring's triggers, through the
  ring's own `BorderManager.ordersOverlay` gate**: the sync at the
  tail of `updateBorders` (the focus moved, a settle pass, no
  WindowServer stream) and the watch's restack phase — a reorder
  event, or the float-tier raise's landing (#2284) — which runs
  the plate AFTER the ring's own re-order. Every plate order goes
  through `VisionManager`'s one ordering door, below or above, and
  a new caller of a plate's `order(below:` or `order(above:` owes
  its ruling in `BorderOrderCensusTests` ▸
  `plateOrderSitesAreCensused`, which also needles the hook's
  place.
- **Watch the target whatever the border setting**: the target
  joins the WindowServer request under KiwiVision's own consumer,
  so a plate re-stacks with borders off (`KiwiVisionCoreTests` ▸
  `targetWatchedWithoutRings`).
- **Floats are dimmed by the plate, never by panels of their own**
  (#2103 owner ruling 2026-10-15, withdrawing ruling 3's per-float
  veils): a raised float lands directly under the focused window
  (#2287), so while a plate shows, KiwiVision's consumer also hears
  the float tier and a float's own reorder event re-stacks the
  target's overlays through the one watch door, the plate landing
  above the float in that event's turn rather than at the raise's
  end. Gate it
  on a shown plate, since each call is a ring and mark order on the
  switch path (#1925) (`KiwiVisionFloatLandingTests`,
  `BorderOrderCensusTests` ▸ `watchRestackSitesAreCensused`).
  Re-adding a per-float panel needs a new ruling.
- **An overlay that hears WindowServer's per-window events
  connects to the one `WindowServerWatch` under its own
  `Consumer` case** (#2275), whose declaration position is its
  place in every phase's fan-out — the mark ahead of the ring so
  it stays above a front ring, the plate after it, the drag markers
  last, nearest under the dragged window — and calls no
  `SkyLightWindowEvents` door itself; the watch owns the request,
  `isActive` and the one gated bounds read
  (`WindowServerWatchTests` ▸ `phaseOrder`,
  `WindowServerWatchSeamTests`). A new consumer rules its
  position in the change that adds it.
- **Read a screen's own stand-down from the shelf's**, filed once per pass by
  `updateBars()` through `noteVisionStandDown`, never a
  `shelfStandsDown` read of the plate's own: that read is a
  WindowServer round trip per screen on the switch path. It is a
  native fullscreen Space or a presentation alone, never a
  Maximize, which reads the bars Hidden (#3346): a screen showing a
  Maximize keeps its plate, so the menu-bar band beside the notch
  stays dimmed (#3061, `FullscreenStandDownTests` ▸
  `maximizeKeepsThePlate`). The sharing picker (#3968) is the one
  other source, for every screen; the two meet in `visionRequest`
  alone.
- **Stand the blur down under Reduce transparency at the one
  `KiwiCore.kiwiVisionDrawsBlur` door, keeping the dim, and read
  whether the blur draws through that door alone** — the plate's
  `visionRequest` and every Settings surface naming the drawn blur
  included, never the stored `visionBlur` beside it, which would
  draw or name the blur under the setting. The plate draws `hud`
  where glass cannot, so the door asks no platform glass
  (`OverlayGlassGateTests` ▸ `overlaysTakeTheGate`,
  `KiwiVisionCensusRenderTests` ▸ `pictureReadsTheDoors`,
  `KiwiVisionSettingsTests` ▸ `flipRedraws`).
- **Every change of the live app-wide values reaches the plate and
  the appearance ledger through the one `appWideLedger` `didSet` →
  `appWideLiveChanged`**, which compares the whole stored group, so
  a new plate input joins `AppWideSettings.Vision` rather than
  being compared beside it (`VisionAppearanceSeamTests` ▸
  `transitionIsWired`, `KiwiVisionStoredTests` ▸
  `valuesRedrawThePlate`).
- **Switch the system appearance only through the one
  `VisionAppearanceSwitch` seam, and move it only through the one
  `retargetVisionAppearance`** — on, off, a new ask, `stop()` and
  `start()` ahead of `loadConfig` — judged against the appearance
  the debt FOUND, never a read taken right after a switch, which
  may not have landed. Every writer of what KiwiVision draws goes
  through the one `setVision` — the public `setKiwiVision` is a
  gated pick over it — `stop()` pairing its clear with the
  transition (`VisionAppearanceSeamTests`). The debt is
  this Mac's state, so it waits in the app's defaults, never the
  config folder, stored BEFORE switching away and cleared going
  home only once a switch was taken; both `makeTestCore` twins
  pin the inert machine (`VisionAppearanceSeamTests`,
  `KiwiVisionAppearanceTests`).
- **A plate's mask never orders, and reads its windows through
  one list seam** (#2103 ruling 21). A mask is a `CAShapeLayer` on
  the veil's content, which clips the blur with the dim (v2 probe
  P8, `VisionMaskPlateTests` ▸ `realPlateTakesTheMask`); a re-mask
  sets a path only where it changed and calls no `order(below:`,
  since one routed through the order gate costs a WindowServer
  round trip per pass (`VisionMaskPlateTests` ▸
  `reshapeOnlyOnChange`). The windows run front to back in
  `VisionMask.Window`s, each hazed or a hole; a shown Space's
  member takes the frame the engine last sent, every other app's
  window the cached `VisionManager.listWindows` read — the one
  front-to-back read, `KiwiCore.liveFrontWindows`, its readers held
  by `ScreenCoveringCallerCensusTests` ▸
  `frontWindowSeamReadersAreRuled` — and a window tracked at the
  read never re-enters it as another app's
  (`KiwiVisionClearWallpaperTests`
  ▸ `departedTrackedWindowStaysOut`). A pass reads the cache; a new
  read is owed by a settle pass, an empty cache or an event that
  adds or removes a window, through the coalesced `oweVisionReshape`
  — never by the pass itself — and a listed window's own WindowServer
  event moves or drops its entry, its reorder re-masking rather than
  re-stacking the plate (`KiwiVisionClearWallpaperTests` ▸
  `listReadCadence`, `eventsKeepTheMaskFresh`). Both `makeTestCore`
  twins pin the seam empty. **Every Core read of a KiwiVision
  setting goes through the one resolver, `VisionLook`**
  (`KiwiCore.visionLook`, `AppWideSettings.look(lens:)`), never
  a flat `appWide.vision…` field beside it: a plain read is
  wrong only while a lens is on, which no plain-mode suite sees
  (#2103 v3, `VisionLookSeamTests`, `VisionLensTests` ▸
  `resolverAppliesEveryField`). **A window's clear verdict is decided
  once per pass, per process, in `KiwiCore.visionClearPids`**, and
  "the same app" is the one identity door,
  `EventLoop.names(_:appOf:lookingUp: false)` — never a bare pid
  compare, which drops #1785's sibling processes, and never a
  LaunchServices lookup on the pass (#1936) — so a further clear
  source joins that function, as Never dimmed did, keyed by
  `AppRef.listKey` — the bundle id read with the list, or the
  process name — whose LaunchServices read runs at a list read
  alone, only while the list is non-empty and only of a process
  the cache has not seen; a source that judges a window rather
  than its app — a lens member, whose title rule may clear some
  windows and not others — is read per window in the walk through
  the one `visionLensClear`, keyed the same way, and the pocket's
  clear windows (#2446) are the second per-window source, read
  through the one `visionPocketClear` by both the walk and
  `lensKeySkip`, so the plates and the lens's keys never disagree
  about them: every out pocket window, which asks for the mask
  itself, and behind a focused one the last window that is no pocket
  window, which a lens judges instead. `noteVisionLastWindow` files that
  window ahead of `updateVision`'s off guard. Never read it from a
  slot's `cameFrom`, which stays the put-back's, or from
  `focusRecency`, which would let another window stand in for a
  closed one
  (`KiwiVisionPocketTests`; `KiwiVisionClearAppTests` ▸
  `siblingProcessIsClear`, `KiwiVisionNeverDimmedTests` ▸
  `neverDimmedAreHoles`, `bundleLookupsAreBounded`,
  `KiwiVisionLensActivationTests` ▸ `membersAreClear`). The mask
  walks path booleans only down to the last clear window, its
  length the one `VisionMask.walkedCount` (`VisionMaskTests` ▸
  `walkedCountStopsAtTheLastHole`), and builds nothing for an
  unchanged input (`VisionMaskPlateTests` ▸ `reshapeOnlyOnChange`).
- **A lens override Settings draws no row for is listed in
  `VisionLens.luaOnlyOverrides`, cleared by the crossing and left
  out by every door that stores running lenses into a `gui.json`
  the GUI manages (#3246)**: the Lua-to-GUI adoption takes
  `VisionLens.settingsDrawn`, and a new such door takes it too
  (`KiwiVisionLensWiringTests` ▸ `overridesHaveRows`,
  `AppWideCrossingEndTests` ▸ `luaAdoptionDropsLensFade`).
- **What KiwiVision draws — off, plain or a lens — is one value
  with one writer, `setVision`, and the lens on follows the stored
  lenses through the one `followActiveLens`**: a write that removes
  or empties it turns KiwiVision off, one that stores it under
  another spelling re-keys it, and a write that renames a lens
  says so in `setAppWide(…renamingLens:)`, alive for that write
  alone, so it re-keys there, never beside it, the lens page's
  Save included (`LensPageSaveTests` ▸ `activeFollowsTheSave`,
  `VisionAppearanceSeamTests` ▸ `oneOnOffWriter`,
  `KiwiVisionLensActivationTests` ▸ `activeFollowsDefinition`,
  `KiwiVisionLensRenameTests` ▸ `activeFollowsTheRename`,
  `persistingRenameFollows`). **A lens is matched by the one
  `AppWideSettings.sameLens`**, never a case compare beside it.
  **Settings draws a lens row for every stored lens and every lens
  a binding names, through the one `KeybindingCatalog.lensOffer`**,
  never for a lens only a session `define_lens` holds, since a
  chord outlives the session; a row owns every spelling of its
  lens (`NavCommand.owns`), so no chord is hidden in any layer, and
  a row for a lens no store holds stays bindable, since a Lua-owned
  setup defines its lenses on every load (`ShortcutsLensNamingTests`). **A GUI write of the lenses seeds from
  and writes the settled list, never the live one**, so a session
  `define_lens` or `delete_lens` never reaches `gui.json` (ruling
  40): the lens page's draft is `LensEdits`, seeded from
  `kiwiVisionStoredLenses` and laid over each list it writes
  (`LensPageSaveTests` ▸ `sessionLensStaysSession`,
  `LensEditsTests` ▸ `appliedKeepsSessionLenses`).
- **A lens's reach is read from adoption state, and followed on
  every change of it** (#2103 rulings 16, 38). A profile leaves a
  lens out through its sparse `lens_reach`, keyed by
  `VisionLens.reachKey`; the live profile's marks ride
  `ActiveProfile`, refiled on every write of its file, and the one
  `profileLeavingOut` reads them over `liveHome` before the
  ownership read, which touches disk — never the profile file on a
  switch path (#1245). `ProfileManager`'s `active` and a config
  load re-judge the lens on through `liveProfileChanged`, and a lens
  turned off for reach says why through its `VisionChangeCause`
  (`KiwiVisionLensReachTests`). A path that moves who owns the
  setup — `gui.json` or `init.lua` written — without a config load
  owes the same `liveProfileChanged` call. **A lens rename or delete owes
  every profile's `lens_reach` a re-key or a clear, and every stored
  binding naming it the same** in the same write, or a later lens of
  that name inherits "left out" and the old chord — through the one
  `VisionLens.reach(_:renaming:to:)` / `reach(_:deleting:)` and
  `KeybindingCatalog.renameLens` / `deleteLens`, which compare names
  through `sameLens` (`KiwiVisionLensRenameTests`,
  `ShortcutsLensRowsTests`). The binding crossing rewrites the Lua a
  rule-reach key is built from, so the lens page's Save applies both
  crossings to the shared base, every profile file and the reach
  snapshot in the one layer pass ahead of the row encode
  (`lensPass`), every rename of a draft at once, as one stored →
  page name map, or a swap merges two lenses — the chords through
  `KeybindingCatalog.renameLenses`, the marks through
  `RuleReachSnapshot.renameLenses` — and an "Applies to" pick
  rewrites every saved profile's marks there too, its lenses
  written after that rule half lands and before any `gui.json`
  write of the Save, on every Save door (`LensPageSaveTests`). A
  write from outside Settings (`set_reach`, #4542) goes through
  `RuleReachSnapshot.setLensReach` and `saveRuleReach`, for a lens
  `gui.json` holds alone: a mark for any other name would meet a
  later lens of that name (`LensReachCommandTests`).
- **A step KiwiDesk's own navigation takes skips what a lens leaves
  out, through the one `lensKeySkip`; a pick skips nothing**
  (#2103 rulings 35, 44, 45). `navigate` asks it once and threads
  it into every navigation model — the geometric search and its
  float tier, scrolling's and monocle's rows and track's index
  math through `Navigation.arrayStep`, whose wrap asks it too —
  and the scroll gesture's own-order step takes it beside. A
  navigation model takes `skip:` with no default, so a new model
  or caller threads it rather than inheriting "skip nothing" —
  review's, since nothing scans for a default. Membership is the
  plates' per-window `visionLensClear` and `visionPocketClear`,
  never an app-set test,
  while the window switcher's split stays by app (`lensHolds`,
  ruling 36). A click, a bar item, hover focus and the window
  switcher are picks and never ask it (`KiwiVisionLensFocusTests`,
  `KiwiVisionLensWrapTests`, `KiwiVisionLensGestureTests`,
  `KiwiVisionLensJumpTests`).
- **A lens's delayed clear is ONE hold, judged at every re-draw
  before its sync** (#2103 rulings 12, 14, 30, 34): `updateVision`
  asks `settleVisionHold` with the target it is about to draw, so a
  new target ends the old hold and may begin one, and a lens that
  stops asking — off, Keep focus off, a delay of 0 — ends it there.
  A hold begins on a CHANGE of target to a window the lens leaves
  out, after a sync that drew the mode on a screen not standing
  down — never KiwiVision turning on — through the one pure
  `VisionHold.begins` verdict; its exemptions — Never dimmed, an
  overlay, KiwiDesk's own window, the clear window's dialog, a
  fresh click that landed it — join that verdict, not a call site.
  It ends at its `.visionHold` deadline, on a press the stamp says
  reached the held window (`visionPressed`, beside `stampLeftClick`
  in the press fan-out), at a settle and at `stop()` — every end
  through `endVisionHold`, since its pill has no timer — and never
  on typing. The pill takes its own overlay, so a refusal flashed
  on the held window never replaces it, and follows the frame last
  sent at each settle, never a re-layout (`KiwiVisionHoldPillTests`).
  While a hold stands the plates order ABOVE the held window and
  its own reorder event re-orders them there, since an activation
  lifts it back (v3 probe P9), and the mask walks it hazed in front
  (`KiwiVisionHoldTests`, `KiwiVisionHoldExemptionTests`,
  `KiwiVisionHoldWiringTests`).
- **Only the window the focus stops keeping clear
  (`visionFocusClear`) fades, and its fade starts and
  commits through the one `fadeLeaving` ahead of the plate's order
  in `sync`** (#2417). Whether a fade is owed is the one
  `KiwiCore.visionLeaving` — a tracked window on a shown Space, so
  a Space switch fades nothing (#2228), never a window a lens held
  or an out pocket window, both ends read through
  `visionFocusClear` so a focus moving onto a pocket window leaves
  nothing (`KiwiVisionPocketFadeTests`)
  — and the plate never orders above the new focus for it. The
  fade's masks reach WindowServer before the order, or the window
  left is covered whole for a frame, and so does any changed mask,
  whether or not a fade is owed (`VisionLeaveFadeSeamTests`,
  `VisionLeaveFadeTests`, `KiwiVisionLeavingTests`).
- **A change of KiwiVision's maximize fill owes the plates one
  re-mask at the late resync** (#3064): the window left is still
  shrinking when its fade masks its slot. Flag it through the one
  `KiwiCore.retireEndedFills`, and route every new retire through
  it, never `retireEndedMaximize` direct on live state; a what-if
  copy calls it on the copy (#4528). Pay it through
  `payVisionSettleReshape` at the tail of `runBorderResync`, never
  a reshape of its own on the focus path (`KiwiVisionMaximizeTests`
  ▸ `settleReshape`).
- **Nothing focused shows no plate**, a standing one included, so
  no plate stays stacked under a window that left
  (`VisionManagerTests` ▸ `noTargetNoPlateShown`).
- **Its on/off is a session value, carried by no snapshot**: off at
  every launch, an in-place restart included, and off when the
  core stops — silently, since a stop is no toggle to announce
  (`VisionManagerTests` ▸ `clearIsSilent`).
