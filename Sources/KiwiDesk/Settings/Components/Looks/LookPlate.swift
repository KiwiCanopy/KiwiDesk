import KiwiDeskCore
import SwiftUI

/// A look's picture (#1740): a desk in the look — its bars with
/// Finder, Safari and Mail, three windows at its gaps, the focused
/// one in its ring — on its own ground (`LookGround`). The look tile,
/// Simple's Look line, onboarding and `kiwidesk preview` draw it;
/// headless, per gui-cli.md ▸ The CLI's local verbs.
struct LookPlate: View {
    /// The draft with the look painted on.
    let settings: TilingSettings
    let spaceLabels: [SpaceGlyph]
    /// The shipped look's drawn ground (#3927); nil draws the light.
    /// No default, so every host decides.
    let pattern: LookPattern?
    /// Where the picture is shown: a tile, or the gallery's PNG.
    var size = Size.tile
    /// The look's own wallpaper, drawn as the ground (#3478).
    var picture: LookPicture?

    /// The gallery draws on a taller canvas, so its bars take a
    /// desk's share at their font's own size, and alone stands the
    /// pocket, which a tile has no room for.
    enum Size: CaseIterable {
        /// Simple, the tour and the share sheet.
        case tile
        /// The Looks shelf's 16:10 tile (#4152 ▸ Ruling 13), which
        /// fills the plate its column gives it.
        case desktop
        case gallery

        /// The canvas height; a `.desktop` one is its narrowest
        /// column's, the unit its insets and shadows scale by.
        @MainActor var height: CGFloat {
            PaletteSceneThumbnail.baseHeight * desk
        }
        /// The desk's own geometry — gaps, the ring, the pocket —
        /// grows with the canvas; the bars keep their font's size.
        var desk: CGFloat {
            switch self {
            case .tile: 1
            case .desktop: 82.0 / 72
            case .gallery: 2
            }
        }
        /// The bars' scale on the picture: smaller than the Bars
        /// card's, so both bars and the pocket fit the width.
        var barScale: CGFloat {
            switch self {
            case .tile, .gallery: 0.62
            case .desktop: 0.7
            }
        }
        @MainActor var cornerRadius: CGFloat {
            switch self {
            case .tile, .desktop: PaletteSceneThumbnail.plateRadius
            case .gallery: PaletteSceneThumbnail.plateRadius * desk
            }
        }
        /// Room beside the windows, as a share of `height`.
        var sideRoom: CGFloat {
            switch self {
            case .tile, .desktop: 0.05
            case .gallery: 0.11
            }
        }
        var drawsPocket: Bool { self == .gallery }
        /// Nil fills the host's plate.
        @MainActor var fixedHeight: CGFloat? {
            self == .desktop ? nil : height
        }
    }

    var body: some View {
        ZStack {
            ground
            HomeCardBarsTile(
                settings: barSettings,
                pocketStands: pocketRest == .section,
                spaceCount: spaceLabels.count,
                scale: size.barScale,
                spaceLabels: spaceLabels,
                wellContent: AnyView(LookDesk(plate: self)),
                appArt: Self.appArt(settings.kiwishelf.iconSource),
                drawsChrome: false
            )
            .padding(2)
            .environment(
                \.schematicPalette,
                HomeCardPlate.darkPalette(settings)
            )
            if pocketRest == .mark {
                lonePocket
            }
        }
        .clipShape(
            RoundedRectangle(cornerRadius: size.cornerRadius)
        )
        .frame(height: size.fixedHeight)
        .frame(maxWidth: .infinity)
        // Hidden from VoiceOver, never from the pointer: the plate is
        // most of a card's Button label, so a click on it is the click.
        .accessibilityHidden(true)
    }

    /// The look's ground, shared with the look picker's backdrop
    /// (#3038).
    @ViewBuilder private var ground: some View {
        if let picture {
            Image(decorative: picture.image, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(minWidth: 0, maxWidth: .infinity)
                .frame(minHeight: 0, maxHeight: .infinity)
                .frame(height: size.fixedHeight)
                .clipped()
        } else {
            LookGround(settings: settings, pattern: pattern)
        }
    }

    /// The settings the bars draw from: the shelf colour nearly
    /// opaque, since a picture cannot blur the ground behind it as
    /// the live shelf does, and a pattern would run through the items.
    /// A Fill with no colour stays none (#2569).
    var barSettings: TilingSettings {
        let fill = settings.kiwishelf.fillColor
        guard settings.kiwishelf.hasFill,
            let alpha = HexColor.parse(fill)?.alpha, alpha < 0.92
        else { return settings }
        var solid = settings
        solid.kiwishelf.fillColor = LookGroundInks.opaque(fill) + "EB"
        return solid
    }

    /// The focused window's ring: the look's colour and sheen at
    /// its width through the shared remap (#786) and its corners;
    /// nothing while the draft draws no ring.
    func focusRing(_ shape: RoundedRectangle) -> some View {
        let border = settings.borderStyle
        return
            shape
            .strokeBorder(
                SheenPaint.style(
                    settings.borderStyle.focusedColor,
                    sheen: settings.borderStyle.sheen
                ),
                lineWidth: ringWidth
            )
            .opacity(border.enabled ? 1 : 0)
    }

    /// The ring's glow, drawn beneath the window so the paper
    /// covers what it casts inside.
    func focusGlow(_ shape: RoundedRectangle) -> some View {
        let border = settings.borderStyle
        return shape.fill(Color(kiwiHex: border.focusedColor))
            .shadow(
                color: Color(kiwiHex: border.focusedColor),
                radius: ringWidth * 1.5
            )
            .opacity(border.enabled && border.glow ? 1 : 0)
    }

    /// The ring's width on the picture, read through the one
    /// border remap.
    var ringWidth: CGFloat {
        BorderPreviewScale.width(
            settings.borderStyle.clampedWidth,
            to: 0.75...3
        ) * size.desk
    }
}
