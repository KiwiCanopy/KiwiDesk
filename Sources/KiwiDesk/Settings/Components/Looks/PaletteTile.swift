import KiwiDeskCore
import SwiftUI

/// Palette tile container (#757).
struct PaletteTile<Plate: View>: View {
    let name: String
    var caption: String?
    var isApplied = false
    /// A word trailing the name while applied — a look live in
    /// other colors (#1752) — drawn only, `appliedSpoken` saying it.
    var note: String?
    /// What the checkmark announces in place of "Applied".
    var appliedSpoken: String?
    var dashed = false
    /// Lines the caption wraps to, reserved so a row of tiles
    /// ends level; zero draws no caption line at all.
    var captionLines = 1
    /// A plate in a desktop's 16:10 at the tile's width, for the
    /// Looks shelf (#4152 ▸ Ruling 13); otherwise `plateHeight`.
    var desktopPlate = false
    /// False keeps the hover edge and drops the rise: the setup tour
    /// sits on `page` in scrollers with no room for one (#3042).
    var rises = true
    /// The pointer as a host reads it over the tile and whatever it
    /// lays on top; nil reads the tile's own hover.
    var pointerOver: Bool?
    @ViewBuilder var plate: () -> Plate
    @State private var hovered = false
    @Environment(\.isEnabled) private var isEnabled

    /// The plate's height matching `PaletteSceneThumbnail.baseHeight`.
    static var plateHeight: CGFloat {
        PaletteSceneThumbnail.baseHeight
    }

    /// The narrowest a shelf's grid makes a tile: a bundled look's
    /// caption is whole on its two lines there (`LookCardFitTests`).
    static var minimum: CGFloat { 132 }

    /// Derived inset maintaining concentric corner radii.
    static var inset: CGFloat {
        SettingsTheme.disclosureRadius
            - PaletteSceneThumbnail.plateRadius
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            sizedPlate
            nameLine
            if captionLines > 0 {
                Text(caption ?? " ")
                    .font(.caption2)
                    .foregroundStyle(SettingsTheme.ink3)
                    .lineLimit(captionLines, reservesSpace: true)
            }
        }
        .padding(Self.inset)
        .frame(maxWidth: .infinity)
        .overlay(frame)
        .overlay(
            SelectionStroke(
                selected: isApplied,
                shape: RoundedRectangle(
                    cornerRadius: SettingsTheme.disclosureRadius
                ),
                style: SettingsTheme.accent,
                lineWidth: SettingsTheme.paletteCardStrokeApplied
            )
        )
        .hoverRise(
            risen && rises,
            in: RoundedRectangle(
                cornerRadius: SettingsTheme.disclosureRadius
            )
        )
        .onHover { hovered = $0 }
    }

    @ViewBuilder private var sizedPlate: some View {
        if desktopPlate {
            Color.clear
                .aspectRatio(
                    HomeCardBarsTile.screenAspect,
                    contentMode: .fit
                )
                .overlay { plate() }
        } else {
            plate().frame(height: Self.plateHeight)
        }
    }

    /// The applied tile, whose click changes nothing, stays flat
    /// (owner, 2026-10-17).
    private var risen: Bool {
        (pointerOver ?? hovered) && isEnabled && !isApplied
    }

    /// Leading checkmark indicator for active palette
    /// (`ColorField`, `FitGapsAction`, `LoginItemCard`).
    private var nameLine: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(SettingsTheme.ink)
                .opacity(isApplied ? 1 : 0)
                .selectionFade(isApplied)
                .accessibilityLabel(
                    appliedSpoken ?? L("palettes.applied", "Applied")
                )
                .accessibilityHidden(!isApplied)
                .frame(width: 10)
            Text(name)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink)
                .lineLimit(1)
                .layoutPriority(1)
            if let note {
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(SettingsTheme.ink3)
                    .lineLimit(1)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
        }
    }

    private var frame: some View {
        RoundedRectangle(
            cornerRadius: SettingsTheme.disclosureRadius
        )
        .strokeBorder(
            risen ? SettingsTheme.hoverEdge : SettingsTheme.hairline,
            style: StrokeStyle(
                lineWidth: risen
                    ? SettingsTheme.hoverEdgeStroke
                    : SettingsTheme.paletteCardStroke,
                dash: dashed ? [4] : []
            )
        )
    }
}
