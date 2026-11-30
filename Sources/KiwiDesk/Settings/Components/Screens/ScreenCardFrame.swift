import SwiftUI

/// One screen's card as the Screens picture draws it: the plate,
/// the outline, the main screen's glow and the rise under the
/// pointer, around `content` (#678, #758). Draft-free, so the Screens
/// page and the New Screen Setup window draw one card (#3648 ▸
/// owner, 2026-11-30).
struct ScreenCardFrame<Content: View>: View {
    let size: CGSize
    let isMain: Bool
    /// The pointer lifts the card (#3042).
    let risen: Bool
    /// The card's own edge answers the pointer; a split card's
    /// panes take it instead.
    let edgeHovers: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(
                width: size.width,
                height: size.height,
                alignment: .topLeading
            )
            .background(plate)
            .overlay(border)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            // Main screen accent glow (#758, ui-designer 2026-08-09).
            .compositingGroup()
            .shadow(
                color: isMain
                    ? SettingsTheme.accent.opacity(0.55)
                    : .clear,
                radius: isMain ? 6 : 0
            )
            .hoverRise(risen, in: RoundedRectangle(cornerRadius: 6))
    }

    private var plate: some View {
        RoundedRectangle(cornerRadius: 6)
            // The soft green, not the white card surface (owner,
            // 2026-08-09 — the prototype's own colouring).
            .fill(SettingsTheme.sunken)
            .shadow(radius: 0.5, y: 0.5)
    }

    private var border: some View {
        RoundedRectangle(cornerRadius: 6)
            .strokeBorder(
                edgeHovers
                    ? SettingsTheme.hoverEdge
                    : SettingsTheme.ink3.opacity(0.5),
                lineWidth: edgeHovers
                    ? SettingsTheme.hoverEdgeStroke
                    : SettingsTheme.screenCardStroke
            )
    }
}
