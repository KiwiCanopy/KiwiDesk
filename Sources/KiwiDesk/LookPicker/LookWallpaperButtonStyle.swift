import SwiftUI

/// "Wear with Wallpaper"'s face (#4180 ▸ Ruling): the caption's ink
/// as a fill, none at rest, `hover` under the pointer and `pressed`
/// while held, under an edge no state moves. No animation, no scale
/// (docs/ui-patterns.md's button chip).
struct LookWallpaperButtonStyle: ButtonStyle {
    /// The pointer is over it while the picker browses (#3977's
    /// gate, read by the caller on every draw).
    let hovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(
            Face(
                fill: Self.fill(
                    pressed: configuration.isPressed,
                    hovered: hovered
                )
            )
        )
    }

    /// The fill's opacity of the caption's ink. A press shows only
    /// where a hover would, so a press that does nothing lifts nothing.
    /// One ladder in every mode: the label is the same ink, so a
    /// higher fill under Increase Contrast would lower its contrast.
    nonisolated static func fill(pressed: Bool, hovered: Bool) -> Double {
        guard hovered else { return 0 }
        return pressed ? pressedFill : hoverFill
    }

    nonisolated static let hoverFill = 0.22
    nonisolated static let pressedFill = 0.32
    nonisolated static let edge = 0.7

    /// The capsule drawn at one fill, apart from the press a
    /// `Configuration` carries, so a test can render each state.
    struct Face: ViewModifier {
        let fill: Double

        func body(content: Content) -> some View {
            content
                .background(.foreground.opacity(fill), in: Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        .foreground.opacity(LookWallpaperButtonStyle.edge)
                    )
                )
                .contentShape(Capsule())
        }
    }
}
