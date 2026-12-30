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

    /// Whether another draft Space holds the saved name and does not
    /// give it up with this one.
    func spaceNameRevertBlocked(stored: SpaceID) -> Bool {
        config.spaces.contains(stored) && renameRing(stored) == nil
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

    /// Every Space's saved name back; run on a list no added Space is in,
    /// so an open chain comes undone from its free end.
    func revertSpaceNames() {
        while let (stored, page) = replayedSpaces.first(where: {
            !spaceNameRevertBlocked(stored: $0.key)
                && config.spaces.contains($0.value)
        }) {
            let before = replayedSpaces.count
            revertSpaceName(stored: stored, page: page)
            guard replayedSpaces.count < before else { return }
        }
    }

    /// The reach column of a rename's row, nil where no other profile's
    /// entries change.
    func spaceNameReach(stored: SpaceID) -> String? {
        guard let before = layeredReach, let after = renamedReach,
            let editing = reachProfile
        else { return nil }
        let followers = before.followers(
            of: stored,
            in: after,
            editing: editing
        )
        guard !followers.profiles.isEmpty else { return nil }
        return L(
            "diff.reach.space_name",
            "Shortcuts and rules · %1$@",
            foldWords(
                [editing] + followers.profiles,
                of: before.appRules.profiles,
                shared: followers.shared
            )
        )
    }

    /// The stored tables once the Space renames alone are saved, which
    /// `encodedReach` is where nothing else was edited: what a rename
    /// does to another profile is its row's to say, never a row each.
    var renamedReach: RuleReachSnapshot? {
        let names = replayedSpaces
        guard let layeredReach, let editing = reachProfile, !names.isEmpty
        else { return layeredReach }
        let key = RenamedReachCache.Key(
            layers: layeredReachKey,
            names: names,
            sinceLanding: draftLog.renames.spacesSinceLanding,
            isLoaded: reachIsLoaded
        )
        if let cache = renamedCache, cache.key == key { return cache.value }
        var value = layeredReach
        value.carryRenames(
            PageRenames(spaces: names),
            editing: editing,
            isLoaded: reachIsLoaded
        )
        if let left = key.sinceLanding {
            var rules = layeredReach
            rules.carryRenames(
                PageRenames(spaces: left),
                editing: editing,
                isLoaded: reachIsLoaded
            )
            value.appRules = rules.appRules
            value.titledAppRules = rules.titledAppRules
            value.gestures = rules.gestures
        }
        renamedCache = RenamedReachCache(key: key, value: value)
        return value
    }
}

/// The last `renamedReach` and what it read; dropped with
/// `layeredCache`, whose value it is made from.
struct RenamedReachCache {
    struct Key: Equatable {
        let layers: LayeredReachCache.Key
        let names: [SpaceID: SpaceID]
        let sinceLanding: [SpaceID: SpaceID]?
        let isLoaded: Bool
    }

    let key: Key
    let value: RuleReachSnapshot
}
