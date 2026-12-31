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
---

# GUI: responsive width and the keyboard path

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## Responsive width (#678 turn 17a, #4152)

The window is the user's to make narrow — tiled like any other
window (#678 item 18: `SettingsWindowController` stamps
`OwnWindowTiling.identifier` and
`OwnWindowTilingSeamTests`' map is the one copy of who may;
the engine-side obligation this creates — own windows
discriminate per window, and a new one is chrome by default —
is in [input-and-animation-pointer.md](input-and-animation-pointer.md), which
owns the `Events/` lane that enforces it), floatable if they
say so, and hand-draggable either way. A page lays out at
whatever column it is handed, and the window's width decides only
whether the sidebar draws as its rail; what may give way inside a
page is the *Nothing sheds by width* bullet's. "Controls never" is
17a's half that still stands. The argument is in
`docs/design-decisions.md` ▸ *Narrow windows drop the preview
before they drop a control* (amended) and ▸ *One page column,
capped at 720 pt*; the obligations that fall on a change here:

- **`SettingsShellWidth` is the one derivation.** The window's
  minimums, the rail breakpoint, the sidebar's and the rail's
  spans and the page column are its; the shell reads the window's
  width once, for the rail (`SettingsShellSurfacingTests` needles the
  read). A site comparing a width of its own, or a second literal
  of one of those numbers, is the drift the type exists to end —
  a stray copy of the minimum is how a window comes to resize
  below what its layout was checked at. A value derived from
  another is computed from it, never restated
  (`SettingsShellWidthTests`).
- **Nothing sheds by width** (#4152 ▸ 2b, widths). Add no width
  environment or band, and no new reflow of a row, caption, search
  field or container, without a ruling. A card a ruling lets give way
  decides once for all its rows, and never from the window's width:
  the Spaces rows (#4152 ▸ lane 8, `SpaceRowFitTests` ▸ `theOrder`,
  `SpaceRowFitTests` ▸ `pageFits`), the App Rules cards (#4152 ▸
  lane 8, `AppRuleRowFitTests` ▸ `countedCoversTheDrawn`) and the
  gesture cards
  ([gui-shortcuts.md](gui-shortcuts.md), `GestureRowFitTests` ▸
  `seededCardsFit`). A row whose control cannot share
  a line with the label column stacks by its own choice,
  `SettingsRowShape`'s `alwaysStacks`, at every width. A strip
  of choices has its own row ([gui-strips.md](gui-strips.md)).
- **A fit check measures at `SettingsShellWidth.narrowestColumn`**,
  and at `SettingsTheme.contentMaxWidth` where
  the widest column matters too — never at a window width or a
  literal (`HeaderProfileNameFitTests`, `MaximizeColumnFitTests` and,
  for a row of worded segments, `ChoiceStripFitTests`).
  `EveryPageFitsTests` ▸ `pagesFit` walks every page with its drawers
  open: a new page joins its `models()`, and a page's controls never
  raise `SettingsShellWidth.minimum`. A segment, a label or a control
  added to a row owes that check in every catalog, since nothing
  narrower than its widest locale may set the page's width.
- **The header gives way in its ruled order, in one ladder**
  (#4152 ▸ 2b, the page header): the summary wraps (its shout
  beside the line, then under it, is that rung), the profile
  name shortens to `SettingsHeaderBar.nameFloor`, the chip drops
  under the summary, the title steps down a size, and last the
  title truncates with its whole text in the tooltip. The ladder
  is the one `ViewThatFits` in `SettingsHeaderBar+Fit.swift`; a
  new header element takes a rung there, never a width test of
  its own. `SettingsShellHeader` alone draws the ground and the
  Simple | Advanced switch; a title block is handed its root,
  never reads it, and keeps the switch's room in its rungs
  through `SettingsRootSwitch.Room` (`SettingsShellLayersTests`).
  The switch never moves and the chip
  never loses its name (`SettingsShellSurfacingTests` needles the rungs;
  `HeaderProfileNameFitTests`).
- **A page's scroll view holds one `SettingsPageColumn`.** It
  carries the page's side room and the pill's, and numbers each
  item it is handed as one step of the root's arrival (#4152 ▸
  Ruling 7). Pass the items as direct children: a stack wrapped
  round them arrives as one block. What is fixed above the scroll
  view takes `.arrivalStep(0)`, with the title block; review
  catches one without it, drawn at once over the root still
  leaving. A step never holds another, so a page moving onto the
  column drops a step it took whole. Scope an arrival's animation
  to what it moves (`.animation(_:body:)`): over the whole item it
  reaches a picker's first layout. Inside that scope move with
  `rootLift`, since a bare `.offset` jumps there, and fade with
  `rootFade`, since a bare `.opacity` fades each layer on its own.
  Simple alone takes the bare `ArrivalColumn`, for its own side
  room.
