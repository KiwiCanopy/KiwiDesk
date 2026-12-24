import KiwiDeskCore
import SwiftUI

/// The live scene's drawing (#793, #4152 ▸ Ruling 13), every drawn
/// role at once (`PaletteSceneRoles`): one shelf over a row of three
/// windows and a KiwiHub plate. Two hard-edged discs stand behind
/// them, since glass shows nothing over a flat ground.
extension PaletteSceneThumbnail {
    /// The scene's one measure sheet, in points.
    enum Panel {
        static let inset: CGFloat = 10
        static let gap: CGFloat = 10
        static let shelf: CGFloat = 22
        static let shelfRadius: CGFloat = 7
        static let tileRadius: CGFloat = 6
        /// How far a disc's edge spreads under the glass.
        static let blur: CGFloat = 11

        /// What the two rows, their gap and the insets leave the
        /// windows.
        static var tile: CGFloat {
            SettingsMetrics.colorsSceneHeight - 2 * inset - gap - shelf
        }
    }

    func panelScene(_ finish: PaletteSceneFinish) -> some View {
        ZStack {
            desk(softened: false)
            if case .glass = finish.shelf { frosted { shelfMask } }
            if case .glass = finish.hub { frosted { hubMask } }
            VStack(spacing: Panel.gap) {
                shelfStrip(finish.shelf)
                HStack(spacing: Panel.gap) {
                    windowTile(
                        ring: sheened("border.focused_color"),
                        ringWidth: 3,
                        mark: color("sticky.color"),
                        symbol: StickyStyle.symbolName(for: .global)
                    )
                    windowTile(
                        ring: AnyShapeStyle(color("border.unfocused_color")),
                        ringWidth: 1.5,
                        mark: color("floating.color"),
                        symbol: FloatingStyle.symbolName
                    )
                    pocketTile
                    hubTile(finish.hub)
                }
            }
            .padding(Panel.inset)
        }
    }

    // MARK: - The desk and the glass over it

    /// The desk plate with a disc behind the shelf's trailing third
    /// and one behind the KiwiHub plate, `softened` as glass shows
    /// them: drawn, since `.blur` tears in `ImageRenderer` and never
    /// reaches a cached bitmap.
    private func desk(softened: Bool) -> some View {
        GeometryReader { room in
            let size = room.size
            ZStack {
                (plate ?? .unresolved).base
                disc(
                    color("border.focused_color").opacity(0.4),
                    radius: 32,
                    softened: softened
                )
                .position(x: size.width * 0.72, y: 18)
                disc(
                    color("space_bar.focused_item_color").opacity(0.25),
                    radius: 29,
                    softened: softened
                )
                .position(x: size.width * 0.95, y: size.height * 0.62)
            }
        }
    }

    private func disc(
        _ color: Color,
        radius: CGFloat,
        softened: Bool
    ) -> some View {
        let spread = softened ? Panel.blur : 0
        let paint =
            softened
            ? AnyShapeStyle(
                RadialGradient(
                    colors: [color, color.opacity(0)],
                    center: .center,
                    startRadius: radius - spread,
                    endRadius: radius + spread
                )
            ) : AnyShapeStyle(color)
        return Circle()
            .fill(paint)
            .frame(
                width: 2 * (radius + spread),
                height: 2 * (radius + spread)
            )
    }

    /// The desk again, softened, inside `shape` alone.
    private func frosted(
        @ViewBuilder _ shape: () -> some View
    ) -> some View {
        desk(softened: true)
            .overlay((plate ?? .unresolved).ink.opacity(0.1))
            .mask { shape().padding(Panel.inset) }
    }

    private var shelfMask: some View {
        VStack(spacing: Panel.gap) {
            shelfShape.frame(height: Panel.shelf)
            Color.clear
        }
    }

    private var hubMask: some View {
        VStack(spacing: Panel.gap) {
            Color.clear.frame(height: Panel.shelf)
            HStack(spacing: Panel.gap) {
                ForEach(0..<3, id: \.self) { _ in Color.clear }
                tileShape
            }
        }
    }

