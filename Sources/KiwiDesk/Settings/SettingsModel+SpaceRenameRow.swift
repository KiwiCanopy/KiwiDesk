import KiwiDeskCore

/// The one row of a Space's rename (#4435): its ↺, and whom it reaches.
extension SettingsModel {
    /// The renames the diff rows' baseline has, saved → drafted name.
    var replayedSpaces: [SpaceID: SpaceID] {
        draftLog.replayedSpaces(from: cleanConfig, to: config)
    }

    /// The saved names that trade places with `stored`, itself first and
    /// each the name the one before it has now; nil for an open chain.
    private func renameRing(_ stored: SpaceID) -> [SpaceID]? {
        let names = replayedSpaces
        var ring = [stored]
        while let next = names[ring[ring.count - 1]],
            config.spaces.contains(next)
        {
            if next == stored { return ring }
            guard !ring.contains(next) else { return nil }
            ring.append(next)
        }
        return nil
    }

    /// Whether another Space holds the saved name and does not give it up
    /// with this one. A deleted one holds it through the rules and
    /// shortcuts it left, which the rename back would hand over.
    func spaceNameRevertBlocked(stored: SpaceID) -> Bool {
        guard renameRing(stored) == nil else { return false }
        return config.spaces.contains(stored)
            || draftLog.spaces.names.values.contains(stored)
    }

    /// The labels of the other rename rows a ↺ takes back.
    func spaceNameCompanions(stored: SpaceID) -> [String] {
        let names = replayedSpaces
        return (renameRing(stored) ?? []).dropFirst().compactMap {
            names[$0].map(SettingsValueReadout.spaceNameLabel)
        }
    }

    /// The rename back, a ring's every one with it.
    func revertSpaceName(stored: SpaceID, page: SpaceID) {
        guard let ring = renameRing(stored) else {
            renameSpace(from: page, to: stored)
            return
        }
        let names = replayedSpaces
        // A name no field can type, so it meets no Space's.
        let aside = SpaceID("\u{1F}")
        renameSpace(from: page, to: aside)
        for saved in ring.dropFirst() {
            if let held = names[saved] { renameSpace(from: held, to: saved) }
        }
        renameSpace(from: aside, to: stored)
    }

    /// The saved Space list with its names, each logged rename taken back
    /// with what follows it.
    func revertSpaceList() {
        let names = draftLog.spaces.names
        // Ahead of the renames below, which go by name (#4441).
        let entries = draftLog.underLandedNames(
            draftLog.renames.takingSpacesBack(
                config,
                names: PageRenames(spaces: replayedSpaces)
            )
        )
        let saved = Set(cleanConfig.spaces)
        let renamed = Set(names.values)
        // An added Space first, which may hold a saved name.
        for space in config.spaces
        where !renamed.contains(space)
            && (!saved.contains(space) || names[space] != nil)
        {
            removeSpace(space)
        }
        // A deleted one is listed again, as a rename needs it there.
        let pairs = names.sorted { $0.key.raw < $1.key.raw }
        for pair in pairs where !config.spaces.contains(pair.value) {
            config.spaces.append(pair.value)
        }
        for (at, pair) in pairs.enumerated() {
            renameSpace(from: pair.value, to: SpaceID("\u{1F}\(at)"))
        }
        for (at, pair) in pairs.enumerated() {
            renameSpace(from: SpaceID("\u{1F}\(at)"), to: pair.key)
        }
        for space in config.spaces where !saved.contains(space) {
            removeSpace(space)
        }
        var page = config
        page.appRules = entries.appRules
        page.titledAppRules = entries.titledAppRules
        page.layers = entries.layers
        page.gesture = entries.gesture
        config = page
        SettingsRevertRegister.writers[.spaces(.spaceList)]?.apply(self, nil)
    }

    /// The reach column of a rename's row, nil where no other profile's
    /// entries change.
    func spaceNameReach(stored: SpaceID) -> String? {
        guard let before = layeredReach, let after = reachBaseline,
            let editing = reachProfile
        else { return nil }
        let followers = before.followers(
            of: stored,
            in: after,
            editing: editing
        )
        guard !followers.others.isEmpty else { return nil }
        return L(
            "diff.reach.space_name",
            "Shortcuts and rules · %1$@",
            foldWords(
                [editing] + followers.others,
                of: before.appRules.profiles,
                shared: followers.shared
            )
        )
    }

    /// The stored tables once the Space renames alone are saved, which
    /// `encodedReach` is where nothing else was edited: what a rename
    /// does to another profile is its row's to say, never a row each.
    var reachBaseline: RuleReachSnapshot? {
        let names = draftLog.fromFiles(replayedSpaces)
        guard let layeredReach, let editing = reachProfile, !names.isEmpty
        else { return layeredReach }
        let key = ReachBaselineCache.Key(
            layers: layeredReachKey,
            names: names,
            sinceLanding: draftLog.renames.spacesSinceLanding,
            isLoaded: reachIsLoaded
        )
        if let cache = reachBaselineCache, cache.key == key {
            return cache.value
        }
        var value = layeredReach
        value.carryRenames(
            PageRenames(spaces: names),
            rules: key.sinceLanding.map { PageRenames(spaces: $0) },
            editing: editing,
            isLoaded: reachIsLoaded
        )
        reachBaselineCache = ReachBaselineCache(key: key, value: value)
        return value
    }
}

/// The last `reachBaseline` and what it read; dropped with
/// `layeredCache`, whose value it is made from.
struct ReachBaselineCache {
    struct Key: Equatable {
        let layers: LayeredReachCache.Key
        let names: [SpaceID: SpaceID]
        let sinceLanding: [SpaceID: SpaceID]?
        let isLoaded: Bool
    }

    let key: Key
    let value: RuleReachSnapshot
}
