import KiwiDeskCore

/// What Return picks from the search: the first result drawn, the
/// special results leading the two grids (#4152).
extension IconPicker {
    static func firstResult(_ search: String, symbolsOnly: Bool) -> String? {
        let query = search.trimmed
        guard !query.isEmpty else { return nil }
        if takesText(query, symbolsOnly: symbolsOnly)
            || isUnlistedSymbol(query)
        {
            return query
        }
        let lists =
            symbolsOnly
            ? [IconCatalog.symbols] : [IconCatalog.symbols, IconCatalog.emoji]
        return lists.joined().first { $0.matches(query) }?.glyph
    }

    nonisolated static func takesText(
        _ query: String,
        symbolsOnly: Bool
    ) -> Bool {
        query.count == 1 && !symbolsOnly
    }

    static func isUnlistedSymbol(_ query: String) -> Bool {
        KiwiCore.iconIsSymbol(query)
            && !IconCatalog.symbols.contains { $0.glyph == query }
    }
}
