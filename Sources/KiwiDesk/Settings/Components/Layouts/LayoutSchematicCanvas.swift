import SwiftUI

/// Schematic preview canvas drawing one mini-screen (#753). It holds no
/// words: `LayoutSchematicView.caption` stands beside the picture.
struct SchematicCanvas<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    let axLabel: String
    @Environment(\.schematicPalette) private var palette
    @Environment(\.schematicFillsWell) private var fillsWell
    @ViewBuilder let content: Content

    var body: some View {
        if fillsWell { well } else { framed }
    }

    /// The schematic as a bars tile's well (#2737): the well is the
    /// screen, so no frame, and its size is the well's.
    private var well: some View {
        content
            .padding(LayoutSchematic.inset)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement()
            .accessibilityLabel(axLabel)
    }

    private var framed: some View {
        screen
            .accessibilityElement()
            .accessibilityLabel(axLabel)
            .frame(maxWidth: .infinity)
    }

    /// Bordered mini-screen frame. THE CLIP DOES NOT CROP WHERE A
    /// READER ASSUMES, and this is where that is written down:
    /// content is padded by `LayoutSchematic.inset` and only then
    /// clipped at the border, so a shape left to the clip still
    /// bleeds into the inset band — a schematic that must not draw
    /// there skips the drawing instead (#753). Prose in gui-pictures.md,
    /// `docs/ui-patterns.md` and design-decisions CITES THIS SITE
    /// rather than restating the mechanism.
    private var screen: some View {
        ZStack {
            content
                .padding(LayoutSchematic.inset)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(
                    palette?.frame
                        ?? SettingsTheme.ink2.opacity(0.6)
                )
        }
        .frame(width: width, height: height)
    }
}

private struct SchematicFillsWellKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether a schematic fills a bars tile's well rather than
    /// drawing its own mini-screen (Simple's Space cards, #2777).
    /// One writer, `SimpleSpacePicture` (`SimplePreviewTests` ▸
    /// `fillsWellHasOneWriter`).
    var schematicFillsWell: Bool {
        get { self[SchematicFillsWellKey.self] }
        set { self[SchematicFillsWellKey.self] = newValue }
    }
}
