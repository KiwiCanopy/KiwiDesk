import AppKit
import KiwiDeskCore

/// KiwiHub's Desktops side (#1229): its keys, its clicks and its
/// query. The state decides; this hands its outcome to the panel.
extension JumpModel {
    /// Reads the desk now and opens on the KiwiHub screen's line.
    func enterDesktops() {
        endDesktopsRefusal()
        let overview = desktopsDoors.load()
        let pids = overview.screens.flatMap(\.desktops)
            .flatMap(\.spaces).flatMap(\.windows).map(\.pid)
        desktops = DesktopsSide(
            state: state(of: overview),
            icons: loadIcons(Set(pids))
        )
    }

    func setDesktopsQuery(_ query: String) {
        guard desktops != nil else { return }
        endDesktopsRefusal()
        desktops?.state.setQuery(query)
        onAnnounce(desktopsSpoken)
    }

    func handleDesktops(_ key: JumpKey, repeated: Bool) {
        endDesktopsRefusal()
        if key == .settings {
            desktopsDoors.openSettings()
            return
        }
        guard var state = desktops?.state else { return }
        let outcome = state.press(key, repeated: repeated)
        desktops?.state = state
        answer(outcome)
    }

    /// A click on a Space line, or a card's title for its shown
    /// line, is ↩ there on release (#3209): a line goes to its Space,
    /// a title to its Desktop, and a carry drops; ⇧ moves your window
    /// there. A double click's second press acts on nothing.
    func clickPlace(
        _ place: DesktopsPlace,
        count: Int,
        modifiers: NSEvent.ModifierFlags,
        opens: Bool
    ) {
        guard scope == .desktops, var state = desktops?.state else { return }
        endDesktopsRefusal()
        restPointerForClick()
        guard count < 2 else { return }
        let modifiers = pickModifiers(modifiers)
        state.select(place)
        desktops?.state = state
        // ⌘↩ and ⌥↩ name a window, which a place is not.
        guard modifiers.isDisjoint(with: [.option, .command]) else { return }
        if state.isCarrying || modifiers.contains(.shift) {
            let moveHere = !state.isCarrying
            return clickDesktops(.pick(moveHere: moveHere))
        }
        if opens {
            clickDesktops(.pick(moveHere: false))
        } else if let desktop = state.desktop(place) {
            desktopsDoors.act(.jumpDesktop(desktop))
        }
    }

    /// A click on a window's icon is ↩ on it on release (#3209):
    /// it jumps there, and a carry drops on its Space; ⇧ Move here,
    /// ⌥ Swap here, ⌘ pick up or put back. A double click's second
    /// press acts on nothing, and ⌥ during a carry nothing, as ⌥↩.
    func clickWindow(
        _ id: WindowID,
        in place: DesktopsPlace,
        count: Int,
        modifiers: NSEvent.ModifierFlags
    ) {
        guard scope == .desktops, var state = desktops?.state else { return }
        endDesktopsRefusal()
        restPointerForClick()
        guard count < 2 else { return }
        let modifiers = pickModifiers(modifiers)
        let held = modifiers.intersection([.shift, .option, .command])
        // ⌥↩ swaps no window while windows ride along.
        if state.isCarrying, held.contains(.option) { return }
        if state.isCarrying, !held.contains(.command) {
            state.select(place)
            desktops?.state = state
            return clickDesktops(.pick(moveHere: false))
        }
        state.select(window: id, in: place)
        desktops?.state = state
        if held.contains(.command) {
            clickDesktops(.pickUp)
        } else if held.contains(.option) {
            clickDesktops(.swapHere)
        } else {
            let moveHere = held.contains(.shift)
            clickDesktops(.pick(moveHere: moveHere))
        }
    }

    /// A "+n" count: opens the Space on the next window hidden on
    /// that side, one more per click (#1229 ▸ Mouse).
    func clickMore(_ place: DesktopsPlace, forward: Bool) {
        guard scope == .desktops, var state = desktops?.state else { return }
        endDesktopsRefusal()
        state.revealMore(place, forward: forward)
        desktops?.state = state
    }

    /// A drop of dragged windows on a place: a move, and you stay.
    func dropWindows(_ ids: [WindowID], on place: DesktopsPlace) {
        guard scope == .desktops, let state = desktops?.state else { return }
        endDesktopsRefusal()
        guard let target = state.target(place) else {
            return answer(.refuse(.noSpace))
        }
        // A drag carries what ⌘↩ may pick up, and nothing else.
        for id in ids {
            if let window = state.overview.window(id),
                let block = window.block
            {
                return answer(.refuse(.carryBlocked(window, block)))
            }
        }
        let there = Set(state.line(place)?.windows.map(\.id) ?? [])
        let moving = ids.filter { !there.contains($0) }
        guard !moving.isEmpty else {
            return answer(.refuse(.alreadyThere(target.space)))
        }
        answer(.act(.drop(moving, target, follow: false)))
    }

