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

    /// `lineups`, stored or live, as `draft`'s Space renames and
    /// deletions and its area merges leave them: the side a draft's
    /// lineups diff, revert and rebase against, so what another page
    /// edited is no lineup edit. The draft's own log says what was
    /// renamed (stored → draft) and merged; a list cannot.
    public func carrying(
        _ lineups: [Lineup],
        onto draft: GuiConfig,
        renamed: [SpaceID: SpaceID],
        merged: [ScreenAreaRemap]
    ) -> [Lineup] {
        let had = Set(spaces)
        let has = Set(draft.spaces)
        // A name another stored Space took is no longer this one's.
        let taken = Set(
            renamed.filter { had.contains($0.key) && has.contains($0.value) }
                .values
        )
        var lineups = lineups
        for index in lineups.indices {
            lineups[index].mapSpaces { space in
                if let new = renamed[space], has.contains(new) { return new }
                if taken.contains(space) { return nil }
                return has.contains(space) || !had.contains(space)
                    ? space : nil
            }
        }
        for remap in merged { lineups.apply(remap) }
        return lineups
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
