import KiwiDeskCore

/// Determines orphaned catalog commands for deleted spaces
/// (#92) and, where the caller names its layers, deleted layers
/// (#2016) and lineups (#3821) — listed and never pruned, since one
/// `init.lua` defines is absent from the config.
/// A surface asking "is this binding inactive?" asks HERE rather
/// than re-deriving — two surfaces disagreeing about what is
/// inactive is the whole defect #820 was.
enum OrphanedShortcuts {
    /// Reconstructs navigation commands for bindings targeting inactive spaces
    /// (`NavRow`, `SpaceLuaArg`, #92, #820).
    @MainActor
    static func commands(
        bindings: [KeyBinding],
        spaces: [SpaceID],
        layers: [String]? = nil,
        lineups: [String]? = nil,
        icons: [SpaceID: String] = [:]
    ) -> [NavCommand] {
        let live = Set(spaces)
        var seen: Set<String> = []
        var commands: [NavCommand] = []
        for binding in bindings
        where binding.kind == .navigation {
            if let layers,
                let layer = KeybindingCatalog.switchTarget(
                    of: binding.lua
                ),
                !layers.contains(layer),
                seen.insert(binding.lua).inserted
            {
                commands.append(
                    KeybindingCatalog.switchLayerCommand(layer)
                )
                continue
            }
            if let lineups,
                let lineup = LineupLuaArg.target(of: binding.lua),
                !lineups.contains(lineup),
                seen.insert(binding.lua).inserted
            {
                commands.append(KeybindingCatalog.showLineup(lineup))
                continue
            }
            guard
                let space = SpaceLuaArg.targetSpace(
                    of: binding.lua
                ),
                !live.contains(space),
                !seen.contains(binding.lua)
            else { continue }
            let candidates = perSpaceCommands(
                for: space,
                icons: icons
            )
            guard
                let command = candidates.first(where: {
                    $0.lua == binding.lua
                })
            else { continue }
            seen.insert(binding.lua)
            commands.append(command)
        }
        return commands
    }

    /// Which captions the Inactive group draws for `commands`: the
    /// layers one for any switch row (#2016), the lineups one for any
    /// lineup's (#3821), the Spaces one for any other.
    static func captions(
        for commands: [NavCommand]
    ) -> (spaces: Bool, layers: Bool, lineups: Bool) {
        let switches = commands.filter {
            KeybindingCatalog.switchTarget(of: $0.lua) != nil
        }
        let shows = commands.filter {
            LineupLuaArg.target(of: $0.lua) != nil
        }
        return (
            switches.count + shows.count < commands.count,
            !switches.isEmpty,
            !shows.isEmpty
        )
    }

    /// Generates per-space family commands (`ShortcutsFamilyRows`,
    /// `KeybindingCatalog.desktopOffer`, `OrphanedShortcutsTests`, #92).
    @MainActor
    static func perSpaceCommands(
        for space: SpaceID,
        icons: [SpaceID: String]
    ) -> [NavCommand] {
        let expander = ShortcutsFamilyRows(
            spaces: [space],
            icons: icons,
            // The empty Desktop list is deliberate: this card is
            // the SPACE net, and a Desktop number is not a
            // `SpaceID` — `KeybindingCatalog.desktopOffer` is how
            // a Desktop row stays reachable instead.
            desktops: .none,
            resizeStep: 0,
            layerNames: [],
            currentLayer: "",
            // Asked of a binding, so its row has its key.
            lineupMoves: Set(
                KeybindingCatalog.moveToSpaceLineupRows([space]).map(\.lua)
            )
        )
        return perSpaceFamilies.flatMap {
            expander.rows(for: $0) ?? []
        }
    }

    /// Census families expanding once per space.
    static let perSpaceFamilies: [SettingKey] = [
        .shortcuts(.goToSpace),
        .shortcuts(.moveToSpace),
        .shortcuts(.moveToSpaceFollow),
        .shortcuts(.moveToSpaceLineup),
    ]
}
