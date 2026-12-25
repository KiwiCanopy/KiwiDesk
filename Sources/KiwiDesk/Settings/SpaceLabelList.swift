import KiwiDeskCore

/// The Spaces a bar picture draws and what it draws for each.
@MainActor
enum SpaceLabelList {
    /// Each Space's label as the bar draws it — Core's own
    /// ladder, never a reading of a picture's own (#1538,
    /// #1535). A layout label reads the DRAFT's modes, so a
    /// temporary layout the bar shows is not drawn (#1179).
    static func glyphs(of config: GuiConfig) -> [SpaceGlyph] {
        let label = config.settings.spaceBarStyle.itemLabel
        return spaces(of: config).map { id, mode in
            KiwiCore.spaceBarLabel(
                identifier: KiwiCore.spaceIdentifier(
                    id: id,
                    icon: config.settings.spaceIcons[id]
                ),
                mode: mode,
                label: label
            )
        }
    }

    /// The Spaces `glyphs` draws, in order, with their modes: the
    /// one list a reader indexing those labels takes.
    static func spaces(
        of config: GuiConfig
    ) -> [(id: SpaceID, mode: LayoutMode)] {
        let modes = config.modes(for: config.spaces)
        return config.spaces.compactMap { id in
            modes[id].map { (id, $0) }
        }
    }
}
