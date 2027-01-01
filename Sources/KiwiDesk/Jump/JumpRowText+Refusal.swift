import KiwiDeskCore

/// The words a KiwiHub row shows where the pick a held modifier
/// names would refuse it (#2885 ▸ Ruling, refusals shown in the
/// row): a state word in place of the route, after ⛔. Core names
/// the reason; these word it.
extension JumpRowText {
    /// Swap here's reason: the row's window's state, or yours.
    static func refusal(_ block: JumpSwapBlock) -> String {
        switch block {
        // A float the trade cannot tile, or a pair of floats
        // (#2887): the refusal itself, since no one state names it.
        case .floating:
            L("jump.place.swap_block.cannot_swap", "Can't be swapped")
        case .fullScreen:
            L("jump.status.fullscreen", "Full Screen")
        case .sticky:
            L("jump.place.swap_block.sticky", "Sticky")
        case .pocketed:
            L("jump.status.pocketed", "In your pocket")
        case .unfiled:
            L("jump.place.swap_block.unfiled", "In no Space")
        case .hiddenApp:
            L("jump.status.hidden", "Hidden")
        case .otherDesktop(let number):
            otherDesktop(number)
        case .yours:
            L("jump.place.swap_block.yours", "Your window")
        case .yoursFloating:
            L(
                "jump.place.swap_block.yours_cannot_swap",
                "Yours can't be swapped"
            )
        case .yoursFullScreen:
            L(
                "jump.place.swap_block.yours_full_screen",
                "Yours is full screen"
            )
        case .yoursSticky:
            L("jump.place.swap_block.yours_sticky", "Yours is sticky")
        case .nothingHere:
            L("jump.place.swap_block.nothing_here", "No window here")
        }
    }

    /// Move here's reason.
    static func refusal(_ block: JumpMoveBlock) -> String {
        switch block {
        case .fullScreen: L("jump.status.fullscreen", "Full Screen")
        case .sticky: L("jump.place.swap_block.sticky", "Sticky")
        case .extraWindow:
            L("jump.place.move_block.cannot_move", "Can't be moved")
        case .otherDesktop(let number): otherDesktop(number)
        }
    }

    private static func otherDesktop(_ number: Int?) -> String {
        number.map(desktopName)
            ?? L("jump.place.swap_block.other_desktop", "Another Desktop")
    }

    /// What VoiceOver hears for a refused press (Ruling 8): a label
    /// that already says the swap is off is read alone (#2887).
    static func swapRefusedSpoken(_ block: JumpSwapBlock) -> String {
        // No `default`: a new reason decides whether its label
        // already says the swap is off.
        switch block {
        case .floating, .yoursFloating:
            refusal(block)
        case .fullScreen, .sticky, .pocketed, .unfiled, .hiddenApp,
            .otherDesktop, .yours, .yoursFullScreen,
            .yoursSticky, .nothingHere:
            L("jump.ax.swap_refused", "Can't swap: %1$@", refusal(block))
        }
    }

    static func moveRefusedSpoken(_ block: JumpMoveBlock) -> String {
        // This label already says the move is off.
        if block == .extraWindow { return refusal(block) }
        return L(
            "jump.ax.move_here_refused",
            "Can't move here: %1$@",
            refusal(block)
        )
    }
}

/// A row's two refusals, worded once per build: what ⌥ and ⇧ show
/// where the pick they name would refuse it.
struct JumpRowRefusal: Equatable {
    var swap: String?
    var move: String?
    /// Why ⌘↩ refused, set on the row a refused press revealed
    /// (#3704); Core answers it only at the press.
    var newWindow: String?
    /// Why ⌘Q, ⌘H, ⌘W or ⌘M refused, on the same row (#3951).
    var act: String?

    init(
        swap: String? = nil,
        move: String? = nil,
        newWindow: String? = nil
    ) {
        self.swap = swap
        self.move = move
        self.newWindow = newWindow
    }

    @MainActor
    init(entry: JumpEntry) {
        swap = entry.swapBlock.map { JumpRowText.refusal($0) }
        move = entry.moveBlock.map { JumpRowText.refusal($0) }
    }
}
