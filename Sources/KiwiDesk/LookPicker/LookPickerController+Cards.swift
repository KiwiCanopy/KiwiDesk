import AppKit
import KiwiDeskCore

/// What one opening of the look picker draws (#3038): its cards, the
/// desk, bars and rings on each, and the backdrops behind them.
extension LookPickerController {
    /// The cards and the worn one's place, the picker opening on it.
    func cards() -> (entries: [LookPickerEntry], worn: Int?) {
        let current = core.unsavedWornLook()
        let worn = core.wornLibraryLook
        let saved = core.userLooks
        let copies = core.ownWallpaperCopies(among: saved, worn: worn)
        let entries = LookPickerEntry.cards(
            current: current,
            bundled: core.bundledLooks,
            saved: saved,
            copies: copies,
            awaitsSync: core.awaitsSync
        )
        guard current == nil else { return (entries, 0) }
        // A covered copy is worn on its shipped look's card (#3977).
        if let name = worn.flatMap({ copies.covered[$0.name] }) {
            let index = entries.firstIndex {
                $0.kind == .bundled && $0.look.name == name
            }
            return (entries, index)
        }
        return (entries, Self.wornIndex(of: worn, in: entries))
    }

    static func geometry(on screen: NSScreen) -> LookPickerGeometry {
        LookPickerGeometry(
            screen: screen.frame.size,
            menuBar: max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        )
    }

    func grounds(on screen: NSScreen) -> LookPickerGrounds {
        let geometry = Self.geometry(on: screen)
        let scale = screen.backingScaleFactor
        return LookPickerGrounds(
            measure: { entry, settings in
                LookPickerGroundDrawing.shade(
                    entry,
                    over: settings,
                    in: geometry
                )
            },
            draw: { entry, settings, shade in
                await LookPickerGroundDrawing.draw(
                    entry,
                    over: settings,
                    in: geometry,
                    scale: scale,
                    shade: shade
                )
            }
        )
    }

    /// Each card's desk wearing its look over `settings`, taken
    /// here and never in a view (#3719).
    func desks(
        for cards: [LookPickerEntry],
        over settings: TilingSettings
    ) -> [LookCardDesk?] {
        cards.map { core.lookCardDesk(wearing: $0.painted(over: settings)) }
    }

    /// Each card's shelf over its desk, the live bars' own views
    /// (#3777), each mapping its desk's screen.
    func shelves(
        for cards: [LookPickerEntry],
        on desks: [LookCardDesk?],
        _ settings: TilingSettings
    ) -> [LookCardShelfView?] {
        zip(cards, desks).map { card, desk in
            desk.flatMap {
                core.lookCardShelf(
                    on: $0,
                    wearing: card.painted(over: settings)
                )
            }
        }
    }

    /// Each card's rings over its desk, the live rings' own drawing
    /// (#3777).
    func rings(
        for cards: [LookPickerEntry],
        on desks: [LookCardDesk?],
        _ settings: TilingSettings
    ) -> [LookCardRingsView?] {
        zip(cards, desks).map { card, desk in
            desk.flatMap {
                core.lookCardRings(
                    on: $0,
                    wearing: card.painted(over: settings)
                )
            }
        }
    }

    /// `space`'s place among the Space Bar labels `config` draws,
    /// the list `BarsPanelPreview.spaceLabels` builds; -1 for a
    /// Space it draws no label for, such as a temporary one.
    static func labelIndex(of space: SpaceID?, in config: GuiConfig) -> Int {
        let labelled = BarsPanelPreview.labelledSpaces(of: config)
        return space.flatMap { id in
            labelled.firstIndex { $0.id == id }
        } ?? -1
    }

    /// The card whose look the desk wears, whole: a hand-edited
    /// library may hold a saved look of a bundled one's name.
    static func wornIndex(
        of worn: ShelfLook?,
        in entries: [LookPickerEntry]
    ) -> Int? {
        guard let worn else { return nil }
        return entries.firstIndex {
            $0.kind != .current && $0.look == worn
        }
    }
}
