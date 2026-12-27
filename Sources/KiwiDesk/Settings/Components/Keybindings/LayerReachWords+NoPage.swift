/// The profiles that have a layer while none is on the page (#4371):
/// each one's file follows its rename and its delete.
struct LayerHolders: Equatable {
    /// In the edit-target menu's order.
    let names: [String]
    /// Every profile there is.
    let total: Int
}

/// What a delete and a rename say with no profile loaded. The page is
/// the shared layers, so every holder is another profile.
extension LayerReachWords {
    /// A lone profile is named even where it is every one.
    static func others(_ holders: LayerHolders) -> String? {
        let names = holders.names
        guard !names.isEmpty else { return nil }
        return also(names, isEvery: names.count > 1 && holders.isEvery)
    }

    static func renameReach(_ holders: LayerHolders) -> String? {
        let names = holders.names
        guard !names.isEmpty else { return nil }
        if holders.isEvery { return renames(.every) }
        return renames(
            names.count == 2 ? .pair(names[0], names[1]) : .count(names.count)
        )
    }
}

extension LayerHolders {
    var isEvery: Bool { names.count >= total }
}