- **The save pill is one floating `SettingsFooter`, at every
  width.** It overlays the page and reserves no layout space;
  a page's `SettingsPageColumn` ends with the pill's room, so its
  last row scrolls clear of the pill. It gives way through
  `SavePillLayout` and `SavePillFit` alone, one set of views at every
  width: never `ViewThatFits`, whose rungs would close the count's open
  popover (`SavePillFitTests`). A new or longer button owes
  `SavePillFitTests` ▸ `buttonsFit`. A second, docked container is the
  17a form #4152 retired, and two views describing one draft are two
  places for them to disagree (`SettingsShellSurfacingTests` needles the
  overlay and the `hasWork` gate).
- **A gesture that moves a live preview owns no build of it.**
  The `@GestureState` goes in a view that takes the preview as
  an already-built child, never in one whose body constructs it:
  a gesture update invalidates its declaring view every frame,
  and a body that diffs the draft and redraws a schematic then
  does both per frame. The symptom is stutter under the pointer,
  which no suite can see. The retired floating preview card
  kept its gesture in `MovableCard` for that reason, and the
  residue that survived even that shape is #813.
- **Two controls in one strip are two accessibility elements.**
  A label on the row that CONTAINS a button either renames it,
  swallows it or is dropped, and all three are invisible to
  every locale guard — both keys are present, both render
  somewhere. Name each control on itself, never on their shared
  container; the retired preview card's grip and its × were the
  case.
- **The row axis has one application site.**
  `SettingsRowShape` is where a label meets its control; a row
  framing `settingsLabelColumn` itself drifts from the shared
  axis invisibly in review and in every other guard
  (`SettingsRowShapeTests`' `allowed` map is the one copy of who
  may). It swaps `AnyLayout`, never an `if`, so the two
  arrangements draw the same two children. What the scan
  watches is a label FRAMED to a settings column, every
  spelling of it — a row laying its label out some
  third way (a `Grid`, a `Spacer`) is review's to catch, and a
  new column constant joins the needle list with its own site.
  One such spelling was already loose when the list was first
  written.

## The keyboard path (#678 turn 20a)

"Accessible with VoiceOver" and "usable without a mouse" are two
claims, and this tree has historically shipped the first while
believing it shipped both. The argument is in
`docs/design-decisions.md` ▸ usable without a mouse is a second
claim; the obligations a change here takes on:

