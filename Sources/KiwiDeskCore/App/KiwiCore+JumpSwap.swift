import Foundation

/// KiwiHub's Swap here (#2885, slice 1): the picked window takes
/// your slot and the focus, yours takes its slot, and you stay.
/// "Your window" is the focus of the Space the panel's screen
/// shows, as for Move here (#2791), else the global focus. A
/// tracked row trades through the swap verbs and a minimized one
/// through `swapMinimizedHere` (#2884); a window on a Desktop no
/// screen shows stays there (#4233). Every refusal is cued.
extension KiwiCore {
    /// Swaps `target`'s window with yours through the public swap
    /// verbs, so a refusal is the verb's own and the change report
    /// fires. `area` is the area KiwiHub opened over (#3572).
    public func swapHere(
        _ target: JumpEntry.Target,
        on area: PlacementID? = nil
    ) {
        withUserMotion {
            if case .window(let id) = target,
                let record = minimizedRecord(id)
            {
                swapMinimizedHere(record, on: area)
                return
            }
            // A slow app's window outlives its Desktop in the state, and
            // the verb would file it here (#4233). An extra window is
            // refused as its row says, whatever yours is (#4525).
            guard case .window(let id) = target,
                state.windows[id]?.isExtraWindow == false,
                awayMoveBlock(id) == nil
            else {
                refuseJumpSwap(target, on: area)
                return
            }
            let here = moveHereSpace(in: area)
            guard jumpSwapPartner(in: here) != nil else {
                cueWindowAction(.nothingHereToSwap, on: id)
                return
            }
            // `swap_here`'s implied window is the active Space's
            // focus (#292), so another screen's is named instead,
            // and the switch to it follows the trade.
            guard let here, here != state.workspaces.activeSpace,
                let mine = jumpHereFocus(in: here)
            else {
                execute("swap_here", args: [.number(Double(id.raw))])
                return
            }
            let swapped = execute(
                "swap",
                args: [.number(Double(id.raw)), .number(Double(mine.raw))]
            )
            guard swapped.isSuccess else { return }
            enterMoveHereSpace(here)
            focusWindow(id, warp: true)
        }
    }

    /// The focus of the Space `here` names, nil where it has none.
    func jumpHereFocus(in here: SpaceID?) -> WindowID? {
        here.flatMap { state.workspaces[$0] }
            .flatMap { state.focusAnchor(of: $0) }
    }

    /// Your window, from `here`'s screen: its Space's focus, else
    /// the global one.
    func jumpYourWindow(in here: SpaceID?) -> WindowID? {
        jumpHereFocus(in: here) ?? focusedWindowID
    }

    /// The window a Swap here from `here`'s screen trades with:
    /// yours, nil where it is on a hidden Desktop, as a slow app's
    /// is for a beat after a Desktop switch (#4262).
    func jumpSwapPartner(in here: SpaceID?) -> WindowID? {
        jumpYourWindow(in: here).flatMap {
            awayMoveBlock($0) == nil ? $0 : nil
        }
    }

    /// A row no verb can see — a hidden app, a window on a hidden
    /// Desktop or a minimized one that cannot trade — cued on the
    /// focused window, where the user is looking.
    func refuseJumpSwap(
        _ target: JumpEntry.Target,
        on area: PlacementID?
    ) {
        let refusal = jumpSwapRefusal(target, on: area)
        guard let focused = focusedWindowID else {
            onLog("\(refusal.logReason): \(target)")
            return
        }
        cueWindowAction(refusal, on: focused)
    }

    /// The pill for a row no verb can see, read off the verdict the
    /// row is drawn by (`swapRefusal`), so the two never disagree.
    private func jumpSwapRefusal(
        _ target: JumpEntry.Target,
        on area: PlacementID?
    ) -> WindowActionRefusal {
        switch swapRefusal(target, on: area) {
        case .hiddenApp: .cannotSwapHiddenApp
        case .otherDesktop: .cannotSwapHiddenDesktop
        case .unfiled: .cannotSwapUnfiled
        case .floating, .yoursFloating: .cannotSwapFloating
        case .nothingHere: .nothingHereToSwap
        case .fullScreen:
            .cannotSwapFullScreen(window: awayName(target))
        case .yoursFullScreen:
            .cannotSwapFullScreen(
                window: jumpSwapPartner(
                    in: moveHereSpace(in: area)
                ).map(windowTitle) ?? ""
            )
        // A tracked row's alone: it reaches the verb, which cues
        // its own.
        case nil, .pocketed, .sticky, .yours, .yoursSticky:
            .cannotSwapGone
        }
    }

    /// The minimize record of `id`, nil where none is kept.
    func minimizedRecord(
        _ id: WindowID
    ) -> StateCoordinator.MinimizedWindow? {
        state.minimizeOrder.first { $0.id == id }
    }

    private func awayName(_ target: JumpEntry.Target) -> String {
        guard case .window(let id) = target,
            let away = state.awayWindows[id]
        else { return "" }
        return away.title.isEmpty ? away.appName : away.title
    }
}
