import Foundation

/// The live values a keep writes (#1685): settings leaves by path
/// inside `settings` — nil removes the leaf, so the decoder's
/// default answers — each kept Space's layout, the fallback Space
/// and the lineups by name (#4480).
public struct KeptLeaves: Equatable {
    public var settings: [[String]: JSONValue?]
    public var spaceModes: [SpaceID: LayoutMode]
    /// Nil where the keep does not name it.
    public var fallback: Fallback?
    /// In live order, so new ones land in the file as live has them.
    public var lineups: [KeptLineup]

    /// The lineup kept under `name`, nil where it was deleted.
    public struct KeptLineup: Equatable, Sendable {
        public var name: String
        public var lineup: Lineup?

        public init(_ name: String, _ lineup: Lineup?) {
            self.name = name
            self.lineup = lineup
        }
    }

    /// A kept fallback Space, nil where it was cleared.
    public struct Fallback: Equatable, Sendable {
        public let space: SpaceID?

        public init(_ space: SpaceID?) { self.space = space }
    }

    public init(
        settings: [[String]: JSONValue?] = [:],
        spaceModes: [SpaceID: LayoutMode] = [:],
        fallback: Fallback? = nil,
        lineups: [KeptLineup] = []
    ) {
        self.settings = settings
        self.spaceModes = spaceModes
        self.fallback = fallback
        self.lineups = lineups
    }

    /// Whether the edit writes nothing.
    var isEmpty: Bool {
        settings.isEmpty && spaceModes.isEmpty && fallback == nil
            && lineups.isEmpty
    }

    /// `settings` with the kept leaves laid over; unchanged where
    /// the decoder refuses the result.
    func applied(to settings: TilingSettings) -> TilingSettings {
        self.settings.isEmpty
            ? settings : settings.patched(self.settings) ?? settings
    }

    /// `list` with each kept lineup in it, a deleted one out.
    func applied(to list: [Lineup]) -> [Lineup] {
        lineups.reduce(list) { $0.keeping($1.name, as: $1.lineup) }
    }

    /// These leaves with the lineup cells naming one of `spaces`.
    func keepingCells(in spaces: Set<SpaceID>) -> KeptLeaves {
        var kept = self
        for at in kept.lineups.indices {
            kept.lineups[at].lineup = lineups[at].lineup?
                .keepingCells { spaces.contains($1) }
        }
        return kept
    }

    /// These leaves in the names a draft gave its Spaces and lineups.
    func inNames(
        spaces: [SpaceID: SpaceID],
        lineups names: [String: String]
    ) -> KeptLeaves {
        var renamed = self
        renamed.settings = [:]
        for (path, value) in settings {
            renamed.settings.updateValue(
                value,
                forKey: Self.renaming(path, spaces)
            )
        }
        renamed.spaceModes = [:]
        for (space, mode) in spaceModes {
            renamed.spaceModes[spaces[space] ?? space] = mode
        }
        renamed.fallback = fallback.map { kept in
            Fallback(kept.space.map { spaces[$0] ?? $0 })
        }
        for at in renamed.lineups.indices {
            let name = lineups[at].name
            renamed.lineups[at].name = names[name] ?? name
            renamed.lineups[at].lineup?.name = names[name] ?? name
            renamed.lineups[at].lineup?.mapSpaces { spaces[$0] ?? $0 }
        }
        return renamed
    }

    /// `path` under the draft's name of the Space whose own value it is.
    private static func renaming(
        _ path: [String],
        _ spaces: [SpaceID: SpaceID]
    ) -> [String] {
        for map in TilingSettings.spaceMapPaths
        where path.count > map.count && path.starts(with: map) {
            guard let name = spaces[SpaceID(path[map.count])] else { break }
            var path = path
            path[map.count] = name.raw
            return path
        }
        return path
    }
}

extension Array where Element == Lineup {
    /// `self` with `lineup` in the place of the one named `name`, else
    /// last; nil takes that one out.
    func keeping(_ name: String, as lineup: Lineup?) -> [Lineup] {
        guard let lineup else { return filter { $0.name != name } }
        guard named(name) != nil else { return self + [lineup] }
        return map { $0.name == name ? lineup : $0 }
    }
}