- **A `.contextMenu` is right-click and nothing else**, macOS
  having no default key that opens a focused control's
  contextual menu. So a row offering one routes it through the
  ONE composition seam — `rowActions(id:_:)`
  (`ContextShortcut.swift`) — which takes the builder ONCE and
  applies right-click, VoiceOver's named actions and the
  focus-gated keyboard chord itself; a bare channel spelled
  beside the seam is how a crossed pairing or a stale mirror
  ships, and `KeyboardActionParityTests` bans it outside the
  seam file while pinning the seam's own composition (the one
  builder, the chord, the focus gate). Read the focused row only
  in the seam's empty `RowFocusReader`, never in a view that draws
  the row: there a focus move re-runs every row, and floating
  Settings on Simple froze the app (macOS 27.3, 2026-12-24, #4256;
  `KeyboardActionParityTests` ▸ `onlyALeafReadsTheFocusedRow`). The
  chord, the hidden anchor mechanism and the focus-gating argument
  are `ContextShortcut.swift`'s doc's to own — the user-facing copy
  is `docs/user-guide.md` ▸ Using Settings from the Keyboard,
  and the ruling behind the shape (a key on the focused row,
  after a visible `⋯` was rejected twice and a whole-chip
  `Menu` ate the drag) is `docs/design-decisions.md` ▸ the row
  menu's keyboard route. Two obligations ride along: a row
  joining the family must be able to HOLD focus (the
  assignment chip needed `.focusable()` — an `HStack` has no
  Tab stop of its own), and the chord's landing is a device
  fact — eye-confirm with keyboard navigation ON; the guard
  proves wiring, never behavior.
