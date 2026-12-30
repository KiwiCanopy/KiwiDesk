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
    /// Whom the renames in `record`, made on `editing`'s page, reach. A
    /// profile that can't be read counts as having every old name.
    public func renameReach(_ record: RenameRecord, editing: String)
        -> RenameReach
    {
        guard !record.isEmpty else { return .none }
        func holders<Name: Hashable>(
            _ touched: Set<Name>,
            _ held: KeyPath<ProfileNames, Set<Name>>
        ) -> [Name: Set<String>] {
            touched.reduce(into: [:]) { result, name in
                result[name] = self.holders(of: name, held, editing: editing)
            }
        }
        return RenameReach(
            record,
            editing: editing,
            spaceHolders: holders(record.touchedSpaces, \.spaces),
            lineupHolders: holders(record.touchedLineups, \.lineups)
        )
    }

    /// The profiles beside `editing`'s that have `name` and so keep their
    /// entries through its rename. One that can't be read counts.
    func holders<Name: Hashable>(
        of name: Name,
        _ held: KeyPath<ProfileNames, Set<Name>>,
        editing: String
    ) -> Set<String> {
        let having = profileNames.filter {
            $0.key != editing && $0.value[keyPath: held].contains(name)
        }
        return Set(having.keys).union(unreadable)
    }

    /// `carryRenames` for a page whose rules and gestures have landed
    /// under names of their own (`RenameRecord.landRules`): they take
    /// `rules`, nil where none landed, and the shortcuts take `names`.
    public mutating func carryRenames(
        _ names: PageRenames,
        rules: PageRenames?,
        editing: String,
        isLoaded: Bool
    ) {
        var landed = self
        carryRenames(names, editing: editing, isLoaded: isLoaded)
        guard let rules else { return }
        landed.carryRenames(rules, editing: editing, isLoaded: isLoaded)
        appRules = landed.appRules
        titledAppRules = landed.titledAppRules
        gestures = landed.gestures
    }

    /// Writes `names`, renamed on `editing`'s page, into the rules, the
    /// shortcuts and the gestures, as a Save that changes nothing else
    /// does. The files' Spaces and lineups are the caller's.
    public mutating func carryRenames(
        _ names: PageRenames,
        editing: String,
        isLoaded: Bool
    ) {
        guard !names.isEmpty else { return }
        let opened = storedKeyLayers(for: editing).map {
            $0.filing(names.spaces)
        }
        var page = GuiConfig()
        page.spaces = Set(names.spaces.values).sorted { $0.raw < $1.raw }
        page.layers = opened.map { $0.renamed(names) }
        let reach = renameReach(
            RenameRecord(names, from: opened, to: page.layers),
            editing: editing
        )
        for space in page.spaces {
            NavigationChords.deduplicate(&page, touching: space)
        }
        for (key, old) in appRules.resolved(for: editing) {
            appRules.rename(key, old, names, editing, reach)
        }
        for (key, old) in titledAppRules.resolved(for: editing) {
            titledAppRules.rename(key, old, names, editing, reach)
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
                    old,
                    new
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
        _ names: PageRenames,
        _ editing: String,
        _ renames: RenameReach
    ) {
        guard let new = names.spaces[old] else { return }
        apply(
            key,
            value: new,
            reach: renames.narrowed(
                reach(of: key, editing: editing),
                by: renames.spaceHolders[old] ?? []
            ),
            editing: editing
        )
    }
}

extension KeyLayer {
    /// A renamed Space's Lua binding filed as a Settings page files it:
    /// the row of an action that has none. A second key stays the Lua
    /// binding it is (#4437), so the dedupe leaves it.
    fileprivate func filing(_ spaces: [SpaceID: SpaceID]) -> KeyLayer {
        var layer = self
        var drawn = pressBindings.filter { $0.kind == .navigation }
        for at in layer.bindings.indices {
            let row = layer.bindings[at]
            guard !row.isSequence, row.kind == .custom, !row.combo.isEmpty,
                let space = SpaceLuaArg.target(of: row.lua)?.space,
                spaces[space] != nil,
                !drawn.contains(where: {
                    NavigationChords.sameAction($0, row)
                })
            else { continue }
            layer.bindings[at].kind = .navigation
            drawn.append(row)
        }
        return layer
    }

    /// This layer with `names` renamed, as `GuiConfig.renameSpace` and
    /// `renameLineup` do it.
    fileprivate func renamed(_ names: PageRenames) -> KeyLayer {
        let spaces = PageRenames(spaces: names.spaces)
        var layer = mappingActions { row in
            var row = row
            row.lua = spaces.renamed(row.lua)
            return row
        }
        let lineups = names.lineups.sorted { $0.key < $1.key }
        for (at, pair) in lineups.enumerated() {
            layer = LineupLuaArg.renamed(
                in: layer,
                from: pair.key,
                to: PageRenames.placeholder(at)
            )
        }
        for (at, pair) in lineups.enumerated() {
            layer = LineupLuaArg.renamed(
                in: layer,
                from: PageRenames.placeholder(at),
                to: pair.value
            )
        }
        return layer
    }
}
