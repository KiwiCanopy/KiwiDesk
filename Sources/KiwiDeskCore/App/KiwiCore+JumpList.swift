import AppKit

/// The rows of Jump to window (#1875): every window KiwiDesk
/// knows — the open ones, tracked or up on an away Desktop, then
/// the minimized ones, each tier most recently used first — then
/// one row per hidden app. The focused window is left out:
/// neither a jump nor Move here does anything for the window the
/// user is in (owner, 2026-10-12); the snapshot's `yours` names it
/// instead (#3168, `docs/design-decisions.md`). An extra window,
/// such as picture-in-picture, sits under More windows (#4525), and a
/// dialog, panel or popup is listed where a titled rule puts it (#4539).
/// Read once when the panel opens. A ⌘Q, ⌘H, ⌘W or ⌘M reads it again
/// (#3951), and a gone extra row can drop out of it (#4539).
extension KiwiCore {
    /// `area` is the area the panel opened over: "here" is the
    /// Space Move here would file into from it (#2791), and a row
    /// on any other screen names that screen (#2792).
    public func jumpSnapshot(on area: PlacementID? = nil) -> JumpSnapshot {
        let here = moveHereSpace(in: area)
        let hub =
            area?.display
            ?? here.flatMap { state.workspaces.display(of: $0) }
        // One read of the running apps for the hidden rows and the
        // Applications section (#3704).
        let live = eventLoop.liveApps(owners: [])
        let rows = jumpRows(here: here, hub: hub, live: live)
        let entries = rows.listed
        let yours = jumpYours(here: here, hub: hub)
        let apps = jumpApps(for: entries, first: yours)
        return JumpSnapshot(
            entries: entries,
            leftOut: rows.leftOut,
            here: here,
            hereIcon: here.flatMap(configuredSpaceGlyph(of:)),
            swapsInHere: jumpHereFocus(in: here) != nil,
            apps: apps,
            lastUsed: jumpLastUsed(in: entries),
            yours: yours,
            running: jumpRunningApps(
                live,
                rows: entries + rows.leftOut + [yours].compactMap { $0 }
            )
        )
    }

    /// The window you are in, as a row would draw it: the one the
    /// list leaves out (`jumpFocusedWindow`), and only where it is
    /// also the one Swap here trades with, so the greyed row and ⌥↩
    /// never name two windows (#3168); drawn on a hidden Desktop too
    /// (#4262). Its blocks are display only.
    private func jumpYours(
        here: SpaceID?,
        hub: DisplayID?
    ) -> JumpEntry? {
        guard let id = jumpFocusedWindow(), id == jumpYourWindow(in: here),
            let window = state.windows[id]
        else { return nil }
        return trackedJumpEntry(
            window,
            here: here,
            hub: hub,
            partner: id,
            listed: jumpPlace(window)
        )
    }

    /// The rows the list holds, those on `never` left out.
    func jumpEntries() -> [JumpEntry] { jumpRows().listed }

    /// Every window but the focused one, those on `never` apart.
    /// `live` is a read of the running apps the caller already made,
    /// read here where none is handed in.
    private func jumpRows(
        here: SpaceID? = nil,
        hub: DisplayID? = nil,
        live: [RunningApp]? = nil
    ) -> (listed: [JumpEntry], leftOut: [JumpEntry]) {
        let here = here ?? state.workspaces.activeSpace
        let partner = jumpSwapPartner(in: here)
        // Rows the verb cannot see refuse yours first (#2930).
        let yours = yoursSwapBlock(partner)
        let windows =
            trackedJumpEntries(here: here, hub: hub, partner: partner)
            + awayJumpEntries(hub: hub, partner: partner)
            + minimizedJumpEntries(here: here, partner: partner)
        let ranked = windows.enumerated().sorted { lhs, rhs in
            if lhs.element.tier != rhs.element.tier {
                return lhs.element.tier < rhs.element.tier
            }
            let left = jumpRecency(lhs.element)
            let right = jumpRecency(rhs.element)
            return left != right ? left > right : lhs.offset < rhs.offset
        }
        let focused = jumpFocusedWindow().map {
            JumpEntry.Target.window($0)
        }
        let listed = ranked.map(\.element).filter {
            $0.target != focused
        }
        // The pocket after Hidden (#2446).
        let rows =
            listed.filter { !$0.isPocketed }
            + hiddenAppJumpEntries(
                live ?? eventLoop.liveApps(owners: []),
                yours: yours
            )
            + listed.filter(\.isPocketed)
        let ordered = lensOrdered(rows)
        return (
            ordered.filter { $0.place != .never },
            ordered.filter { $0.place == .never }
        )
    }

