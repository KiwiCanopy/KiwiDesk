import KiwiDeskCore
import SwiftUI

/// The live picture at the head of Colors & glass (#4152 ▸ Ruling
/// 13): the draft's shelf over its windows and a KiwiHub plate, so
/// the Fill, Liquid Glass, the fade and the sheen show as they are
/// set. A drawing, never live glass, so it renders headlessly.
struct ColorsScene: View {
    let settings: TilingSettings
    /// The card's one read of macOS's Reduce transparency.
    let reduceTransparency: Bool
    let increaseContrast: Bool

    var body: some View {
        PaletteSceneThumbnail(
            palette: ColorPalette(
                name: "",
                colors: ColorPaletteKeys.extract(from: settings)
            ),
            scene: .panel(
                PaletteSceneFinish(
                    settings: settings,
                    reduceTransparency: reduceTransparency,
                    increaseContrast: increaseContrast
                )
            ),
            drawsBorder: settings.kiwishelf.border,
            drawsSheen: settings.borderStyle.sheen
        )
        .clipShape(plate)
        .deskPlate(settings, in: plate)
        // Every fact in it is the spoken value of a row below.
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var plate: RoundedRectangle {
        RoundedRectangle(cornerRadius: SettingsTheme.panelPlateRadius)
    }
}

/// What the scene's shelf and its KiwiHub plate are filled with,
/// each from its own Liquid Glass leaf.
struct PaletteSceneFinish: Equatable {
    enum Ground: Equatable {
        /// No Fill and no glass: the items stand on the desk.
        case bare
        /// The Fill flat, opaque under Reduce transparency.
        case flat(opaque: Bool)
        /// Glass, under the Fill's fade where it has a colour.
        case glass(GlassPaint?)
        /// The system material a plate wears without glass, under
        /// the Fill while it is tinted.
        case material(FrostFill?)
    }

    var shelf = Ground.flat(opaque: false)
    var hub = Ground.material(nil)
}

extension PaletteSceneFinish {
    @MainActor
    init(
        settings: TilingSettings,
        reduceTransparency: Bool,
        increaseContrast: Bool
    ) {
        let kiwishelf = settings.kiwishelf
        if kiwishelf.glassEnabled, !reduceTransparency {
            shelf = .glass(
                GlassTint.paint(
                    kiwishelf.glassFill,
                    edge: .top,
                    reduceTransparency: reduceTransparency
                )
            )
        } else {
            shelf =
                kiwishelf.hasFill
                ? .flat(opaque: reduceTransparency) : .bare
        }
        let panel = PanelGlass(settings: settings)
        let ground = panel.ground(reduceTransparency: reduceTransparency)
        switch ground {
        case .glass:
            hub = .glass(
                panel.paint(on: ground, increaseContrast: increaseContrast)
            )
        case .frost(let fill): hub = .material(fill)
        case .untinted:
            hub =
                panel.glassDrawn(reduceTransparency: reduceTransparency)
                ? .glass(nil) : .material(nil)
        }
    }
}
