import Foundation

/// What an edit of one profile's page renamed, old name → new name.
public struct PageRenames: Equatable, Sendable {
    public var spaces: [SpaceID: SpaceID]
    public var lineups: [String: String]

    public init(
        spaces: [SpaceID: SpaceID] = [:],
        lineups: [String: String] = [:]
    ) {
        self.spaces = spaces.filter { $0.key != $0.value }
        self.lineups = lineups.filter { $0.key != $0.value }
    }

    public var isEmpty: Bool { spaces.isEmpty && lineups.isEmpty }

    /// `lua` with every name in it renamed at once, so two names can
    /// trade places.
    public func renamed(_ lua: String) -> String {
        var result = lua
        let spaces = spaces.sorted { $0.key.raw < $1.key.raw }
        for (at, pair) in spaces.enumerated() {
            result = SpaceLuaArg.rename(
                in: result,
                from: pair.key.raw,
                to: Self.placeholder(at)
            )
        }
        for (at, pair) in spaces.enumerated() {
            result = SpaceLuaArg.rename(
                in: result,
                from: Self.placeholder(at),
                to: pair.value.raw
            )
        }
        guard let name = LineupLuaArg.named(in: result),
            let new = lineups[name]
        else { return result }
        return LineupLuaArg.target(of: result) == nil
            ? LineupLuaArg.moveRenamed(result, from: name, to: new)
            : LineupLuaArg.focus(new)
    }

    public func renamed(_ action: GestureAction) -> GestureAction {
        action.mappingLua { renamed($0) }
    }

    /// A name no Space or lineup has, for a rename on its way.
    static func placeholder(_ at: Int) -> String { "\u{1F}\(at)" }

    /// The pairs that can be renamed among the names `held`: one onto a
    /// name that stays taken is out, and so are one that waits for it
    /// and two onto one name.
    public static func replayable<Name>(
        _ names: [Name: Name],
        among held: Set<Name>
    ) -> [Name: Name] {
        var left = names.filter { held.contains($0.key) }
        let onto = Dictionary(grouping: left.values) { $0 }
        left = left.filter { onto[$0.value]?.count == 1 }
        while true {
            let next = left.filter {
                !held.contains($0.value) || left[$0.value] != nil
            }
            guard next.count < left.count else { return next }
            left = next
        }
    }
}

extension GuiConfig {
    /// This page with `renames` made on it, all at once. A pair that
    /// cannot be renamed here is left out.
    public func replaying(_ renames: PageRenames) -> GuiConfig {
        var config = self
        let spaces = PageRenames.replayable(
            renames.spaces,
            among: Set(self.spaces)
        ).sorted { $0.key.raw < $1.key.raw }
        for (at, pair) in spaces.enumerated() {
            config.renameSpace(
                from: pair.key,
                to: SpaceID(PageRenames.placeholder(at))
            )
        }
        for (at, pair) in spaces.enumerated() {
            config.renameSpace(
                from: SpaceID(PageRenames.placeholder(at)),
                to: pair.value
            )
        }
        let lineups = PageRenames.replayable(
            renames.lineups,
            among: Set(self.lineups.map(\.name))
        ).sorted { $0.key < $1.key }
        for (at, pair) in lineups.enumerated() {
            config.renameLineup(
                from: pair.key,
                to: PageRenames.placeholder(at)
            )
        }
        for (at, pair) in lineups.enumerated() {
            config.renameLineup(
                from: PageRenames.placeholder(at),
                to: pair.value
            )
        }
        return config
    }

    /// The same for a page whose rules and gestures have landed under
    /// names of their own (`RenameRecord.landRules`): they take `rules`,
    /// and the rest takes `renames`.
    public func replaying(
        _ renames: PageRenames,
        rules: PageRenames
    ) -> GuiConfig {
        var config = replaying(renames)
        config.appRules = appRules.mapValues { rules.spaces[$0] ?? $0 }
        config.titledAppRules = titledAppRules.mapValues {
            rules.spaces[$0] ?? $0
        }
        config.gesture = gesture.mapLayers { _, map in
            map.mappingRuns { action in
                var action = action
                action.lua = rules.renamed(action.lua)
                return action
            }
        }
        return config
    }
}