    /// The lens's apps' rows first, the rest after, each part
    /// keeping its order (#2103 ruling 36); unchanged while no lens
    /// is on, since no row is then an other app's.
    private func lensOrdered(_ rows: [JumpEntry]) -> [JumpEntry] {
        rows.filter { !$0.isOtherApp } + rows.filter(\.isOtherApp)
    }

    /// Whether a row of `app` sits under "Other apps": a lens is on
    /// and does not hold it (ruling 36).
    private func jumpIsOtherApp(_ app: AppRef) -> Bool {
        visionLook.lens != nil && !lensHolds(app)
    }

    /// The window the user is in: the bar's focus, only while its
    /// app is the one in front — a sibling process included (#1785).
    /// `lastFocused` outlives a move to an app KiwiDesk does not
    /// track, whose last window is then the one the user most
    /// likely wants back.
    func jumpFocusedWindow() -> WindowID? {
        guard let id = barFocus(on: nil),
            let pid = state.windows[id]?.pid,
            frontmostOwns(pid: pid)
        else { return nil }
        return id
    }

    /// The most recent honored focus first; a window never focused
    /// keeps its gathering order behind every stamped one.
    private func jumpRecency(_ entry: JumpEntry) -> UInt64 {
        guard case .window(let id) = entry.target else { return 0 }
        return state.focusRecencyRank(of: id)
    }

    private func trackedJumpEntries(
        here: SpaceID?,
        hub: DisplayID?,
        partner: WindowID?
    ) -> [JumpEntry] {
        state.windows.all
            .sorted { $0.id.raw < $1.id.raw }
            .compactMap { window in
                jumpPlace(window).map {
                    trackedJumpEntry(
                        window,
                        here: here,
                        hub: hub,
                        partner: partner,
                        listed: $0
                    )
                }
            }
    }

    /// `listed` is `jumpPlace(_:)`'s answer, nil only for the
    /// current window.
    private func trackedJumpEntry(
        _ window: ManagedWindow,
        here: SpaceID?,
        hub: DisplayID?,
        partner: WindowID?,
        listed: KiwiHubWindowRule?
    ) -> JumpEntry {
        // Its row allows the jump alone (#4539).
        let jumpOnly = window.needsTitledRule && listed != nil
        let swap = jumpSwapBlock(window.id, partner: partner)
        let move = here.flatMap { jumpMoveBlock(window, into: $0) }
        let space = state.workspaces.space(of: window.id)
        let status: JumpEntry.Status =
            state.isPocketed(window.id)
            ? .pocketed
            : window.isFullscreen ? .fullscreen : .shown
        let shownOn = state.renderSpace(of: window)
            .flatMap { state.workspaces.display(of: $0) }
        return JumpEntry(
            target: .window(window.id),
            pid: window.pid,
            app: window.appName,
            title: window.title,
            space: space,
            spaceIcon: space.flatMap(configuredSpaceGlyph(of:)),
            status: status,
            movesHere: !jumpOnly
                && jumpMovesHere(window, from: space, into: here),
            swapBlock: jumpOnly ? titledRowBlock(swap) : swap,
            moveBlock: jumpOnly ? titledRowBlock(move) : move,
            isOtherApp: jumpIsOtherApp(window.appRef),
            screen: status == .shown ? jumpScreen(shownOn, hub: hub) : nil,
            isFloating: window.isFloating,
            sticky: window.stickyScope,
            isExtra: window.isTransientOverlay && listed != nil,
            place: listed ?? .list
        )
    }