    private var shelfShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Panel.shelfRadius)
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Panel.tileRadius)
    }

    /// `ground` in `shape`; glass draws the Fill's fade alone, over
    /// the softened desk beneath.
    @ViewBuilder private func fill(
        _ ground: PaletteSceneFinish.Ground,
        in shape: RoundedRectangle
    ) -> some View {
        switch ground {
        case .bare: shape.fill(.clear)
        case .flat(let opaque):
            shape.fill(
                opaque
                    ? Color(
                        kiwiHex: LookGroundInks.opaque(
                            hex("kiwishelf.fill_color")
                        )
                    )
                    : color("kiwishelf.fill_color")
            )
        case .glass(let paint):
            if let paint {
                shape.fill(paint.gradient)
            } else {
                shape.fill(.clear)
            }
        case .material(let fill):
            shape.fill(SettingsTheme.card)
                .overlay { fill.map { shape.fill($0.color) } }
        }
    }

    // MARK: - The shelf

    /// Both bars draw the shelf's one set (#1517), so one strip
    /// stands for them; an idle item is its item colour at the idle
    /// alpha.
    private func shelfStrip(
        _ ground: PaletteSceneFinish.Ground
    ) -> some View {
        fill(ground, in: shelfShape)
            .overlay {
                if borderRim != nil {
                    shelfShape.strokeBorder(
                        sheened("kiwishelf.border_color"),
                        lineWidth: 1.5
                    )
                }
            }
            .frame(height: Panel.shelf)
            .overlay {
                HStack(spacing: 7) {
                    item(idleInk)
                    item(
                        color("kiwishelf.active_item_color"),
                        highlight: sheened("kiwishelf.highlight_color")
                    )
                    .overlay(alignment: .topTrailing) {
                        badge(
                            color("kiwishelf.group_badge_color"),
                            ink: color("kiwishelf.group_badge_text_color")
                        )
                    }
                    Spacer(minLength: 0)
                    // The front-app segment, wearing its own
                    // indicator (#1856).
                    item(
                        color("space_bar.focused_item_color"),
                        highlight: sheened(
                            "space_bar.focused_highlight_color"
                        ),
                        width: 44
                    )
                }
                .padding(.horizontal, 8)
            }
    }

    /// The idle ink both bars draw, from the one home the live
    /// bar reads (`KiwiShelf.idleItemColor`).
    private var idleInk: Color {
        var shelf = KiwiShelf()
        shelf.itemColor =
            palette.colors["kiwishelf.item_color"] ?? shelf.itemColor
        return Color(kiwiHex: shelf.idleItemColor)
    }

    private func item(
        _ fill: Color,
        highlight: AnyShapeStyle? = nil,
        width: CGFloat = 22
    ) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(fill)
            .frame(width: width, height: 10)
            .padding(1.5)
            .overlay {
                if let highlight {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(highlight, lineWidth: 1.5)
                }
            }
    }

    private func badge(_ fill: Color, ink: Color) -> some View {
        Circle()
            .fill(fill)
            .frame(width: 8, height: 8)
            .overlay(Circle().fill(ink).frame(width: 3, height: 3))
            .offset(x: 3, y: -3)
    }

    // MARK: - The windows and the KiwiHub plate

    private func windowTile(
        ring: AnyShapeStyle,
        ringWidth: CGFloat,
        mark: Color,
        symbol: String?
    ) -> some View {
        tileShape
            .fill((plate ?? .unresolved).ink.opacity(0.12))
            .overlay(tileShape.strokeBorder(ring, lineWidth: ringWidth))
            .overlay(alignment: .topLeading) {
                if let symbol {
                    GlyphImage(symbol)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(mark)
                        .padding(7)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: Panel.tile)
    }

    /// A window wearing the pocket mark in the palette's pocket
    /// colour (#2671), drawn by `PocketMark` as the window's is.
    private var pocketTile: some View {
        windowTile(
            ring: AnyShapeStyle(color("border.unfocused_color")),
            ringWidth: 1.5,
            mark: .clear,
            symbol: nil
        )
        .overlay(alignment: .topLeading) {
            Image(
                nsImage: PocketMark.mark.image(
                    size: 15,
                    hex: hex("pocket.color")
                )
            )
            .padding(6)
        }
    }

    /// The KiwiHub plate's text: over the Fill the shelf's own item
    /// ink, which is picked to read on it.
    private func hubInk(_ ground: PaletteSceneFinish.Ground) -> Color {
        switch ground {
        case .glass(nil), .material(nil): SettingsTheme.ink3
        case .bare, .flat, .glass, .material:
            color("kiwishelf.item_color")
        }
    }

    /// KiwiHub's plate, for the Tint switch: a search field over two
    /// result lines.
    private func hubTile(
        _ ground: PaletteSceneFinish.Ground
    ) -> some View {
        let ink = (plate ?? .unresolved).ink
        let text = hubInk(ground)
        return fill(ground, in: tileShape)
            .overlay(tileShape.strokeBorder(ink.opacity(0.25)))
            .overlay {
                VStack(alignment: .leading, spacing: 5) {
                    Capsule().fill(text.opacity(0.5))
                        .frame(height: 9)
                    ForEach([0.8, 0.55], id: \.self) { share in
                        Capsule().fill(text.opacity(0.35))
                            .frame(height: 4)
                            .scaleEffect(x: share, anchor: .leading)
                    }
                }
                .padding(.horizontal, 9)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Panel.tile)
    }
}
