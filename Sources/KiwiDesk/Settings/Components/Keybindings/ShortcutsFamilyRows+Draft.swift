import KiwiDeskCore

extension ShortcutsFamilyRows {
    /// Family-to-rows expansion built from the draft, for the
    /// Shortcuts page and Simple's cards alike (#2737). The Desktop
    /// list reads EVERY layer's bindings, not `layer`'s: a row
    /// existing only while its layer is selected would vanish from
    /// under the duplicate block's "Go to", which may point into
    /// another layer.
    @MainActor static func ofDraft(
        _ model: SettingsModel,
        layer: String
    ) -> ShortcutsFamilyRows {
        let bindings = model.config.layers.flatMap(\.bindings)
        // A row cleared in the draft stays until Save (#4233).
        let saved = model.cleanConfig.layers.flatMap(\.bindings)
        let lineups = model.shortcutLineups
        return ShortcutsFamilyRows(
            spaces: model.config.spaces,
            icons: model.config.settings.spaceIcons,
            liveOnly: model.liveOnlyShortcutSpaces,
            desktops: KeybindingCatalog.desktopOffer(
                live: model.desktops.bindable,
                bindings: bindings + saved,
                landings: model.desktops.landings,
                movable: model.canMoveToDesktops
            ),
            resizeStep: Int(model.config.settings.resizeStep),
            layerNames: model.config.layers.map(\.name),
            layerIcons: KeyLayer.icons(of: model.config.layers),
            currentLayer: layer,
            lenses: KeybindingCatalog.lensOffer(
                stored: model.draftLenses.map(\.name),
                bindings: bindings
            ),
            lineups: lineups.map(\.name),
            lineupIcons: lineups.icons,
            lineupSteps: KeybindingCatalog.offersLineupSteps(
                lineups: lineups.map(\.name),
                bindings: bindings
            ),
            lineupMoves: KeybindingCatalog.boundLineupMoves(
                bindings + saved
            ),
            newLineupGap: ShortcutGap(model.lineupAreaRefusal)
        )
    }
}
