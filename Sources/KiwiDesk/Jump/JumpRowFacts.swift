import AppKit
import KiwiDeskCore

/// What the panel knows about one window row: the inputs the
/// row's drawn value is built from (`drawn`, #4016).
struct JumpRowFacts {
    let match: JumpSearch.Match
    let icon: NSImage?
    let isSelected: Bool
    /// The pointer lifts this row, grey (#2365).
    var isLifted = false
    /// The row ⇧ acts on (`JumpHover.actedRow`, #2808).
    let ownsShift: Bool
    /// The row ⌥ acts on, by the same rule (#2885).
    var ownsOption = false
    /// The ⌘ number this row takes, nil from row 10 on, where the
    /// held keys make its digit no pick (#4274) and where a shortcut
    /// takes it (#4269).
    let number: Int?
    let commandHeld: Bool
    /// ⌘↩ acts on this row now: its label names it, as ⇧ and ⌥
    /// name their picks (`JumpModel.namesNewWindow`, #3769).
    var namesNewWindow = false
    let shiftHeld: Bool
    var optionHeld = false
    /// The current Space, drawn after the arrow; nil where ⇧
    /// changes nothing on this row.
    let wayHere: JumpRowText.Place?
    /// The current Space, where Swap here trades this row's window
    /// across Spaces; nil where it trades none (#2885).
    var waySwap: JumpRowText.Place?
    /// What ⌥ and ⇧ say in place of the route where their pick
    /// would refuse the row (#2885).
    var refusal = JumpRowRefusal()
    /// A refused press on this row: its reason swells once.
    var pulsing = false
    /// The app or the window is still there after ⌘Q or ⌘W (#3951).
    var stays: String?
    /// A refused press showed this row's reason, which stays while
    /// the modifier is held, whichever row the pointer lifts.
    var revealed = false

    /// ⇧ alone acts on one row (`ownsShift`); ⇧⌘ reaches every
    /// numbered row through its digit, so each shows its way here.
    var showsWayHere: Bool {
        shiftHeld && !optionHeld && wayHere != nil
            && (ownsShift || (commandHeld && number != nil))
    }
    /// ⌥ or ⇧⌥ draws the two-way route on its one row.
    var showsWaySwap: Bool {
        optionHeld && waySwap != nil
            && (ownsOption || (commandHeld && number != nil))
    }
    /// The reason the held modifier's pick would refuse this row,
    /// on the row it speaks for — ⇧⌘ on every numbered row, as its
    /// way here.
    var shownRefusal: String? {
        // ⌥⌘ and ⇧⌘ reach every numbered row through its digit.
        let digit = commandHeld && number != nil
        let speaks = digit || revealed
        if optionHeld { return ownsOption || speaks ? refusal.swap : nil }
        // ⌘↩'s refusal, on the row its press revealed (#3704).
        if !shiftHeld, revealed, let reason = refusal.act ?? refusal.newWindow
        {
            return reason
        }
        guard shiftHeld, ownsShift || speaks else { return nil }
        return refusal.move
    }
    /// The route ⌥ draws where it has one, else ⇧'s.
    var swapRoute: Bool { optionHeld && waySwap != nil }
    var showsRoute: Bool {
        swapRoute ? showsWaySwap : showsWayHere
    }

    /// What the row draws from these facts.
    var drawn: JumpRowDrawn {
        JumpRowDrawn(
            match: match,
            icon: icon,
            isSelected: isSelected,
            isLifted: isLifted,
            digit: commandHeld
                ? number.map {
                    JumpRowView.digitChord($0, shiftHeld, optionHeld)
                } : nil,
            route: (swapRoute ? waySwap : wayHere).map {
                JumpRowDrawn.Route(
                    here: $0,
                    swaps: swapRoute,
                    expanded: showsRoute
                )
            },
            refusal: shownRefusal,
            pulsing: pulsing,
            stays: stays,
            namesNewWindow: namesNewWindow
        )
    }
}

/// What one window row draws, and all it compares: a row whose
/// drawn value is unchanged skips its body (#4016, the #2783 rule).
struct JumpRowDrawn: Equatable {
    /// The route the trailing column draws: to here under ⇧, or a
    /// swap under ⌥, folded until its modifier reaches this row.
    struct Route: Equatable {
        let here: JumpRowText.Place
        let swaps: Bool
        let expanded: Bool
    }

    let match: JumpSearch.Match
    let icon: NSImage?
    let isSelected: Bool
    let isLifted: Bool
    /// The digit chord shown while ⌘ is held, nil otherwise.
    let digit: String?
    let route: Route?
    let refusal: String?
    let pulsing: Bool
    let stays: String?
    let namesNewWindow: Bool
}
