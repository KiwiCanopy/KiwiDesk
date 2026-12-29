import AppKit
import KiwiDeskCore
import SwiftUI

/// The Desktops line while ↩ would follow a move (#4472): ⌃↩ and
/// ⌃⌘↩ in words, the lineup by name once its own keys are held. A
/// line of its own, as ⌘'s is, so the one at rest keeps its widths.
extension JumpFooter {
    /// The widest a lineup's name draws, cut in its middle before it
    /// joins the sentence, since a language may end on the verb.
    static let lineupNameWidth: CGFloat = 160

    /// Nil where the held keys press neither follow, or ⌃⌘↩ has
    /// nothing to act on.
    var moveLineupLine: [CommandHint]? {
        guard scope == .desktops, let desktops, desktops.offersMoveLineup
        else { return nil }
        let key = press(JumpKey.returnKey)
        guard key == .follow || key == .followLineup else { return nil }
        let naming = key == .followLineup
        let carrying = desktops.isCarrying
        let acts =
            hasSelection && desktops.canFollow
            && !isTaken(JumpKey.returnKey)
        let follow = CommandHint(
            text: naming
                ? Self.followKeycap
                : carrying ? DesktopsText.dropFollow : DesktopsText.moveFollow,
            keycap: naming,
            lit: acts && !naming
        )
        let name =
            naming
            ? desktops.moveLineup.map { Self.fittedLineup($0) } : nil
        let lineup = CommandHint(
            text: carrying
                ? DesktopsText.dropLineup(name)
                : DesktopsText.moveLineup(name),
            lit: acts && name != nil
        )
        // ⌃ keeps Tab from stepping a side, so its key alone stands.
        let tab =
            sides.count > 1 ? [CommandHint(text: "⇥", keycap: true)] : []
        if carrying {
            return [
                CommandHint(text: DesktopsText.drop), follow, lineup,
                CommandHint(text: DesktopsText.cancel),
            ] + tab
        }
        return [
            CommandHint(text: DesktopsText.jump),
            CommandHint(text: "⇧", keycap: true), follow, lineup,
        ] + tab
    }

    private static func fittedLineup(_ name: String) -> String {
        MenuTitleFit.middle(
            name,
            width: lineupNameWidth,
            font: .preferredFont(forTextStyle: .caption1)
        )
    }

    /// `line` in full, then each shorter one: ⇥, ⇧ and the plain ↩
    /// go, ⌃↩ folds to its keycap, Esc goes, and under ⌃⌘ the ⌃
    /// keycap. ⌃⌘↩ never goes, nor a lit hint.
    static func moveLineupSteps(_ line: [CommandHint]) -> [[CommandHint]] {
        var steps = [line]
        var left = line
        func drop(_ text: String) {
            guard let at = left.firstIndex(where: { $0.text == text })
            else { return }
            left.remove(at: at)
            steps.append(left)
        }
        drop("⇥")
        drop("⇧")
        drop(DesktopsText.jump)
        drop(DesktopsText.drop)
        for worded in [DesktopsText.moveFollow, DesktopsText.dropFollow] {
            guard let at = left.firstIndex(where: { $0.text == worded })
            else { continue }
            left[at] = CommandHint(
                text: followKeycap,
                keycap: true,
                lit: left[at].lit
            )
            steps.append(left)
        }
        drop(DesktopsText.cancel)
        // A ⌃ folded above is under ⌃ alone, whose own hint it is.
        if line.contains(where: { $0.text == followKeycap }) {
            drop(followKeycap)
        }
        return steps
    }

    func moveLineupFitted(_ line: [CommandHint]) -> some View {
        let steps = Self.moveLineupSteps(line)
        return ViewThatFits(in: .horizontal) {
            ForEach(steps.indices, id: \.self) { commandRow(steps[$0]) }
            // Past every candidate the line truncates rather than
            // spill onto the tray.
            commandRow(steps[steps.count - 1], fixed: false)
        }
    }
}
