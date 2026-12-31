import Foundation

/// Why a KiwiHub pick would refuse a row (#2885 ▸ refusals shown in
/// the row): the verdicts its rows are drawn by and its presses are
/// asked at press time, each read off the verb's own gates, so a row
/// and the verb never disagree. A slice that admits a row kind this
/// one refuses drops its case here, where both read it.
extension KiwiCore {
    /// Why Swap here from `area` would not trade `target`, read
    /// now; nil where it trades or where only the verb can tell.
    public func swapRefusal(
        _ target: JumpEntry.Target,
        on area: PlacementID? = nil
    ) -> JumpSwapBlock? {
        let partner = jumpSwapPartner(in: moveHereSpace(in: area))
        // A row the verb cannot see answers yours first; a tracked
        // row takes the verb's one verdict, as its row does.
        let yours = yoursSwapBlock(partner)
        guard case .window(let id) = target else {
            return yours ?? .hiddenApp
        }
        if let away = state.awayWindows[id] {
            return awaySwapBlock(
                away,
                partner: partner,
                desktops: desktopMemory.readDesktops()
            )
        }
        if let record = minimizedRecord(id) {
            return minimizedSwapBlock(
                record,
                partner: partner,
                away: awayMoveBlock(id)
            )
        }
        guard state.windows[id] != nil else { return nil }
        // Not the verb's own gate: `swap` by id stays as it is.
        if case .otherDesktop(let number) = awayMoveBlock(id) {
            return yours ?? .otherDesktop(number)
        }
        return jumpSwapBlock(id, partner: partner)
    }

    /// Why Move here from `area` would refuse `target`, read now.
    public func moveHereRefusal(
        _ target: JumpEntry.Target,
        on area: PlacementID? = nil
    ) -> JumpMoveBlock? {
        guard case .window(let id) = target else { return nil }
        if let block = awayMoveBlock(id) { return block }
        if minimizedRecord(id)?.isExtra == true { return .extraWindow }
        guard let window = state.windows[id],
            let here = moveHereSpace(in: area)
        else { return nil }
        return jumpMoveBlock(window, into: here)
    }

    /// Why a row of the Windows side would not swap: `swapRefusal`,
    /// and never for a dialog, panel or popup a titled rule lists
    /// (#4539). The Spaces side and the verbs ask `swapRefusal`, or a
    /// rule on the list would change them.
    public func listSwapRefusal(
        _ target: JumpEntry.Target,
        on area: PlacementID? = nil
    ) -> JumpSwapBlock? {
        let block = swapRefusal(target, on: area)
        return isListedByTitle(target) ? titledRowBlock(block) : block
    }

    /// Why a row of the Windows side would not move here, as above.
    public func listMoveHereRefusal(
        _ target: JumpEntry.Target,
        on area: PlacementID? = nil
    ) -> JumpMoveBlock? {
        let block = moveHereRefusal(target, on: area)
        return isListedByTitle(target) ? titledRowBlock(block) : block
    }

    /// What such a row refuses over the window's own `block`: the row
    /// and the press both read it.
    func titledRowBlock(_ block: JumpSwapBlock?) -> JumpSwapBlock {
        if let block, case .otherDesktop = block { return block }
        return .floating
    }

    func titledRowBlock(_ block: JumpMoveBlock?) -> JumpMoveBlock {
        block ?? .extraWindow
    }

    /// A tracked window of this kind has a row by a titled rule only.
    private func isListedByTitle(_ target: JumpEntry.Target) -> Bool {
        guard case .window(let id) = target else { return false }
        return state.windows[id]?.needsTitledRule == true
    }

    /// Why Swap here leaves `away` where it is (#4233): your
    /// full-screen window answers first (#2930), then its own
    /// full-screen Space, then its Desktop. The KiwiHub row and the
    /// press both read it.
    func awaySwapBlock(
        _ away: AwayWindow,
        partner: WindowID?,
        desktops: DesktopSnapshot
    ) -> JumpSwapBlock {
        if let yours = yoursSwapBlock(partner) { return yours }
        if awayIsFullScreen(away, in: desktops) { return .fullScreen }
        return .otherDesktop(desktops.number(of: away.nativeSpace))
    }

