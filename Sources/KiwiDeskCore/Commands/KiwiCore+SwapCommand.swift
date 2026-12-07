import CoreGraphics
import Foundation

/// `swap` and `swap_here` (#2509). `swap` trades the focused
/// window's place: with its neighbour in a direction or with the
/// window an id names, focus going with it wherever it lands; two
/// ids trade those two and move no focus. `swap_here` keeps you
/// where you are: the named window takes your slot and the focus.
/// Windows in different Spaces trade places, each taking the
/// other's slot.

/// Where focus goes after a swap of `lead` with `partner`.
enum SwapFocus {
    /// It stays on `lead`, switching to the Space it lands in.
    case follows
    /// `lead` takes `partner`'s slot and the focus there.
    case staysHere
    /// It stays put, save that a window filed into the active
    /// Space takes its focus (#1518).
    case untouched
}

extension KiwiCore {
    func swapCommand(_ args: [JSONValue]) -> CommandResponse {
        let named = namesWindow("swap", args)
        if let raw = args.first?.stringValue,
            Direction(rawValue: raw) != nil
        {
            guard named else { return navigate(args, swapping: true) }
            // A named window steps from its own slot, in the Space
            // you are on, and moves no focus.
            switch commandTarget("swap", args) {
            case .refused(let response):
                return response
            case .window(let window):
                if let block = slotBlock(window) {
                    return refuseSwap(block)
                }
                guard
                    state.workspaces.space(of: window)
                        == state.workspaces.activeSpace
                else {
                    return .fail(
                        "a directional swap takes only a window "
                            + "in the active Space"
                    )
                }
                return navigate(args, swapping: true, origin: window)
            }
        }
        guard let first = args.first, first.numberValue != nil else {
            return .fail(
                "expected \(Direction.expectedList) or a window id"
            )
        }
        let given: WindowID
        switch windowTarget(first) {
        case .refused(let response): return response
        case .window(let id): given = id
        }
        switch commandTarget("swap", args) {
        case .refused(let response):
            return response
        case .window(let other):
            // Two ids name the pair and move no focus; one trades
            // the focused window, which focus follows.
            return named
                ? swapWindows(given, other, focus: .untouched)
                : swapWindows(other, given, focus: .follows)
        }
    }

    /// `swap_here <window>`: the focused window is read implied,
    /// under the #292 preflight, since the record takes no
    /// `.window` argument.
    func swapHereCommand(_ args: [JSONValue]) -> CommandResponse {
        guard let first = args.first, first.numberValue != nil else {
            return .fail("expected window id")
        }
        let incoming: WindowID
        switch windowTarget(first) {
        case .refused(let response): return response
        case .window(let id): incoming = id
        }
        guard let focused = focusedWindowID else {
            cueWindowAction(.nothingHereToSwap, on: incoming)
            return .fail("no focused window")
        }
        return swapWindows(incoming, focused, focus: .staysHere)
    }

    /// Swaps `lead` and `partner` — in place within one Space, a
    /// trade between two (#2509). A float trades its frame for a
    /// tiled window's slot (#2887, `FloatTrade`); two floats have
    /// no slot to trade and a native full-screen window keeps its
    /// own Space (#670).
    func swapWindows(
        _ lead: WindowID,
        _ partner: WindowID,
        focus: SwapFocus
    ) -> CommandResponse {
        // Both sides asked before anything moves (#445), so a
        // refusal is the command's answer, not a silent no-op.
        if let block = swapBlock(lead, partner) {
            return refuseSwap(block)
        }
        // A construction net: `swapBlock` refused an unfiled side.
        guard let home = state.workspaces.space(of: lead),
            let away = state.workspaces.space(of: partner)
        else {
            return .fail("window is in no Space")
        }
        let trade = floatTrade(lead, partner)
        guard home == away else {
            moveWindow(
                lead,
                to: away,
                follow: focus == .follows,
                trading: partner,
                floatTrade: trade,
                origin: .declaration
            )
            // The window a trade brings into the active Space sits
            // in an overflow pile at the slot it took, unstacked
            // (#150, #193); the gate keeps a trade between Spaces
            // nobody is on from restacking the active row. The
            // accepted cost: a trade into a stack cascade, or into
            // a Space another screen shows, arms no restore.
            let active = state.workspaces.activeSpace
            if active == home || active == away {
                scheduleScrollingZOrderRestoreIfOverflowing()
                scheduleTrackZOrderRestoreIfOverflowing()
            }
            // After the restores it may wait on; a follow's landing
            // raises through `followSwitch`.
            if let trade, focus != .follows { raiseTradedFloat(trade) }
            return .ok()
        }
        guard let space = state.workspaces[home] else {
            return .fail("window is in no Space")
        }
        if let trade {
            commitFloatTrade(
                trade,
                in: space,
                focusing: focus == .staysHere ? lead : nil
            )
            return .ok()
        }
        commitSwap(lead, partner, in: space)
        if focus == .staysHere {
            focusWindow(lead, warp: true)
        }
        return .ok()
    }
}
