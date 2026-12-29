import Foundation

/// The Spaces and lineups each profile has, which say whom a rename
/// reaches (#4441, #4442).
struct ProfileNames: Equatable, Sendable {
    var spaces: Set<SpaceID>
    var lineups: Set<String>

    init(spaces: Set<SpaceID>, lineups: Set<String>) {
        self.spaces = spaces
        self.lineups = lineups
    }

    init(_ profile: Profile) {
        spaces = profile.declaredSpaces
        lineups = Set((profile.lineups ?? []).map(\.name))
    }
}

extension RuleReachSnapshot {
    /// Whom `names`, renamed on `editing`'s page, reaches. A profile
    /// that can't be read counts as having every old name.
    public func renameReach(_ names: PageRenames, editing: String)
        -> RenameReach
    {
        guard !names.isEmpty else { return .none }
        let others = profileNames.filter { $0.key != editing }
        let unread = Set(unreadable)
        func holders<Name: Hashable>(
            _ renames: [Name: Name],
            _ held: KeyPath<ProfileNames, Set<Name>>
        ) -> [Name: Set<String>] {
            var result: [Name: Set<String>] = [:]
            for name in Set(renames.keys).union(renames.values) {
                let having = others.filter {
                    $0.value[keyPath: held].contains(name)
                }
                result[name] = Set(having.keys).union(unread)
            }
            return result
        }
        return RenameReach(
            names,
            editing: editing,
            spaceHolders: holders(names.spaces, \.spaces),
            lineupHolders: holders(names.lineups, \.lineups)
        )
    }

    /// Writes `names`, renamed on `editing`'s page, into the rules, the
    /// shortcuts and the gestures, as a Save that changes nothing else
    /// does. The files' Spaces and lineups are the caller's.
    public mutating func carryRenames(
        _ names: PageRenames,
        editing: String,
        isLoaded: Bool
    ) {
        let reach = renameReach(names, editing: editing)
        guard !names.isEmpty else { return }
        for (key, old) in appRules.resolved(for: editing) {
            appRules.rename(key, old, editing, reach)
        }
        for (key, old) in titledAppRules.resolved(for: editing) {
            titledAppRules.rename(key, old, editing, reach)
        }
        // Filed as Settings files them, so one row per action is left.
        let opened = storedKeyLayers(for: editing).map { layer in
            layer.mappingActions { row in
                var row = row
                if SpaceLuaArg.target(of: row.lua) != nil {
                    row.kind = .navigation
                }
                return row
            }
        }
        var page = GuiConfig()
        page.spaces = Set(names.spaces.values).sorted { $0.raw < $1.raw }
        page.layers = opened.map { layer in
            layer.mappingActions { row in
                var row = row
                row.lua = names.renamed(row.lua)
                return row
            }
        }
        for space in page.spaces {
            NavigationChords.deduplicate(&page, touching: space)
        }
        encodeKeys(
            KeyPageDraft(
                profile: editing,
                isLoaded: isLoaded,
                layers: page.layers,
                opened: opened,
                renames: reach
            )
        )
        for (key, old) in gestures.resolved(for: editing) {
            let new = names.renamed(old)
            guard new != old else { continue }
            gestures.apply(
                key,
                value: new,
                reach: reach.reach(
                    gestures.reach(of: key, editing: editing),
                    of: old,
                    as: new
                ),
                editing: editing
            )
        }
    }
}

extension RuleReachTable<SpaceID> {
    fileprivate mutating func rename(
        _ key: String,
        _ old: SpaceID,
        _ editing: String,
        _ renames: RenameReach
    ) {
        guard let new = renames.names.spaces[old] else { return }
        apply(
            key,
            value: new,
            reach: renames.reach(
                reach(of: key, editing: editing),
                of: old,
                as: new
            ),
            editing: editing
        )
    }
}
