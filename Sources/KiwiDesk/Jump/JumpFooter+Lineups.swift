import AppKit
import KiwiDeskCore

/// The hints of the overview's strip of lineups (#4229).
extension JumpFooter {
    /// Whether ⌘← and ⌘→ step a lineup, as the panel's keys ask.
    var stepsLineups: Bool {
        desktops.map { $0.lineups > 0 && !$0.isCarrying } ?? false
    }

    /// The strip's own line, the side switch aside.
    func lineupEntries(_ desktops: DesktopsFooterState) -> [DesktopsHint] {
        let show = DesktopsHint(
            text: DesktopsText.showLineup("↩"),
            key: JumpKey.returnKey
        )
        let add = DesktopsHint(
            text: DesktopsText.addToProfile,
            key: JumpKey.sKey,
            chord: .command
        )
        return (desktops.lineupTemporary ? [show, add] : [show]) + [
            lineupDigits(desktops, DesktopsText.showDirectly),
            stepHint(DesktopsText.stepLineup),
            DesktopsHint(
                text: DesktopsText.back("Esc"),
                key: JumpKey.escapeKey
            ),
        ]
    }

    func lineupDigits(
        _ desktops: DesktopsFooterState,
        _ words: (String) -> String
    ) -> DesktopsHint {
        DesktopsHint(
            text: words(DesktopsText.digits(desktops.lineups)),
            key: UInt16(JumpKey.digitRows[0]),
            others: Self.digitKeys(desktops.lineups),
            chord: .command
        )
    }

    /// The hint for ⌘← ⌘→, lit as ⌘→ reads.
    func stepHint(_ text: String) -> DesktopsHint {
        DesktopsHint(
            text: text,
            key: JumpKey.right,
            others: [JumpKey.left],
            chord: .command
        )
    }
}
