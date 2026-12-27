---
paths:
  - "Sources/KiwiDeskCore/Borders/Pocket*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Pocket*.swift"
---

# Borders: the pocket plate

Part of [borders.md](borders.md), which holds the
family's shared rules and its index.

## The pocket rides the bar pass (#2678)

**Sync the pocket only through `updatePocketPlate()`, inside
`updateBars()` with the pass's pinned slots, Auto mark centres and
stand-down, ahead of `syncShelves`**, so each shelf mounts this
pass's pocket; a path that changes what it shows without a bar pass
calls it, as an emptied pocket does, and a path that changes whether
it STANDS — a drag starting or ending, a play's hold — calls
`updateBars()`, since the bar pass refreshes what places it: the
slot, the strip it stands inside and the stand-down. **Whether it
shows is the one `pocketStands`** — `pocketRests` (its Show is not
Hidden, #2978), a drag, a play, or on one screen its list, open or
being opened by `pocket.toggle_list` (#2974, `PocketListKeyTests` ▸
`oneScreenStands`) — a drag counting only through the one
`pocketDragShows`, which `kiwishelf.pocket_drag_reveal` gates, and a
handle's approach standing down during a drag it holds back
(`pocketDragHeldDown`) (#3522, `PocketDragRevealTests`,
`PocketApproachTests` ▸ `dragHoldsTheApproachDown`); no reader
turns `pocketPlate.dragging`, which also tells the revealer a
window moves, into a standing pocket beside them, which is
review's — while the shelf's plan states the pocket by
`pocketRests` alone, so a drag, a play or the list moves no bar (#2793,
`PocketShelfWiringTests` ▸ `dragStandsThePocket`,
`PocketListKeyTests` ▸ `oneWindowStandsAndCloses`); it waits out a
Desktop switch's read, which holds that pass
(`PocketListKeyTests` ▸ `waitsForTheSwitchFold`). **A verb that
draws for itself and moves no window returns ahead of the setters'
trailer in `layoutCommand`'s dispatch**, as `toggle_reveal` does,
since a forced pass there re-lays the Space on a press (`PocketListKeyTests` ▸ `runsNoPass`). **Where it is is the one
`pocketPlace(on:)`, which the drawing and `pocketLanding(on:)` both
read** (`PocketPlaceTests` ▸ `landingIsTheDrawing`): its slot on a
bar edge while it rests, read off `ShelfArrangement.arrange(…pocket:)`;
under Hidden just inside that edge's bar strip at Position, a
drawn one or an Auto bar's while it hides (`pocketStrip`), opening
no slot (#2793, `PocketInsideTests`); else the whole mark
(`pocketMarkFrame(on:)`) under Hidden, which draws no handle, or
where `TilingSettings.pocketRest` says `.mark` (#2784); else its
handle risen — on an Auto edge in its slot band, as the resting
arrangement places it (`ShelfMarkPlacement.pocketBand`,
`ShelfHandleStripTests` ▸ `pocketStandsOnTheSlot`), else at
Position — never a frame of its own beside them. A bar's reveal or
retract leaves that place alone, the handle and a risen pocket
included (#3432, `PocketHandleBesideRevealTests`). The Hidden
pocket slides out of its edge
(`BarMotion.playPocketEntrance`) and its panel orders out only at
the slide back's landing, through the overlay's `afterLeave`, a
return before it keeping the panel; every order-out drops its hover
through the one `orderOut(_:on:)` (`PocketPlaceTests` ▸
`leaveLandsOrReturns`). On a bar edge while it rests it is a shelf
section, its rules [bars-pocket.md](bars-pocket.md)'s.
**A handle rises through the revealer's one approach, never a delay
or push rule of its own** (#3368): `filePocketApproaches` files it
as the pocket's `ShelfRevealer.Key` through `Target.along`, the
approach across its band alone, and the panel hands it the moves
over itself through `onMove` (`PocketApproachTests` ▸
`viewIsWired`); what the pocket key shares with the bars and what
it does not is [bars-handles.md](bars-handles.md)'s. Whether it stands risen is the
one derivation in `pocketPlateSpecs`, and its rise before then is
the approach's fill read as a timeline through the one
`PocketRiseTimeline` — waited, scrubbed, hurried on the tab from
where it stands, and sunk back on a leave through
`BarMotion.playPocketScrub` and `playPocketSink`, never a clock the
view reads. Where the one `BarMotion.pocketScrubs` stands the rise
down, the same fill runs on the tab's core instead, through the one
`BarMotion.playHandleFill`, which Reduce Motion keeps and which
steps to full under Off or the Reveal off (#3471),
the pocket holding its resting room (#3368 amended;
`PocketApproachTests` ▸ `reducedFillsTheTab`,
`PocketRiseTimelineTests`). A sink keeps the risen room until its
landing, through the overlay's `afterLeave`, whatever shows meanwhile
(`PocketApproachTests` ▸ `leaveSinks`); that room takes the
pocket's clicks as the risen pocket does (owner, 2026-11-16), and
while the rise runs only the pointer on the tab lights it (`PocketApproachTests` ▸
`riseLightsOnlyTheTab`). Its hover lifts nothing: the tab goes to
the fill ink in place, through the one
`PocketHandleView.tabCore` (#3366, `PocketApproachTests` ▸
`hoverLightsInPlace`, `ShelfHandleDrawTests` ▸ `tabBrightens`),
and while the pocket holds something it rests there too (#3384,
`ShelfHandleDrawTests` ▸ `tabBrightens`); an empty pocket fades its
kiwis alone through `paintFade`, the whole mark its panel
(`PocketApproachTests` ▸ `kiwisFade`, `wholeMarkFades`); the tab
rests full from what the pocket holds (`PocketHandleView.holds`),
never from its light. **Every rise transition starts from where the
pocket is drawn and runs the distance left times its pace, through
`PocketRiseTimeline.progress(shown:start:)`**, the pace the spec's
`riseFast` names; the revealer's clock decides only WHEN it opens,
and `risen` arriving runs the damped spring from where it is drawn,
so the two may part without a jump. A risen pocket going to rest
sinks; whether a handle was up is read from the spec it last wore
(`PocketPlateOverlay.before`), never the view's own state; and the
view's `sink` token is the one owner of a sink, its landing ending
only its own (#3383, `PocketRiseSequenceTests`).
**What it counts and shows for is the one
`pocketPlateWindows`**, never `pocketedWindows` beside it: the
general list, then while it rests the apps' own pocket
windows, built from `generalPocket` and `keyedPocket` and never a
filter beside them (#2923). **What it lists is the one
`pocketListWindows`**, the same under Hidden too, where a key
can open it (#2974,
`PocketListKeyTests` ▸ `oneWindowListsKeyed`). A reader that means the
general list alone takes `generalPocket`. Its list is the bars' click-held peek, its panel
answering `shelfBeyondBars` (`PocketPlateTests`); the peek and its
VoiceOver menu set the keyed windows last, under the Pocket Keys
header, through `BarPeekSource.keysPocketWindows`
(`PocketListKeyedTests`). **VoiceOver's press on the plate opens
that menu, never the peek**, which is hidden from accessibility:
the plate's `onPress` takes the peek's one `openMenu` door, never
the click's list (#2936, `PocketPlateVoiceOverTests`) — save an
empty pocket, whose press and click both grow the empty state,
a peek body that speaks (#2941, `PocketEmptyPlateTests`). A
key-opened list speaks too, since no menu twins it: its `keyed`
anchor lifts the first window row (#2974, `PocketListKeyboardTests` ▸
`keyLiftsTheFirstRow`) and gives each row a button
(`PocketListSpeechTests` ▸ `rowsSpeak`).
**An empty pocket's content is `pocketEmptyState`, read when the
peek shows**: each chord through the one `pocketVerbChord` hook,
never `menuChord`, a line only while its key is bound, and `pocket`'s
line worded on the one `pocketPutBackNext` its verb steps by
(`PocketEmptyPeekTests`). **As a drop
target it acts through `pocket` naming the window and lights on the
one `pocketNamedRefusal`**, the bar menus' Pocket Window door, so
the light and the drop never disagree, and it takes a drop only where it is lit — a refused
window drops as it would anywhere else, told why. It shows for a
move alone, latched off once the gesture reads as a resize, ranks
after the Space Bar at move and drop alike, takes a drop only once
the pointer has been off it, so a drag that starts on its spot
never pockets its window (#2793, `PocketDropTests` ▸
`startOnThePocketArmsLater`), and every way a gesture
ends — a drop, a bar relocate, a cancel — goes through
`finishPocketGesture` (`PocketDropTests`).