    /// Your side's block for a row the verb cannot see — away,
    /// minimized or a hidden app — read before the row's own: a
    /// full-screen window of yours trades with nothing (#2930).
    func yoursSwapBlock(_ partner: WindowID?) -> JumpSwapBlock? {
        guard let partner, state.windows[partner]?.isFullscreen == true
        else { return nil }
        return .yoursFullScreen
    }

    /// Whether away `window` sits on a native full-screen Space,
    /// its own macOS Space (#670, #2930), rather than a Desktop.
    func awayIsFullScreen(
        _ window: AwayWindow,
        in desktops: DesktopSnapshot
    ) -> Bool {
        isFullScreenHost(window.nativeSpace, in: desktops.spaces)
    }

    /// Whether `space` is a native full-screen Space rather than a
    /// Desktop — the one verdict the away row, Jump's arm and the
    /// element it keeps share (#2939).
    func isFullScreenHost(
        _ space: SkyLight.SpaceID,
        in spaces: [NativeSpace]
    ) -> Bool {
        !NativeSpaces.isUserSpace(space, in: spaces)
    }

    /// Why a Swap here would not trade tracked `window` with
    /// `partner`, by the verb's one verdict (`SwapBlock`), named for
    /// the side that blocks; nil where it trades.
    func jumpSwapBlock(
        _ window: WindowID,
        partner: WindowID?
    ) -> JumpSwapBlock? {
        // It never tiles, whatever yours is (#4525).
        if state.windows[window]?.isExtraWindow == true { return .floating }
        guard let partner else { return .nothingHere }
        guard let block = swapBlock(window, partner) else { return nil }
        let theirs: Bool
        switch block {
        case .sameWindow: return .yours
        case .unfiled(let id): theirs = id == window
        case .fullScreen(let id), .floating(let id),
            .tileRefused(let id, _):
            theirs = id == window
        case .sticky(let id, _): theirs = id == window
        }
        switch (block, theirs) {
        case (.unfiled, true):
            return state.isPocketed(window) ? .pocketed : .unfiled
        case (.unfiled, false): return .nothingHere
        case (.fullScreen, true): return .fullScreen
        case (.fullScreen, false): return .yoursFullScreen
        // A float the trade cannot tile, or a pair of floats
        // (#2887): the plain fact names the side that floats.
        case (.floating, true), (.tileRefused, true): return .floating
        case (.floating, false), (.tileRefused, false):
            return .yoursFloating
        case (.sticky, true): return .sticky
        case (.sticky, false): return .yoursSticky
        case (.sameWindow, _): return .yours
        }
    }

    /// What Move here does with `window` before it moves it: the
    /// one verdict `moveTracked` refuses by and a row is drawn by.
    enum MoveHereVerdict: Equatable {
        /// Full screen: its own macOS Space (#670).
        case fullScreen
        /// Picture-in-picture or another extra window (#4525).
        case extraWindow
        /// The sticky gate keeps it where it is; `scope` names the
        /// gate's pill.
        case sticky(StickyScope)
        /// A ∞ window already renders here: it is only focused.
        case focusOnly
    }

    /// Nil where Move here moves `window` into `here`, or finds it
    /// there already.
    func moveHereVerdict(
        _ window: ManagedWindow,
        into here: SpaceID
    ) -> MoveHereVerdict? {
        if window.isFullscreen { return .fullScreen }
        if window.isExtraWindow { return .extraWindow }
        guard let block = stickyMoveBlock(window.id, to: here) else {
            return nil
        }
        return block == .global && window.stickyScope == .global
            ? .focusOnly : .sticky(block)
    }

    /// Move here's refusal of `window`, nil where it moves it, finds
    /// it here, takes it out of the pocket or only focuses it. The
    /// list asks no compositor read per tracked row, so a slow app's
    /// window left behind by a switch is refused at the press (#4233).
    func jumpMoveBlock(
        _ window: ManagedWindow,
        into here: SpaceID
    ) -> JumpMoveBlock? {
        // A pocketed window comes out instead (#2446).
        guard !state.isPocketed(window.id) else { return nil }
        switch moveHereVerdict(window, into: here) {
        case .fullScreen: return .fullScreen
        case .extraWindow: return .extraWindow
        case .sticky: return .sticky
        case .focusOnly, nil: return nil
        }
    }
}
