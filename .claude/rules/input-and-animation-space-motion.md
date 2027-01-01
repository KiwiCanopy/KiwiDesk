---
paths:
  - "Sources/KiwiDeskCore/Animation/SpaceSlide*.swift"
  - "Sources/KiwiDeskCore/Animation/BriefPocket*.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSlide*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceTransition*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+BriefPocket*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/SpaceSwitchCue*.swift"
  - "Sources/KiwiDeskCore/Config/SpaceTransition*.swift"
---

# Animation: drawn Space and pocket motion

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

- **A Space switch's motion is DRAWN, and each window still
  moves once (#1956, #2524).** The plate slide is a picture over
  the windows, never an animation of them: keep the switch's pass
  the instant one, since re-animating window frames on a switch,
  or adding a write per window, re-opens the corner slide's
  per-frame AX cost (`SpaceSlideSwitchTests` ▸
  `slideCostsNoExtraWork`). Stage an incoming
  window's writes in `FrameApplier`'s hold through EVERY applier
  write path (`SpaceSlideSeamTests` ▸ `writePathsReachTheHold`)
  and release them from the app's own queue at the landing —
  KiwiDesk's own window, whose queue is main, excepted — once,
  inside one Enhanced UI hold (`FrameApplierHeldTests`); a play
  that ends early releases what it held, whichever activation
  overtook it — asked once at the head of every retile, never per
  activation door (`SpaceSlideSwitchTests` ▸
  `instantSwitchReleasesHolds`, `overtakenPlayEnds`), the one
  ruled exception being `spaceSwitchRetile`'s own
  `endSpaceSlide()`: a navigation that stands the slide down cuts
  a running one. A frame write outside the applier drops every
  hold first, or a landing undoes it — the quit gather is the
  instance (`SpaceSlideSeamTests` ▸ `gatherDropsTheHolds`).
  Move KiwiDesk's own window through AppKit inside the caller's
  turn, never on a later main-queue turn
  (`FrameApplierOwnWindowTests`). Never move the overlay's
  panel during a play: what moves is a layer timed from the
  press, through `BarMotion`'s censused members
  (`BarMotionSeamTests`); the never-moved half is
  review's, since no fixture orders a panel in. On a split screen
  the slide is its target's area's (#3517 ruling 8): the Space it
  leaves is the one that area shows, its page is
  `slidePage`'s, its axis that area's Space Bar edge, and a press in
  another area drops the play (`AreaSpaceSlideTests`,
  `SpaceSlideBurstTests` ▸ `otherAreaDrops`). And play only
  for navigation that passes a `SpaceSlideIntent`, read before
  the switch activates (`SpaceSlideSwitchTests` ▸
  `onlyNavigationPlays` holds the display follow; boot, wake and
  a restore pass none through `spaceSwitchRetile`'s nil default,
  which review holds). A switch a Space STEP made hands its step
  to the intent (`switchSpace(to:warp:step:)`), and the slide
  reads its direction through `SpaceSlideIntent.direction` alone,
  so a wrap slides in the key's direction (#2592,
  `SpaceWrapWiringTests` ▸ `stepReachesTheSlide`, `SpaceWrapTests`
  ▸ `slideFollowsTheKey`); a new step-made door that omits the
  step slides a wrap backward, which the nil default compiles.
  The Space cue (#2143) rides the same
  intent: `spaceSwitchRetile` is its one payer, where no slide
  ran, and the slide and the cue ask the one
  `drawnSpaceTransition(for:)` — the one Core reader of the stored
  `space.transition` and `space.scroll_transition`, picked by the
  intent's `scrolled` (#2971) — so a stand-down or a second reader
  added beside it leaves a switch with neither, or with both
  (`SpaceCueSeamTests`). `stepSpace` takes `scrolled` as a required
  argument and only the gesture may pass `true`, never a scope bit
  like `fromSpaceBar`, which catches inline Lua; below `stepSpace` it
  defaults `false`, so a new gesture door calling `switchSpace` itself
  owes it or reads the keys' pick
  (`SpaceWrapWiringTests` ▸ `scrolledReachesTheIntent`). Slide under
  Reduce Motion reading as Show the Space is stated once, in `SpaceTransition.drawn(reduceMotion:)`,
  which that reader and the Settings rows ask, never a copy of
  its branch beside either. The one ruled stand-down inside the
  payer is a switch the Space Bar picked (#2591): every bar door
  that can switch opens the one `fromSpaceBar` scope beside its
  `withUserMotion`, and only `paySpaceCue` reads the bit, so such
  a pick slides on Slide and draws nothing on Show or under Reduce
  Motion (`SpaceCueSeamTests` ▸ `barDoorsOpenTheScope`). A live read the slide adds is pinned
  inert in both `makeTestCore` twins (`SpaceSlideSeamTests` ▸
  `bothTwinsPinTheReads`). The product ruling is
  `docs/design-decisions.md` ▸ *A Space switch slides, shows the
  Space, or neither*.
- **A new input of a slide's page joins `Page.Drawing`**, which
  `replacePage` compares and `pageView` draws from: in a burst the page
  the last press brought in is the one the next press leaves, and an
  input left out keeps a page that no longer matches its windows
  (`SpaceSlidePageReuseTests`).
- **A screen-sized panel is on screen only while it draws
  (#3944).** Order it in as its play starts and out as the play
  ends, through the overlay's `present` and `dismiss`: macOS's
  window-sharing picker picks an empty panel left over the windows
  instead of the window below it (`SpaceSlideBurstTests` and
  `BriefPocketPanelGlassTests` ▸ `panelLeavesWithThePlay`; a new
  overlay's is review's). One that must stand takes the plate's
  child-window shape ([borders-vision.md](borders-vision.md)). A ring is window-sized and goes dormant
  instead, which is [borders-ring-panel.md](borders-ring-panel.md)'s.
- **Pocketing's motion is DRAWN too, and its window moves once
  (#2680).** `BriefPocketOverlay` draws the brief pocket and the
  app-icon plate that flies to it over the windows; the window
  parks in the pass that pockets it,
  and a take-out's one write waits in `FrameApplier`'s hold until
  the plate lands (`BriefPocketTests` ▸ `pocketingPlays`,
  `takeOutPlaysAndHolds`), and its ring waits with it through the
  state-change hold. Never bring back a slide of the real window to
  its park. When a pocket press raises is the timeline's
  `handOff`, and its obligations are
  [state-and-layout-pocket.md](state-and-layout-pocket.md)'s (#2703, #2845).
  **A panel whose plate wears the Fill on glass under *Tint
  KiwiHub and plates* is an `ActiveGlassPanel`, its
  `wearsActiveLook` set from that tint on every play, and never
  from a Fill worn over the material** — the slide's and the
  flying plate's alike, never a plain `NSPanel`, which draws the plate without the
  key-window rim (#2569, `SpaceSlidePlateAppearanceTests`,
  `BriefPocketPanelGlassTests`, `FrostPlateTests`; a plate's
  material where no glass draws is `FrostPlate.make`'s, which is
  [bars-glass-tint.md](bars-glass-tint.md)'s; the mechanism is
  [os-private-apis.md](os-private-apis.md)'s). The switch follows
  the plate: glass added to anything else in that panel argues its
  own look.
  Its Reduce Motion read is pinned on in both `makeTestCore` twins
  (`SpaceSlideSeamTests` ▸ `bothTwinsPinTheReads`), so no other
  suite plays; a suite that unpins it pins the panel and frame
  clock itself, as `BriefPocketTests` does.
