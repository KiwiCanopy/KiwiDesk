---
paths:
  - "Sources/KiwiDeskCore/State/PocketSlot.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Pocket*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+KeptIntents.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+EffectiveMembers.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+*Pocket*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Commands/PocketRefusal.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+Pocket.swift"
  - "Sources/KiwiDeskCore/Models/AutoFloatReason.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Pocket*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Maximize.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MaximizeFloatReturn.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Stash*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+JumpList.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OpenApps.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TrackedWindows.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveRoute.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+WindowList.swift"
---

# Pocketed windows

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A pocketed window is KNOWN in its slot, tracked, and never a
  member (#2446).** `StateCoordinator.pocket` names it and
  `windows` keeps it, but no Space lists it — the away ledger's
  shape ([state-and-layout-away.md](state-and-layout-away.md)), for
  the same reason. So a new reader of
  `space.windows` owes it no exclusion, and the pocket never
  becomes a Space or a flag on a member. The obligations run the
  other way:
  - **A new pass over EVERY tracked window — `state.windows.all`,
    as the stash park, the marks, the window
    switcher and `get_state` walk — asks `pocketPhase(of:)` and
    rules on the window in both phases**: it reaches the window
    where a Space reader does not, so forgetting it there acts on a
    parked window rather than hiding one.
  - **A new path that files a window into a Space consults the
    slot first** — on an arrival or re-adoption, as the create
    fold does through `readoptPocketWindow` (an unhide, a boot
    scan, a replay), and on a re-file, as the profile
    partitioning restore (`restorePartitioning`) skips
    `isPocketed` — or it files the pocketed window and draws
    it (`PocketCommandTests` ▸ `hideKeeps`,
    `outReadoptKeepsFlags`). A new per-window flag memory that a
    departure parks or an end files skips the pocket window, whose
    flags are the slot's; its reach pin is its own and is kept
    (`KeptIntentTests` ▸ `pocketKeepsTheSlot`,
    `PocketCommandTests` ▸ `closeLeavesNoMemory`).
  - **Ask whether a window is the pocket's through
    `StateCoordinator.pocketPhase(of:)`**, which answers the phase
    too, or `isPocketed`; a new consumer that draws, refuses
    or skips for it states which phase it means.
  - **The pocket is per Desktop (#4233).** A pocket window stays on
    its macOS Desktop in both phases, its slot kept while that
    Desktop is hidden. A verb that steps the list or an app's key
    skips `awayPocketWindows()`, "is the pocket empty here" is
    `shownGeneralPocket`, and a take-out refuses through
    `canTakePocketOut`; a new pocket verb reads those, never the bare
    list, which would act on a window it cannot reach
    (`PocketAwayTests`). A pocketed window parks on the screen it is
    on, since another screen's corner is that screen's Desktop.
  - **macOS focusing the pocketed window takes it out in
    `handleWindowFocused`, after every distrust arm** — the
    ignored-panel re-report, the z-order echo, the #958 and #1532
    returns — so a report one of them claims never takes it out; a
    new focus distrust sits ahead of `consumePocketedFocus`, and
    the move latch, stamped by `putInPocket` at the press and again
    at its hand-off, swallows the pocketing's own echo
    (`PocketCommandTests` ▸ `activationTakesOut`).
  - **A pocket press moves state focus at once where a window can
    take it, and raises at its brief pocket's
    `BriefPocketPlan.Timeline.handOff`, never before the flight
    ends (#2703)**, so for one play the key window is not the
    state's. A raise activates an app on the thread the plate's
    frames tick on, where KiwiDesk's own Settings window redraws
    whole. A put-in hands off once the play is over; a take-out
    as its window lands, so it rises under the plate's fade
    rather than showing behind the window it came out over — at
    the cost of an activation inside the last 0.2 s of that play,
    the plate's fade and the pocket's lift (#2845). A take-out's
    raise and its held write share `handOff` unordered, so a slow
    app may front its park corner until the write lands; a change
    that orders or separates them keeps the write first
    (`BriefPocketPlanTests`, `BriefPocketTests` ▸
    `putInRaiseWaits`, `takeOutRaiseWaits`,
    `takeOutRaisesAtLanding`). The one
    `handPocketFocus` pays the raise, through `focusWindow` handed
    as `leaving` the anchor the press read before its write, so its
    changed-focus arms decide as an immediate hand-off would; a new
    focus path that must pre-empt it changes the state focus,
    which its guard compares, or goes through that door
    (`BriefPocketTests` ▸ `stateFocusLeadsTheRaise`,
    `movedFocusDrops`, `movedSpaceDrops`).
  - **The slot crosses an in-place restart in
    `StateSnapshot.pocket`, written by that capture alone**, and a
    slow app's window adopted after the replay comes back to it
    unfiled (`PocketEdgeTests` ▸ `adoptWaitsForSlowWindow`); a
    verb naming the pocketed window's id files it nowhere
    (`explicitMoveRefused`), and a Desktop move refuses the pocketed
    one alone, an out one moving as a global sticky window does
    (#2888, #4233, `DesktopMoveNamedWindowTests`); a quit
    releases the pocket ahead of its capture
    (`releasePocketForQuit`), so no other snapshot carries one
    (`PocketSurfaceTests` ▸ `inPlaceCarries`,
    `plainSnapshotCarriesNone`). The slot follows a native-tab
    re-key through `rekeyPocket` (`PocketCommandTests` ▸
    `rekeyFollows`).
  - **The slot fills only through the mark (#2675).** A window
    becomes the pocket window through
    `StateCoordinator.markPocketWindow` alone, out and never
    pocketed — no frames, no `cameFrom` — and `pocketWindow`
    refuses any window that is not the out slot's; a new entry
    path (a pick, #2678's list) marks first, and gates the mark
    on no count of marked windows (#2978, `PocketListTests` ▸
    `everyShowTakesAnotherMark`). A reader of "the
    pocket holds something" states whether it means any slot or
    the windows `pocket` works, since a per-app key's slot (#2612)
    is the one but not the other. **Which slot an app's key owns is
    answered by the one `PocketSlot.keyedApp`**, whether its row
    exists by the one `KiwiCore.pocketAppRow(for:)`, which the GUI
    reads for the chord too, and the list `pocket` steps is
    `generalPocket`, never a filter beside it;
    a general-list verb on a keyed window refuses through
    `refuseKeyedPocketWindow`, and a removed row unties its window
    only at `reconcilePocketKeys`, run after each install of the
    bindings that is no profile apply, judged against every saved
    profile's resolution, and after a restart's restore (#2612,
    `PocketAppTests`, `PocketAppKeyTests`). "Focused last" among
    out windows is `focusRecencyRank`, never a pocket record of
    its own. Marking is the one
    placement at the float size, and a window already floating
    skips it (`PocketWindowTests` ▸ `floatKeepsItsFrame`,
    `fallbackKeepsAFloatsFrame`); a take-out restores the frame
    filed at the put-back and never re-places it, the centring
    being the fallback for a screen with no filed frame
    (`PocketWindowTests` ▸ `takeOutKeepsTheSize`,
    `fallbackPlacesBeforeThePark`). A put-back of a maximized
    window files the frame its Maximize returns to, read through
    the payment's own `returnFrame(_:of:)`, never the fill, and
    ends that Maximize through the verdict, adding no ender of its
    own (#3385, `PocketMaximizeTests` ▸ `putBackFilesTheReturn`,
    `PocketMaximizeTests` ▸ `filedReturnIsConfined`). The put-back
    files that Maximize's shape on the slot, read from the verdict
    of the Space the window is drawn on, never from
    `maximizedFloatReturn`, which can outlive the Maximize; the
    take-out spends it and maximizes only through
    `maximizeOnTakeOut`, which admits through the press's
    `maximizeAdmits` seeded with the frame the window comes out
    at, never the park, and lands plain beside any stored
    Maximize, so `Space.maximized` stays the one owner (#3408,
    `PocketTakeOutMaximizeTests` ▸ `takeOutRemaximizes`,
    `PocketTakeOutMaximizeTests` ▸ `staleRecordIsNoFlag`,
    `PocketTakeOutMaximizeTests` ▸ `renderSpaceMaximizeIsRead`).
    Emptying the slot is
    `releasePocketWindow`, for a quit and an unmark alike; the unmark's filing goes through
    `fileMembership`, and it then tiles through the Tile's own
    `setFloating` unless the reason `tileRefusal` names
    `refusesTile` (#2680, #2975, `PocketWindowTests` ▸ `unmarks`).

  The argument is `docs/design-decisions.md` ▸ *The pocket is one
  slot beside the Spaces, not a Space*.
