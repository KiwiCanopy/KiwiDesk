import KiwiDeskCore

/// The Space overview's words (#4528). What KiwiHub's Spaces side says
/// too comes from `DesktopsText`.
@MainActor
enum SpaceOverviewText {
    static var title: String {
        L("space_overview.title", "Space overview")
    }

    static var noMatch: String {
        L("jump.empty.no_match", "No open windows match")
    }

    /// The selected match among all: "1 of 3".
    static func count(_ number: Int, of all: Int) -> String {
        L("space_overview.search.count", "%1$d of %2$d", number, all)
    }

    static var jump: String { L("space_overview.line.jump", "Jump") }
    static var search: String {
        L("space_overview.line.search", "Type to search")
    }
    static var close: String { L("space_overview.line.close", "Close") }

    /// The bar menu's words for the same act.
    static var newSpace: String { L("bar.menu.new_space", "New Space") }

    /// Leads to macOS's permission, never allows it itself.
    static var showPreviews: String {
        L("space_overview.line.show_previews", "Show live previews…")
    }

    /// After ⌃⌘↩, which also shows the lineup named.
    static func jumpShowing(_ lineup: String) -> String {
        L("space_overview.line.jump_lineup", "Jump & show %1$@", lineup)
    }

    // MARK: VoiceOver

    /// The selection, spoken as it moves.
    static func spoken(_ model: SpaceOverviewModel) -> String? {
        guard let space = model.selectedSpace else { return nil }
        let place = name(of: space, in: model)
        guard let id = model.selection?.window,
            let window = space.window(id)
        else { return place }
        let words = [DesktopsText.title(of: window.info), place]
        guard let count = model.matchCount else {
            return words.joined(separator: ", ")
        }
        return (words + [Self.count(count.number, of: count.of)])
            .joined(separator: ", ")
    }

    /// A Space by name, with what its chip shows by looks.
    static func name(
        of space: SpaceOverviewSpace,
        in model: SpaceOverviewModel
    ) -> String {
        var words = [DesktopsText.space(space.id)]
        if space.line.isShown {
            words.append(L("space_overview.ax.shown", "shown now"))
        }
        if space.line.marker == .temporary {
            words.append(L("space_overview.ax.temporary", "temporary"))
        }
        if space.windows.isEmpty { words.append(DesktopsText.empty) }
        return words.joined(separator: ", ")
    }
}