- **A control whose label is a sibling `Text` has no name.**
  VoiceOver derives a name from the label a control OWNS;
  a `Text` beside it in an `HStack` names nothing, and the
  control announces a bare value — a percentage, for the window
  count sliders. Name the control and hide the decorative twin,
  rather than leaving one value spoken as three elements.
  Name a `.combine` row on the combined element, never on a child:
  a labelled control beside a labelled sibling lost its own label
  on the device, and a source scan sees both (#4166,
  `KiwiHubSideRowNameTests` reads the drawn nodes).
  **And a control that is NAMED is VALUED in the same change
  (#812):** `.accessibilityLabel` replaces what SwiftUI derived,
  which for a `Picker` or `Menu` is the selection, so the label
  that names it is the modifier that silences its choice —
  `AnnouncedValueTests` scans every labelled `Picker`/`Menu`
  chain for the value beside it, against an exact census of who
  is labelled. A `.menu` picker under `labelsHidden` keeps no
  AX title (the dated observation is the design decision cited
  below), so `DropdownRow` takes the selected option's title
  from its site as a required argument
  (`AnnouncedValuePinTests`), an on/off control taking
  `ToggleRow` instead (#2032, `ToggleRowShapeTests`);
  `SettingsSlider` takes
  `label` and `spokenValue` as required arguments and re-earns
  the Tab stop and arrow keys a custom-drawn view has no claim
  to; `SettingsRowLabel`'s text is drawn, not spoken, since every
  control in the shape names itself. The argument is
  `docs/design-decisions.md` ▸ a name replaces the announcement.
- **A picture speaks as ONE description, read from the
  drawing's own predicates.** A schematic's `axLabel` is one element
  whose label is the picture's meaning, never an element per
  mark and never a caption read beside it a second time; the
  spoken form consumes the same predicates the marks do, so it
  cannot disagree with them.
- **A title component carries `.isHeader`.** A reader who
  cannot glance moves card to card by the headings rotor, so a
  new section, group, panel or area title joins the ones that
  declare it (`AnnouncedValueTests` counts them per site); nothing
  headless proves the rotor lists it — verify on device.
- **A dim is not a sentence.** A greyed row that announces only
  "dimmed" is a dead end: the dimming says an answer exists and
  withholds it. **Which channel carries the reason is derived,
  not chosen** (#815): `GateReasonPlacement` reads the census —
  a block gate keeps its `?` anchor, a row whose cause is in its
  own container needs nothing, save on Bars & Pocket, where it
  takes a `NeedsCaption` under the grey's own condition
  (`BarsNeedsTests`), a row gated from another
  destination owes a LIVE pointer naming that destination, and
  only what falls through all three draws the reason INLINE,
  outside the dimmed subtree, the way `LoginItemCard`
  already does. What SHAPE the remote
  pointer takes follows from the block: a `?` where there is a
  live label above the dimmed rows to hang one on (Colors &
  glass), a `CrossReferenceRow` under them where there is not
  (the per-space override editor, #841) — either way it must be
  reachable while the rows it explains are inert, so it is drawn
  outside the `GreyOut`, and hover text alone never discharges
  it. **A row whose gate's owners span destinations takes its
  channel per REASON**, from the owners that reason names
  (`SpacesGates.InertReason.isRemote`), since the per-key
  `channel` answers one arm only (#3123, `SpacesGateTests` ▸
  `reasonsAgreeWithTheCensus`). So do NOT caption every greyed
  row — a `GreyOut` inside a `ForEach` stamps its sentence under
  every child, and several of these greys are ordinary states.
  `GateReasonPlacementTests` holds the derivation against the
  sites that draw one and reds when the per-space editor's
  pointer falls back to hover text; `GreyOutAnchorTests` counts
  the `?` anchors, exactly, so losing one is a conscious edit.
  **A hint is not a proven substitute**: an
  `.accessibilityHint` on `GreyOut` was written and backed out
  because that modifier wraps whole blocks, so whether it
  reaches the controls inside — and whether its empty value
  displaces a hint a descendant sets for itself, as
  `ColorField`'s swatches do — could not be observed headlessly.
  `GreyOut`'s docstring carries the two failure modes; re-adding
  it needs an Accessibility Inspector session recorded first.
- **A destination has to be able to HOLD focus, which is not
  what "always drawn" means.** macOS gates keyboard focus for
  everything except text fields and lists behind System
  Settings ▸ Keyboard ▸ Keyboard navigation, which no app may
  set for the user and which was OFF by default as observed on
  macOS 26.6.1, 2026-08-11 — check it again rather than trusting
  this sentence, the default having moved across releases before. So a pop-up
  menu, a checkbox or a button accepts a `@FocusState`
  assignment only on a machine that has turned it on; where it
  has not, the assignment lands nowhere and focus falls to the
  window's first text field — the search field at the top,
  which is the "focus goes to the top" outcome the rule below
  exists to prevent, arriving by a different road. Deleting a
  space shipped exactly that way: the destination was correct,
  always drawn, needled, and reachable by nobody on a default
  Mac (owner eye-confirm, 2026-08-11).
  **Verify a focus destination with keyboard navigation ON, and
  read a green needle as saying only that a destination was
  named.** Nothing headless separates drawn from focusable, and
  `docs/user-guide.md` ▸ Using Settings from the Keyboard is
  where the user is told which setting this all presumes.
- **Every shape change states a focus destination**, and the
  destination must be a control that is always DRAWN. Binding a
  return to a conditionally offered affordance sends focus to a value no
  view claims, which lands at the top of the list — the exact
  behaviour the rule exists to prevent, and invisible to a
  source-needle guard, which is why the wirings in
  `KeyboardActionParityTests` are keyed on their use sites.
  The shell states one itself: a navigation focuses the
  CONTENT PANE, and a page is always shown, so there is no
  return to restore (`KeyboardActionParityTests` ▸
  `shellStatesItsFocusDestinations`) — save the sidebar's
  arrows, whose destination is the sidebar itself
  ([gui-shell.md](gui-shell.md) ▸ The shell); a sub-view the shell
  cannot see states its own, and a deletion
  reads its
  neighbour through the one `DeletionFocus.neighbour` rule
  (#816, PR #842) — BEFORE the mutation, or it names whichever
  row slid into the gap (`DeletionFocusRoutingTests` ▸
  `noPrivateCopy` bans a pasted copy, #3059). Naming a
  destination is a different
  claim from focus arriving there, and on a machine without
  keyboard navigation the two outcomes look identical.
- **A shell statement hangs on the view that OUTLIVES the
  transition, never on the one the transition builds** (#996).
  `onChange` does not fire on a view's first appearance, so a
  raise hung on the pane it focuses states nothing on the one
  navigation that creates that pane — #998's defect at the
  opposite polarity. That is why the arrival raise sits on
  `structuredShell` rather than beside the `.focused` it drives,
  which reads like the tidier placement and is the broken one.
  `KeyboardActionParityTests+Shell` pins the raise to that chain,
  and by DEPTH rather than by order: pinned only by its
  neighbour, the closure and that neighbour moved together and
  the guard stayed green (`guard-prover`, 2026-09-01).
- **A navigation states a focus destination only when the
  PLATFORM would have moved focus** (#991). macOS moves focus for
  a key press and not for a click, so stating a destination on a
  mouse navigation draws a ring the platform would not have
  drawn. Fix it at the navigation, never at the ring:
  `.focusEffectDisabled()` answers the user's own Full Keyboard
  Access settings for them, which
  `docs/design-decisions.md` ▸ *a focus ring is the platform's*
  forbids. **Refuse a positive MOUSE event, never require a
  positive key event**: VoiceOver presses a control through
  `AXPress` with no `NSEvent` behind it, and `currentEvent` is
  the last event RETRIEVED rather than one cleared after
  dispatch — so a test that must see a key press states nothing
  for a screen-reader user, whose cursor follows focus onto a
  view the navigation just destroyed. The predicate fails toward
  stating a destination for that reason. A navigation's input source is
  read in ONE place (`FocusSource` below answers a container's
  refusal and a page's follow, never a navigation) — the
  `destination` write every navigation path already passes
  through — because the risk is not that a READER forgets the
  condition (there are two, and `SettingsInputSourceSeamTests`
  counts them) but that a navigation path added later never
  records it. Store it rather than re-reading at the statement:
  both statements run after the dispatching event is gone, so
  asking at the use site reads whatever event is current then,
  which is the bug rather than the fix. A caller may clear
  `navigationMovesFocus` right after `navigate(to:)`, for a
  destination that keeps focus where it is, and never sets it;
  `SettingsModel.browse(to:)` and the What's new trail are the
  two that do.
- **A click refusal on a focusable view says whether its focus
  can land on a descendant** (#1309). A
  container's `.focused($x)` reads "focus is WITHIN me", so a
  click into a `TextField` inside it turns the binding true
  exactly as the container's own ring would — and a refusal that
  cannot tell them apart clears the field the user aimed at,
  which shipped as a dead hex field and, before that, as a
  deleted one (#1279). The choice is the CALLER's and is stated
  at the call, never inferred: `ClickBornFocusTests` derives the
  population the way `ArrivalRingTests.clickRefusalCensus` does
  and reds on a focusable control that rules neither value. A
  leaf passes `false`, which keeps #991's ring reachable for it
  rather than merely likely.
- **A focusable container refuses a click through a
  `ClickRingRefusal` in it, never through an `onChange` on its own
  focus binding** (#4427, `ClickRingRefusalTests`). With focus on a
  control inside, that binding is already true, so a click that hands
  the container the focus changes nothing and its ring stays. A
  popover hands focus back about half a second after it closes (macOS
  27.3, 2026-12-28), when the current event no longer says a click
  opened it, so keep the refusal on `FocusSource`, which holds
  whether the pointer or Tab moved the user last. Call
  `FocusSource.shared.stated()` right before focusing such a container
  from code. `ClickBornFocusTests` ▸
  `everyConsumerStatesTheChoice` lets no other file answer for a
  container.
- **A page scrolls to its focused control through `FocusInView`
  alone** (#4429). SwiftUI's `ScrollView` does not follow keyboard
  focus on macOS (27.3, 2026-12-28), and neither content margins nor a
  safe area makes it. End a page's scroll content with
  `settingsPageBottom()`, which mounts it with the save pill's room
  (`SettingsPageBottomTests`, `FocusInViewTests`), and the focus
  section that lets Tab finish the page before it enters the pill. Give no
  `scrollTo` a clearance of its own; a reveal may still centre a row
  before it focuses it.