    /// A click's press on what it selected: a click reaches a line
    /// the query dims, so it skips the keys' no-match beep (#3624).
    private func clickDesktops(_ key: JumpKey) {
        guard var state = desktops?.state else { return }
        let outcome = state.click(key)
        desktops?.state = state
        answer(outcome)
    }

    private func answer(_ outcome: DesktopsOutcome) {
        switch outcome {
        case .moved:
            onAnnounce(desktopsSpoken)
        case .act(let action):
            desktopsDoors.act(action)
        case .refuse(.carryBlocked(let window, let block)):
            refuseDesktops(
                DesktopsText.refusal(.carryBlocked(window, block)),
                swelling: .window(window.id)
            )
        case .refuse(let refusal):
            refuseDesktops(DesktopsText.refusal(refusal))
        case .close:
            onClose()
        case .dead:
            onDeadKey()
        }
    }

    /// After a drop that keeps KiwiHub open (#3165): reads the desk
    /// again and selects `target`'s line.
    func reloadDesktops(selecting target: DesktopsTarget) {
        guard scope == .desktops else { return }
        let query = desktops?.state.query ?? ""
        enterDesktops()
        guard var state = desktops?.state else { return }
        let overview = state.overview
        for (screen, row) in overview.screens.enumerated()
        where row.display == target.display {
            for (desktop, card) in row.desktops.enumerated()
            where card.native == target.desktop.native {
                guard
                    let line = card.spaces.firstIndex(where: {
                        $0.space == target.space
                    })
                else { continue }
                state.select(
                    DesktopsPlace(screen: screen, desktop: desktop, line: line)
                )
            }
        }
        // Last, so a target the query dims gives way to a match.
        if !query.isEmpty { state.setQuery(query) }
        desktops?.state = state
        // The panel sizes only through its refit (#3570).
        onResultsChange()
    }

    /// Reads the desk again under the open side, for a drop still
    /// landing (#3208) or a window gone (#3951): the place, and the
    /// window inside it or its neighbour, stay selected; the search
    /// and a shown refusal stay as they are. A carry waits for the
    /// next read.
    func refreshDesktops() {
        guard scope == .desktops, let old = desktops?.state, !old.isCarrying
        else { return }
        let overview = desktopsDoors.load()
        var fresh = state(of: overview)
        if let was = old.place, let held = old.line(was),
            let place = fresh.place(of: held.space, near: was),
            let line = fresh.line(place)
        {
            let drawn = old.ordered(was).map(\.id)
            // A Space that went lets the next line slide into its
            // place, whose windows ⌘W must not reach unasked.
            if old.window != nil, !line.windows.isEmpty,
                line.space == held.space,
                let at = JumpList.settled(
                    old.windowIndex,
                    from: drawn,
                    to: fresh.ordered(place).map(\.id)
                )
            {
                let id = fresh.ordered(place)[at].id
                fresh.select(window: id, in: place)
            } else {
                fresh.select(place)
            }
        }
        // Last, so a selection the fresh read dims gives way.
        if !old.query.isEmpty { fresh.setQuery(old.query) }
        let pids = Set(
            overview.screens.flatMap(\.desktops).flatMap(\.spaces)
                .flatMap(\.windows).map(\.pid)
        ).subtracting(desktops.map { Set($0.icons.keys) } ?? [])
        if !pids.isEmpty { desktops?.icons.merge(loadIcons(pids)) { $1 } }
        desktops?.state = fresh
        onResultsChange()
    }

    /// The side's state over `overview`, sized from the panel.
    private func state(of overview: DesktopOverview) -> DesktopsState {
        // The width the panel grants the side for this overview's
        // columns (#3570 ▸ Ruling 4), read before the state exists;
        // the grid's header column measured once here (#3602).
        let gutter = DesktopsGeometry.gutter(of: overview)
        let width = room.width(
            JumpPanelRoom.fit(of: .desktops),
            content: DesktopsGeometry.preferredWidth(
                of: overview,
                gutter: gutter
            )
        )
        let geometry = DesktopsGeometry(
            overview: overview,
            width: width,
            cap: sheetCap,
            gutter: gutter
        )
        return DesktopsState(overview: overview, geometry: geometry)
    }

    /// What VoiceOver hears for the selection now.
    var desktopsSpoken: String {
        guard let state = desktops?.state else { return "" }
        return DesktopsText.spoken(state)
    }

    private func restPointerForClick() { clearHover() }
}
