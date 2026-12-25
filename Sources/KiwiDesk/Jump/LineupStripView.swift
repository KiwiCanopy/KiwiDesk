import AppKit
import KiwiDeskCore
import SwiftUI

/// The overview's strip of lineups (#4229): one line of the View
/// side's chips above the screens, scrolling sideways and never
/// wrapping. While windows ride along it is dimmed and inert.
struct LineupStripView: View {
    let state: DesktopsState
    let pointer: DesktopsPointer
    let onShow: (String) -> Void

    /// ⌘ numbers show while a digit would show a lineup: ⌘ held,
    /// left over from the opener or a step included, and nothing
    /// fresh beside it.
    private var showsNumbers: Bool {
        let input = pointer.input
        return input.pressedModifiers.contains(.command)
            && input.pressedModifiers
                .subtracting(input.staleModifiers)
                .subtracting(.command).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ViewLine(
                selected: shownChip,
                inset: DesktopsGeometry.rowInset
            ) {
                HStack(spacing: 6) {
                    ForEach(state.lineups, id: \.name) { lineup in
                        chip(lineup).id(lineup.name)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            PanelDivider()
        }
        .frame(height: DesktopsGeometry.stripHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("lineups.title", "Lineups"))
    }

    /// The chip kept in view: the selected one, else the current one.
    private var shownChip: String? {
        state.strip?.lineup
            ?? state.lineups.first(where: \.isCurrent)?.name
    }

    private func chip(_ lineup: DesktopOverview.Lineup) -> some View {
        let number = state.number(of: lineup)
        let isSelected = state.strip?.lineup == lineup.name
        let target = JumpHover.lineup(lineup.name)
        return ViewChip(
            face: ViewChip.Face(lineup, number: number),
            number: number,
            isSelected: isSelected,
            isLifted: pointer.lifts(
                target,
                selected: isSelected,
                clickable: lineup.block == nil && !state.isCarrying
            ),
            isDimmed: state.isCarrying,
            showsNumber: showsNumbers,
            onActivate: { onShow(lineup.name) },
            onHover: { pointer.onHover(target) },
            onHoverEnd: { pointer.onHoverEnd(target) }
        )
    }
}

extension ViewChip.Face {
    /// A lineup's face: greyed with its reason where it cannot show.
    @MainActor
    init(_ lineup: DesktopOverview.Lineup, number: Int?) {
        self.init(
            name: lineup.name,
            isCurrent: lineup.isCurrent,
            isApplicable: lineup.block == nil,
            isTemporary: lineup.isTemporary,
            refusal: lineup.block.map(DesktopsText.lineupReason),
            spoken: DesktopsText.spoken(lineup),
            hint: number.map { LayoutPickText.chordHint("⌘\($0)") } ?? ""
        )
    }
}
