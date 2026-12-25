import KiwiDeskCore
import SwiftUI

/// Hover-driven chip behind a borderless control: a rest fill, a
/// hover lift and, for a text button chip, a constant edge.
private struct HoverChip: ViewModifier {
    @State private var hovering = false
    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    var rest: Color
    var hover: Color
    var edge: Color?
    var cornerRadius: CGFloat
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(hovering && isEnabled ? hover : rest)
            )
            .overlay {
                if let edge {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(edge, lineWidth: 1)
                }
            }
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: hovering
            )
            .onHover { hovering = isEnabled && $0 }
            .onChange(of: isEnabled) { _, now in
                if !now { hovering = false }
            }
    }
}

extension View {
    /// The button chip tier by default: rest and hover fills from
    /// the chip tokens and the text button chip's edge (#2047).
    /// The icon and row tiers pass their own.
    func hoverHighlight(
        rest: Color = SettingsTheme.chipRest,
        hover: Color = SettingsTheme.chipHover,
        edge: Color? = SettingsTheme.chipEdge,
        cornerRadius: CGFloat = 6,
        padding: CGFloat = 4
    ) -> some View {
        modifier(
            HoverChip(
                rest: rest,
                hover: hover,
                edge: edge,
                cornerRadius: cornerRadius,
                padding: padding
            )
        )
    }

    /// The hover chip of a glyph-only icon control, its glyph in
    /// `ink2` (#1393; the accent is a control FILL's). At a row's end
    /// it rests at nothing, the row framing it; `resting` keeps the
    /// rest fill for a glyph or a short word standing alone beside
    /// text, which nothing else marks as a button.
    func iconHoverChip(
        resting: Bool = false,
        cornerRadius: CGFloat = 4,
        padding: CGFloat = 2
    ) -> some View {
        tint(SettingsTheme.ink2)
            .hoverHighlight(
                rest: resting ? SettingsTheme.chipRest : .clear,
                hover: SettingsTheme.chipHover,
                edge: nil,
                cornerRadius: cornerRadius,
                padding: padding
            )
    }

    /// Complete affordance for icon buttons with hover chip, tooltip, and
    /// accessibility label.
    func iconButtonAffordance(
        _ label: String,
        resting: Bool = false,
        cornerRadius: CGFloat = 4,
        padding: CGFloat = 2
    ) -> some View {
        iconHoverChip(
            resting: resting,
            cornerRadius: cornerRadius,
            padding: padding
        )
        .help(label)
        .accessibilityLabel(label)
    }

    /// The lift of a borderless value-menu or popover trigger: rests
    /// at nothing and lifts to the chip's hover fill around the
    /// label, the menu itself staying native. Applied OUTSIDE a
    /// `Menu`, whose borderless label AppKit flattens.
    func menuTriggerHover() -> some View {
        hoverHighlight(
            rest: .clear,
            hover: SettingsTheme.chipHover,
            edge: nil,
            cornerRadius: 5,
            padding: SettingsMetrics.menuHoverPadding
        )
    }

    /// Hover highlight for full-width row buttons: rests at
    /// nothing and lifts one `chipRest` step (#956, #2047).
    /// `lifts: false` holds a row whose click changes nothing —
    /// a selected one — flat.
    func rowHoverHighlight(
        lifts: Bool = true,
        cornerRadius: CGFloat = 5,
        padding: CGFloat = 0
    ) -> some View {
        hoverHighlight(
            rest: .clear,
            hover: lifts ? SettingsTheme.chipRest : .clear,
            edge: nil,
            cornerRadius: cornerRadius,
            padding: padding
        )
    }
}
