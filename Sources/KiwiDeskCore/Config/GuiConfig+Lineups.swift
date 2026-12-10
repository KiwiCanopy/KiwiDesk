import Foundation

/// Lineup-level edits and reads of the draft (#3821).
extension GuiConfig {
    /// Renames a lineup and every shortcut and gesture showing it
    /// (#3821 ruling 4). False, changing nothing, for an empty or
    /// taken name.
    @discardableResult
    public mutating func renameLineup(
        from old: String,
        to new: String
    ) -> Bool {
        guard let at = lineups.firstIndex(where: { $0.name == old }) else {
            return false
        }
        guard old != new else { return true }
        guard !new.isEmpty, lineups.named(new) == nil else { return false }
        lineups[at].name = new
        layers = layers.map {
            LineupLuaArg.renamed(in: $0, from: old, to: new)
        }
        gesture = gesture.mapLayers { _, map in
            map.mappingRuns { LineupLuaArg.renamed($0, from: old, to: new) }
        }
        return true
    }

    /// This config's lineups as `draft`'s Space renames and
    /// deletions leave them: the side a draft's lineups diff
    /// against, so a Space's own row is the only one its edit adds,
    /// and what a lineup's revert restores.
    public func lineups(followingSpacesOf draft: GuiConfig) -> [Lineup] {
        var lineups = self.lineups
        let gone = spaces.filter { !draft.spaces.contains($0) }
        guard !gone.isEmpty else { return lineups }
        let renamed = renames(in: draft)
        for space in gone {
            if let new = renamed[space] {
                lineups.renameSpace(from: space, to: new)
            } else {
                lineups.removeSpace(space)
            }
        }
        return lineups
    }

    /// This config's Spaces that `draft` holds under a new name. A
    /// rename keeps the Space's place in the list (`renameSpace`),
    /// so it pairs with the new name after the same kept Space,
    /// where as many came as went.
    private func renames(
        in draft: GuiConfig
    ) -> [SpaceID: SpaceID] {
        func runs(_ list: [SpaceID], kept: [SpaceID]) -> [SpaceID?: [SpaceID]]
        {
            var after: SpaceID?
            return list.reduce(into: [:]) { runs, space in
                if kept.contains(space) {
                    after = space
                } else {
                    runs[after, default: []].append(space)
                }
            }
        }
        let came = runs(draft.spaces, kept: spaces)
        return runs(spaces, kept: draft.spaces).reduce(into: [:]) {
            guard let new = came[$1.key], new.count == $1.value.count else {
                return
            }
            for (old, new) in zip($1.value, new) { $0[old] = new }
        }
    }
}

extension GestureMap {
    /// This map with every Lua action it runs, a direction's arm
    /// included, passed through `transform`.
    func mappingRuns(_ transform: (LuaAction) -> LuaAction) -> GestureMap {
        GestureMap(
            entries.mapValues { entry in
                switch entry {
                case .bound(.run(let action)):
                    return .bound(.run(transform(action)))
                case .bound(.split(var split)):
                    split.arms = split.arms.mapValues(transform)
                    return .bound(.split(split))
                case .bound(.family), .bound(.grab), .unbound:
                    return entry
                }
            }
        )
    }
}
