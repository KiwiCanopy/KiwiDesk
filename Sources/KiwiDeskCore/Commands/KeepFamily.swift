import Foundation

/// One kind of value a profile may own beside a shared one, as a
/// change report names it and `keep_settings` stores it (#4461). The
/// report, the judge and the keep all read `KeepFamily.all`, so a new
/// family is one entry (`KeepFamilyTests` ▸ `everyTableHasAFamily`).
struct KeepFamily: Sendable {
    /// Its key at the top of the keep document.
    let root: String
    /// Its table on `RuleReachSnapshot`.
    let table: String
    /// How many path parts below the root name one value.
    let depth: Int
    /// Whether the shared value is a leaf of its own, under
    /// `KeepRoot.shared`: where a command can set it alone (#4424).
    var hasShared: Bool
    var live: @MainActor @Sendable (KiwiCore) -> KeepSides
    /// The files' side for a profile; the shared value alone for nil.
    var stored: @Sendable (RuleReachSnapshot, String?) -> KeepSides
    /// Whether keeping the value in effect writes the shared one, off
    /// the reach the write takes, so report and keep agree (#1685).
    let isShared: @Sendable (RuleReachSnapshot, KeepEdit, String) -> Bool
    var write: @Sendable (inout RuleReachSnapshot, [KeepEdit], String?) -> Void
    /// The profiles whose value the write changed.
    var reached:
        @Sendable (RuleReachSnapshot, RuleReachSnapshot, [KeepEdit]) ->
            [String]
    /// How the profile's value at a path stands; nil where it has none.
    var standing:
        @Sendable (RuleReachSnapshot, [String], String) -> ReachStanding?
    /// Gives the profile's value at a path to a reach (#4369).
    var pick:
        @Sendable (inout RuleReachSnapshot, [String], RuleReach, String) ->
            Void
}

/// A family's values on one side, live or stored.
struct KeepSides {
    var inEffect: JSONValue?
    var shared: JSONValue?
    /// The values, by path below the root, that are the live
    /// profile's own.
    var own: Set<[String]> = []
}

/// One value a keep writes, by its path below the family's root.
struct KeepEdit: Sendable {
    let path: [String]
    let value: JSONValue?
    let place: KeepPlace
}

/// Where a keep writes one value.
enum KeepPlace: Sendable {
    /// The shared value alone; every own one stays.
    case shared
    /// The live profile alone, a removal included.
    case own
    /// The live profile's entry goes, so it follows the shared value.
    case follow
    /// Where the App Rules page would write it.
    case page
}

extension KeepFamily {
    /// A leaf of the keep document that belongs to a family.
    struct Leaf {
        let family: KeepFamily
        /// Below the family's root.
        let path: [String]
        /// Under `KeepRoot.shared`.
        let isShared: Bool
    }

    /// `sides` of every family as the keep document holds them.
    static func document(
        _ sides: (KeepFamily) -> KeepSides
    ) -> [String: JSONValue] {
        var document: [String: JSONValue] = [:]
        var shared: [String: JSONValue] = [:]
        for family in all {
            let sides = sides(family)
            document[family.root] = sides.inEffect
            if family.hasShared { shared[family.root] = sides.shared }
        }
        document[KeepRoot.shared] = .object(shared)
        return document
    }

    /// The paths whose live value is the live profile's own.
    @MainActor
    static func own(in core: KiwiCore) -> Set<[String]> {
        own { $0.live(core) }
    }

    /// The paths that are a profile's own on one side.
    static func own(_ sides: (KeepFamily) -> KeepSides) -> Set<[String]> {
        Set(
            all.filter(\.hasShared).flatMap { family in
                sides(family).own.map { [family.root] + $0 }
            }
        )
    }

    private static let byRoot = Dictionary(
        uniqueKeysWithValues: all.map { ($0.root, $0) }
    )

    static func leaf(at path: [String]) -> Leaf? {
        let isShared = path.first == KeepRoot.shared
        let rest = Array(isShared ? path.dropFirst() : path[...])
        guard let root = rest.first, let family = byRoot[root],
            rest.count - 1 == family.depth,
            !isShared || family.hasShared
        else { return nil }
        return Leaf(
            family: family,
            path: Array(rest.dropFirst()),
            isShared: isShared
        )
    }

    /// The leaf `path` lies in: a value stored as an object, a split
    /// gesture's, is one value and not a leaf per key.
    static func clipped(_ path: [String]) -> [String] {
        let skipped = path.first == KeepRoot.shared ? 1 : 0
        guard path.count > skipped, let family = byRoot[path[skipped]]
        else { return path }
        return Array(path.prefix(skipped + 1 + family.depth))
    }

    /// The leaves that differ between two keep documents.
    static func diff(_ old: JSONValue, _ new: JSONValue) -> [[String]] {
        var seen: Set<[String]> = []
        return KeepPointer.diff(old, new).map(clipped).filter {
            seen.insert($0).inserted
        }
    }

    /// `paths` without a value in effect whose shared one moved too:
    /// the profile follows it, so one act is one leaf. One of `own`
    /// follows nothing and stays.
    static func withoutFollowers(
        _ paths: [[String]],
        own: Set<[String]>
    ) -> [[String]] {
        let moved = Set(paths)
        return paths.filter {
            own.contains($0) || !moved.contains([KeepRoot.shared] + $0)
        }
    }

    /// `paths` without a shared value whose value in effect one of
    /// `documents` holds: what wins is the one in effect.
    static func inEffect(
        _ paths: [[String]],
        in documents: [JSONValue]
    ) -> [[String]] {
        paths.filter { path in
            guard path.first == KeepRoot.shared else { return true }
            let followed = Array(path.dropFirst())
            return !documents.contains {
                KeepPointer.value(at: followed, in: $0) != nil
            }
        }
    }
}

extension TouchedLeaf {
    /// Whether this is an app rule, whose keep reaches every profile
    /// holding the same one (`KeepFamily.hasShared`).
    public var isAppRule: Bool {
        KeepPointer.path(id).flatMap(KeepFamily.leaf(at:))
            .map { !$0.family.hasShared } ?? false
    }
}

extension RuleReachTable {
    /// Writes `value` for `key` at `place`; nil takes it away. Without
    /// a profile only the shared value can be written.
    mutating func keep(
        _ key: String,
        value: Value?,
        at place: KeepPlace,
        editing: String?
    ) {
        switch place {
        case .shared:
            setShared(key, value)
        case .own:
            guard let editing else { return }
            setOwn(key, value, for: editing)
        case .follow:
            guard let editing else { return }
            setEntry(key, for: editing, .none)
        case .page:
            guard let editing else { return }
            apply(
                key,
                value: value,
                reach: defaultReach(
                    of: key,
                    editing: editing,
                    isLoaded: true
                ),
                removal: .everywhere,
                editing: editing
            )
        }
    }
}
