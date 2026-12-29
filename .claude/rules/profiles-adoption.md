---
paths:
  - "Sources/KiwiDeskCore/Profiles/ProfileManager*.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfilePartitioning.swift"
  - "Sources/KiwiDeskCore/Profiles/ActiveProfile.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Profiles.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileSpaces.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileResolution.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopBindingFit.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+MonitorChange.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopBindings.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Desktops.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+SessionRatioWrite.swift"
---

# Profiles: whose arrangement is live

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## Whose arrangement is live (#1249)

The adoption state is the single authority for which
arrangement's partitioning the live Spaces represent: the saved
profile `ProfileManager.currentName` names, or the composed
Standard beside it, read together through
`KiwiCore.liveArrangement`, which the #1230 store files under
(#1829). **Give the store no field that answers the same
question** —
`ProfilePartitioning` carried one until #1249 (its own rule is
[state-and-layout-spaces.md](state-and-layout-spaces.md) ▸ "Never store which
Space a window holds PER DESKTOP"), and the pair shipped the same
defect three times in one lane: a mirror that has to be moved
beside a write was moved by two of three writes, then by none, and
each miss silently lost a profile's saved arrangement with nothing
to red. Nothing scans for a returning mirror, so it is refused
here rather than guarded.

The obligations below bind this directory:

- **File the outgoing arrangement before the name moves, and do
  it in one place.** An activating write goes through
  `KiwiCore.saveProfile`; `ProfileManager.save` makes its argument
  current, so a site that spells `profiles.save(` itself has
  already lost the name it needed.
- **An apply in flight names what it installs in one scope, never
  a mirror.** `DesktopMemory.installing` is set by the two apply
  doors alone, once their switch verdict is in, cleared on their
  exit, and read in `KiwiCore+SessionRatioWrite.swift` alone
  (`incomingArrangement` and the drop's switch check), so the apply's
  own pass draws the incoming arrangement's session sizes, and looks
  its wallpapers up in the incoming profile (#3954), while the name
  still moves last (#2921, `SessionRatioSeamTests` ▸
  `installingScopeHasItsHomes`). A new apply door that installs an
  arrangement sets it; a new reader is a ruling here.
- **Move the name only where the Spaces move with it.** The two
  apply doors do (`becameLive`, `standardIsLive`), each at the
  end of its own body. This is not a claim that nothing else
  writes the adoption state — `save`, `delete`, `rename` and
  `resetAdoption` all do, each for a reason that is not an
  apply. It is an obligation on a NEW writer of either half —
  the live profile or the live Standard: if it moves one while
  the Spaces stay put, the store starts filing one arrangement's
  windows under another's key.
- **Answer a question about the ACTIVE profile from adoption
  state, never by re-reading its file (#1245).**
  `handleDesktopChange` runs on the main actor mid-transition,
  and `ProfileManager.read` REWRITES the file whenever a
  migration applies — so a read there is a latency cost AND a
  silent disk write fired by a swipe. The active profile's
  declared Spaces therefore ride `ActiveProfile`, one value with
  the name, so no ender can drop the name and leave a stale Space
  set answering for it; a new fact the switch path needs about
  that profile joins the value rather than re-reading
  (`ProfileAuthoritySeamTests` ▸ `switchPathReadsNoFile` pins
  the one function, and `DesktopFirstVisitTests` proves the
  answer survives the file's deletion). The resolving Standard
  is the same shape one value over (#1509): `ActiveStandard`
  carries its name and the Spaces the last `apply(composed:)`
  composed, filed BY that apply through `standardIsLive` so no
  caller can forget them, and a reader never recomposes to learn
  them — a fact about the live Standard joins that value too
  (`DeleteSpaceDeclaredInTests` ▸
  `standardIsNamedFromAdoptionState`).

  This binds a question about the profile ALREADY live. Loading a
  DIFFERENT one is a read by definition — `applyDesktopBinding`
  reads the profile a Desktop binds to, on this same path, and
  must. The cost, stated: a hand edit to a profile's JSON reaches
  the switch path at the next apply — a reload, a monitor change,
  an in-effect save.
- **Let the apply judge the #36 fit.** `becameLive` takes it,
  read off the monitor set the apply already matched for the
  pins, so no caller pairs `isDirty` by hand. A caller whose
  verdict differs must say so with `markClean`/`markDirty` beside
  the apply AND state why it differs — the monitor-change
  matching arms do. The two BINDING doors may not: the binding
  door marked a misfit clean while the monitor-change bound arm
  let it stand dirty (#1332), and
  `DesktopBindingFitSeamTests` ▸ `bindingDoorMarksNothing` now
  refuses a mark in `applyDesktopBinding`'s body; the
  monitor-change bound arm shares a file with the matching arms
  that legitimately mark, so a mark there is review's to refuse.
- **A binding fires only where its profile is saved for the
  connected screen count (#1394).** `boundProfile(of:)` is the
  one gate, and every Core site that spells `mainDesktopBinding(`
  takes it before trusting the profile — including a QUERY such
  as `isProfileInEffect`, since a standing-aside binding is not
  on screen. Before the first display reading the binding waits
  too; the boot scan's first `.displaysChanged` fires it, through
  the core's event handler (`DesktopBindingFitTests` ▸
  `bootDisplayEventFiresIt` pushes that event rather than calling
  the ladder by hand). So does a screen `pin_space_to_display`
  names while no screen is reported (#3631): it is held, and the
  same arm stores it ahead of its settle/`handleMonitorChange`
  branch, so the one total resolve places it; a config load
  clears what is held (`BootSpacePinTests` ▸ `bootPinApplies`).
  A config load's split or bar per-screen value naming a screen by
  fingerprint, a name, a number or `N#id` waits the same way — a
  number for its count, which no screen yet names (#3644) — in
  call order with the pins in the one
  `heldScreenCalls`: held at its verb's own body (the split write,
  the bars' screen seams) through `holdsNumberedScreenArg`, an
  area's name while a held split stands, and replayed through that
  body, never a copy (#3640, `BootDisplayAreaTests`); a report of
  no screen keeps the list.
  The count
  judgement itself is `DesktopBindingRefusal.of`, public so the
  Desktops row narrates the verdict instead of re-deriving it.
  The argument is `docs/design-decisions.md` ▸ Profiles ▸ *A
  Desktop binding fires only for its profile's screen count*.
  `DesktopBindingFitTests` holds the behaviour on both doors, the
  verdict and the query; `DesktopBindingFitSeamTests` holds the
  one home, the resolver-anchored gate clause, the judgement's
  two callers by count, and the read-free bodies.

- **A restore leaves a member already in its remembered Space
  where it sits (#1387).** `restorePartitioning`'s record is a
  MEMBERSHIP; the live row is the order authority. On a
  bound-Desktop switch the restore runs while the departing
  Desktop's windows are still live in a same-named Space — the
  settle sweep folds them afterwards — and re-appending them
  re-ordered the row those folds then filed #1207's ranks
  against, `Space.remove` handing each track break away on the
  way (device, 2026-09-15: four own-track columns came back in
  re-track order and one column fewer).
  `ProfileRestoreOrderTests` ▸ `sameSpaceMemberIsLeftInPlace`
  holds it in track and in bsp, whose row takes the same door
  through the ranks alone; a cross-Space move keeps the append,
  save a held Space's row, which `refileHeldSpaces` moves whole
  (#4422, `bringsRowHome`). The cost, stated:
  a same-Desktop profile round trip keeps the order the other
  profile left for members of a same-named Space — it used to put
  the recorded order back, scrambling the breaks as it did — and
  the #1230 promise is the MEMBERSHIP (`ProfileRestoreOrderTests`
  ▸ `reorderUnderBIsKept`), argued in `docs/design-decisions.md`
  ▸ *A profile switch restores that profile's partitioning*.

`ProfileAuthoritySeamTests` holds the first two as one-home
clauses, scoped to the doors' own bodies rather than to their
file.