    /// The away ledger's UP entries — a window parked while away is
    /// not reachable (#1146). The Desktop number comes from ONE
    /// topology reading, taken only when there is an entry.
    private func awayJumpEntries(
        hub: DisplayID?,
        partner: WindowID?
    ) -> [JumpEntry] {
        let away = state.awayWindows.values
            .filter(\.isUp)
            .sorted { $0.id.raw < $1.id.raw }
        guard !away.isEmpty else { return [] }
        let snapshot = desktopMemory.readDesktops()
        return away.map { entry in
            let space = state.rememberedSpace(of: entry.id)
            let host = snapshot.spaces.first { $0.id == entry.nativeSpace }
            let fullScreen = awayIsFullScreen(entry, in: snapshot)
            let app = AppRef(
                bundleID: entry.appBundleID,
                name: entry.appName
            )
            return JumpEntry(
                target: .window(entry.id),
                pid: entry.pid,
                app: entry.appName,
                title: entry.title,
                space: space,
                spaceIcon: space.flatMap(configuredSpaceGlyph(of:)),
                status: fullScreen
                    ? .fullscreen
                    : .away(
                        desktop: snapshot.number(of: entry.nativeSpace)
                    ),
                // Swap here's one verdict, as the press asks it.
                swapBlock: awaySwapBlock(
                    entry,
                    partner: partner,
                    desktops: snapshot
                ),
                moveBlock: awayMoveBlock(entry, in: snapshot),
                isOtherApp: jumpIsOtherApp(app),
                screen: jumpScreen(
                    display(forUUID: host?.displayUUID),
                    hub: hub
                ),
                place: jumpPlace(app, title: entry.title)
            )
        }
    }

    /// The screen a row names: `display` where it is not `hub`.
    private func jumpScreen(
        _ display: DisplayID?,
        hub: DisplayID?
    ) -> ScreenLabel? {
        guard let display, let hub, display != hub else { return nil }
        return screenLabel(of: display)
    }

    /// The minimize record is advisory: a window closed while
    /// minimized fires no event, so a record the WindowServer no
    /// longer lists is left out. No reading keeps every record.
    private func minimizedJumpEntries(
        here: SpaceID?,
        partner: WindowID?
    ) -> [JumpEntry] {
        let known = jump.knownWindows()
        return state.minimizeOrder.reversed().filter { record in
            known.map { $0.contains(record.id) } ?? true
        }.map { record in
            let app = AppRef(bundleID: record.bundleID, name: record.app)
            let moveBlock =
                awayMoveBlock(record.id)
                ?? (record.isExtra ? .extraWindow : nil)
            return JumpEntry(
                target: .window(record.id),
                pid: record.pid,
                app: record.app,
                title: record.title,
                space: nil,
                spaceIcon: nil,
                status: .minimized,
                movesHere: here != nil && moveBlock == nil,
                swapBlock: minimizedSwapBlock(
                    record,
                    partner: partner,
                    away: moveBlock
                ),
                moveBlock: moveBlock,
                isOtherApp: jumpIsOtherApp(app),
                isExtra: record.isExtra,
                // An extra one is under Minimized too (#4525).
                place: jumpPlace(app, title: record.title)
            )
        }
    }

    /// One row per hidden regular app, by name: KiwiDesk drops a
    /// hidden app's windows (#913), so it knows no titles to list.
    /// No window owners handed in: a hidden app is always on
    /// LaunchServices' list, so the census read would buy nothing.
    private func hiddenAppJumpEntries(
        _ live: [RunningApp],
        yours: JumpSwapBlock?
    ) -> [JumpEntry] {
        live
            .filter { app in
                app.isHidden && !EventLoop.isOwnProcess(app.pid)
                    && eventLoop.policy(of: app.pid) == .regular
            }
            .sorted {
                $0.ref.name.localizedStandardCompare($1.ref.name)
                    == .orderedAscending
            }
            .map { app in
                JumpEntry(
                    target: .hiddenApp(app.pid),
                    pid: app.pid,
                    app: app.ref.name,
                    title: "",
                    space: nil,
                    spaceIcon: nil,
                    status: .shown,
                    swapBlock: yours ?? .hiddenApp,
                    isOtherApp: jumpIsOtherApp(app.ref),
                    place: jumpPlace(app.ref, title: nil)
                )
            }
    }

    /// Whether `moveHere(_:)` would move a tracked window: not a
    /// full-screen or an extra one, not one already here, and not
    /// one the sticky gate holds — a ∞ window, already drawn here,
    /// is only focused.
    private func jumpMovesHere(
        _ window: ManagedWindow,
        from space: SpaceID?,
        into here: SpaceID?
    ) -> Bool {
        guard let here, space != here else { return false }
        return moveHereVerdict(window, into: here) == nil
    }
}
