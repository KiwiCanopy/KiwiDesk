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
  - "Sources/KiwiDesk/CLIPreview*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+NewScreenPicture*.swift"
---

# GUI: previews, schematics and thumbnails

Part of [gui.md](gui.md), which holds the
family's shared rules and its index. Where a picture
of something other than the draft goes is
[gui-presentations.md](gui-presentations.md)'s.

- **The live preview leads** its editor. The detail panel and
  its floating card retired with nothing in their place (#4152 ▸
  Ruling 5, 2b), so a page that shows a picture puts one of at
  most 96 pt at the head of its card. Draw none larger, save
  Layout Defaults' live preview, and keep that one inside its fold
  (owner, 2026-12-25; `LayoutPreviewFoldTests`). Mount a picture in
  the page's own column, never in a second one beside it.
- **A preview a section's selection steers reads that selection
  on `nav`, and machine state at the preview, once per render** —
  never from an environment the section applies, which a view
  outside the section's subtree cannot see: one preview
  drew every layer at once for as long as it shipped, unable to
  see `\.keybindingLayerName` (#1127). Give the
  selection one coalesced reading on `SettingsNavigation` and
  have every reader take it — a reader spelling the landing
  itself is how the `layoutModeTab` pair came to answer two
  different defaults. Which answer a value takes is decided by
  what it IS: a selection is navigation state and parks on `nav`;
  a live preference read would go stale parked there, so it is
  taken fresh (#798 — the second instance, where the environment
  would have answered the EMPTY default and narrated a dormant
  chord as dead). A per-render read is not the N+1 #1105 bans:
  that rule forbids one read per ROW, and a preview is one
  surface. `ShortcutsLayerPickTests` guards the layer's one
  reading; a further preview taking a section-owned value adds
  its own use sites there, and a guard of its live read.
- **A preview that claims to show engine behavior asks the
  engine.** Never re-implement a rule the engine owns beside the
  drawing of it — call it, and where the shape does not fit, wrap
  the call once (`SchematicPlacement.splice` over
  `Space.insert(_:placement:)`). A copy is right the day it is
  written and drifts the day the rule moves, and a preview that
  drifts is worse than no preview: it teaches the user something
  the app does not do. It also has to survive whatever the
  preview's own controls can reach — the five schematics' copies
  of the placement rule were constants until a window-count
  slider made them arithmetic across 2…12, and two arms of one of
  them then marked the wrong window as focused (#702).
  `LayoutSchematicPlacementTests` holds each schematic to what
  its frame promises (Scrolling's in
  `LayoutSchematicScrollingTests`) and
  `LayoutSchematicPlacementScanTests` reds on the next copy.
  **Where a frame sorts the array into ZONES, guard the
  membership and not only the sizes**: Stack's two zone reads
  could be swapped end for end with the sizes still adding up
  and the whole suite green (#707), so the partition is asserted
  against `StackLayout.partition` — the boundary rule itself —
  in `LayoutSchematicZoneTests`, which also holds #313's mirror
  to `StackLayout.mirrorsMasterZone`.
  Check *which* engine owns the rule before calling one: track
  spawn is `Space.insertIntoTrack`'s, not
  `Space.insert(_:placement:)`'s, and the two agree on position
  only because `LayoutSchematicTrackEngineTests` now requires it.
  Where a preview models part of an engine's rule, say which part
  and file the rest (#708 for the unmodelled spill).
- **A schematic draws ONE frame, and a fact about motion goes in
  the caption.** Never add a second mini-screen, an arrow between
  panes, or a sub-caption under one: a pair denotes two *states*
  and leaves the tween to the reader, so it buys no motion while
  costing double the width in a strip built for comparison — the
  argument is in `docs/design-decisions.md`, and
  `LayoutSchematicScaleTests` reds on the retired vocabulary
  coming back. Two obligations follow from putting the fact in
  words instead:
  - **The caption switches with the control that changes it.**
    One string spanning a picker's options states the odd
    option's fact under all of them, so every option that does
    not have that fact carries a sentence about one that does,
    and VoiceOver asserts it over a frame that was never drawn
    (`LayoutSchematicCaptionTests`). Where the odd option's
    frame is another option's to the pixel, the words are the
    only thing that can tell them apart at all.
  - **A caption may not point at a mark the frame does not
    draw.** A finite canvas crops a row long before the row
    ends, so a clause naming the insertion `+` is conditional on
    the `+` being on the frame (`drawsInsertionMark`, held to
    the drawing by `LayoutSchematicCaptionTests`) — and that
    condition owes the SCALE as well as the row, since a
    thumbnail whose monitor fills its canvas has no margin for
    the neighbouring slot to reach into. A clause about what
    the screen EDGE cuts takes a stricter shape (#1382), since
    it is geometric where the `+` is index arithmetic: derived
    from the drawn geometry (`cutsWindow`) at the length the
    strip LAID OUT AT — the tile speaks the same label, and a
    length no scale draws over-claimed a cut there — with the
    words held to the predicate at every length and the
    predicate to the drawing by
    `LayoutSchematicCenterCaptionTests`.
- **A thumbnail that is READ may play its layout once; one that
  is COMPARED stays at rest** (#1750). Only a host in
  `LayoutStoryWiringTests`' `hosts` map mounts
  `LayoutStoryThumbnail`, and a new host joins that map with its
  reason — the Layouts chooser and its live preview stay off
  it, since they restage as feedback on a changing draft. A
  story's phase and pace reach a schematic from the player
  alone: no other `LayoutSchematicView(` call
  is handed `motion:` (`LayoutStoryWiringTests` ▸
  `motionComesFromThePlayer`), nothing else writes
  `\.schematicRestage` or the story flag `\.schematicTellsStory`
  (`LayoutStoryWiringTests` ▸ `restageComesFromThePlayer`), and
  nothing else draws `LayoutStoryCanvas`, which clips at its
  screen edge (`LayoutStoryWiringTests` ▸
  `canvasComesFromThePlayer`). A story is started only by its
  appearance or a host's replay — the player must never
  schedule its own next run, which is review's, since no scan
  sees a loop — and under Reduce Motion it stays on the rest
  frame, its guard ahead of the jump to the start
  (`LayoutStoryWiringTests` ▸ `reduceMotionStaysAtRest`). Its
  resting count comes from the one
  `LayoutStory.restingWindows(for:settings:)`, which the player
  reads itself so two hosts cannot tell different stories
  (`LayoutStoryTests` ▸ `restingCounts`, `playerTakesTheCount`),
  and which never rests on a pile
  (`LayoutStoryArrangementTests` ▸ `restsWithinWhatFits`). A
  tiling story's frames are `LayoutEngine`'s over windows
  arriving through the Space's own insert
  (`LayoutStoryArrangement`), identities stable across an
  arrival (`LayoutStoryArrangementTests` ▸ `identitiesAreStable`).
  `docs/design-decisions.md` ▸ *A thumbnail that is read rather
  than compared* carries why.
- **A gesture picture is not a schematic.** A Mouse & Trackpad
  entry teaches a gesture rather than a rest
  state, so its picture may move while hovered, and never by
  itself: no play on appear, on a click or on a landing (owner,
  #3281). Otherwise it
  rests on its key frame, and always under Reduce Motion, never a
  bundled clip, with the gate named per call
  (`ReduceMotionGateTests`). `GestureAutoplayWiringTests` holds
  hover as the only trigger. An entry's sentence, picture,
  surface and pace live once, on `GestureItem`
  (`MouseTrackpadPageTests` ▸ `entriesAreTheItems`). Whether it
  actually moves is a device check, since no headless suite sees
  an animation run (#1726; `docs/design-decisions.md` ▸ Shortcuts
  carries why).
- **A thumbnail drops a fact it has no room to render — by not
  drawing it, never by shrinking the frame around it**, and by
  skipping the drawing rather than leaving it to the frame's
  clip, which does not crop where a reader assumes
  (`SchematicCanvas.screen` states the mechanism). Scrolling's
  off-screen ghosts are the worked case, drawn at `.panel` and
  left undrawn at `.tile`; the argument for the trade lives on
  `SchematicScale`, whose doc comment says what a thumbnail is
  *for*, and `LayoutSchematicScaleTests` holds both halves.
- **Ask where a window is, or what a pointer is over, of the
  overview's Space `atRest`**, never of the room it makes for a held
  window, where that window is drawn a second time (#4528,
  `SpaceOverviewCarryRoomTests`). Every way out of a hold ends the
  preview: a drop, Esc, another selection, a search and the close
  (`SpaceOverviewHoldTests` ▸ `ends`).
