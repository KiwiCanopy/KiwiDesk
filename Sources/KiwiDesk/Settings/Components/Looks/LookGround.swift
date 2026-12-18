import KiwiDeskCore
import SwiftUI

/// A look's ground (#3927): its shelf colour sinking toward the
/// night, lit in its focus colour from the top left and at half
/// strength from the lower right, and over that a shipped look's
/// own pattern. The look tile draws it, and the look picker draws
/// it as the backdrop of a look with no picture (#3038).
struct LookGround: View {
    /// All it reads of the settings, so a drawing kept for these and
    /// the pattern never goes stale (`LookPickerGrounds`).
    let inks: LookGroundInks
    /// The shipped look's pattern; nil draws the light alone.
    let pattern: LookPattern?
    var stage: Stage = .plate

    init(
        settings: TilingSettings,
        pattern: LookPattern?,
        stage: Stage = .plate
    ) {
        inks = LookGroundInks(settings)
        self.pattern = pattern
        self.stage = stage
    }

    /// Where the ground draws: a tile or card, whose windows stand
    /// in the middle, the look picker's live full-screen backdrop, or
    /// the same as a picture: a wallpaper file or that backdrop's
    /// smooth one.
    enum Stage: Equatable {
        case plate, backdrop, wallpaper
        /// The look picker's card, whose pattern or picture stands
        /// behind it: the light alone, on a ground as light or dark as
        /// what it stands on.
        case card(onLight: Bool)
    }

    var body: some View {
        Canvas(opaque: true) { context, size in
            Self.light(
                context,
                size,
                inks,
                share: lightShare
            )
            let pen = LookPatternPen(
                context: context,
                size: size,
                inks: inks,
                stage: stage
            )
            switch stage {
            case .card(let onLight): if onLight { pen.daylight() }
            case .plate, .backdrop, .wallpaper: pattern?.draw(with: pen)
            }
        }
        .clipped()
    }

    /// The main light's share at its centre. A picture's windows
    /// stand in a quiet tone of their own; the card's are the desk's
    /// and may stand right under the light, so it is weaker; a saved
    /// look's backdrop is the light alone.
    private var lightShare: Double {
        switch stage {
        case .plate: 0.5
        case .card: 0.3
        case .backdrop, .wallpaper: pattern == nil ? 0.8 : 0.5
        }
    }

    private static func light(
        _ context: GraphicsContext,
        _ size: CGSize,
        _ inks: LookGroundInks,
        share light: Double
    ) {
        let whole = Path(CGRect(origin: .zero, size: size))
        let far = CGPoint(x: size.width, y: size.height)
        let accent = Color(kiwiHex: inks.accent)
        context.fill(
            whole,
            with: .linearGradient(
                Gradient(colors: [
                    Color(kiwiHex: inks.base), Color(kiwiHex: inks.deep),
                ]),
                startPoint: .zero,
                endPoint: far
            )
        )
        for (centre, share, reach) in [
            (CGPoint(x: size.width * 0.12, y: 0), light, 0.62),
            (far, light / 2, 0.5),
        ] {
            context.fill(
                whole,
                with: .radialGradient(
                    Gradient(colors: [
                        accent.opacity(share), accent.opacity(0),
                    ]),
                    center: centre,
                    startRadius: 0,
                    endRadius: size.width * reach
                )
            )
        }
    }

    /// The tone the ground fades to where the focused window stands,
    /// which keeps the ring 3:1 (`LookDesk`).
    static func quiet(
        _ settings: TilingSettings,
        _ pattern: LookPattern?
    ) -> Color {
        let inks = LookGroundInks(settings)
        return Color(kiwiHex: pattern?.quiet(inks) ?? inks.base)
    }
}
