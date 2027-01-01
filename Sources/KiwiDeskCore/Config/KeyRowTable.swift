import Foundation

/// One shortcut row: the layer it sits in and its binding, whose id
/// is the row's own (#4312).
public struct KeyRow: Equatable, Sendable {
    public var layer: String
    public var binding: KeyBinding

    public init(layer: String, binding: KeyBinding) {
        self.layer = layer
        self.binding = binding
    }

    public var id: UUID { binding.id }

    /// The action it runs in its layer (`RuleReachTable.key(of:)`); nil
    /// for a row with nothing to run.
    public var key: String? {
        RuleReachTable<String>.key(of: binding, layer: layer)
    }

    /// Its chord, or a key sequence's whole tree.
    public var value: String { RuleReachTable<String>.value(of: binding) }

    /// Whether both run the same action on the same chord here, in any
    /// spelling (#4396) and whatever each says of itself.
    public func runsAs(_ other: KeyRow) -> Bool {
        if isWritten(as: other) { return true }
        guard binding.lua == other.binding.lua, sharesChord(with: other)
        else { return false }
        var other = other
        other.binding.combo = binding.combo
        return isWritten(as: other)
    }

    /// Whether the files have both for one row: `runsAs`, by the
    /// chord's text.
    func isWritten(as other: KeyRow) -> Bool {
        layer == other.layer && binding.sameAction(as: other.binding)
    }

    /// Whether both run one action, on whatever chord.
    func sharesAction(with other: KeyRow) -> Bool {
        key != nil && key == other.key
    }
}

/// Which row of the files an edit is made on.
public enum KeyRowRef: Hashable, Sendable {
    /// A row every profile gets.
    case shared(UUID)
    /// A profile's own row.
    case own(String, UUID)
}

/// The shortcuts of the shared base and of every profile, by row
/// (#4312): what the files hold, with a left-out mark on the row's id
/// instead of its chord. Address a row by its id alone: an action can
/// have several, and none of them is the first.
public struct KeyRowTable: Equatable, Sendable {
    /// Every profile, in listing order.
    public let profiles: [String]
    /// The shared rows, in `gui.json`'s order.
    public internal(set) var shared: [KeyRow]
    /// The shared rows each profile leaves out.
    var marks: [String: Set<UUID>]
    /// Each profile's own rows, in its file's order.
    var own: [String: [KeyRow]]
    /// The layers each profile leaves out whole.
    var layersOut: [String: Set<String>]

    /// A row `profile` runs, and whether it is its own.
    public struct Held: Equatable, Sendable {
        public var row: KeyRow
        public var isOwn: Bool
    }

    /// Every row `profile` runs: the shared ones it neither leaves out
    /// nor has a row of its own in place of, then its own. A name no
    /// profile has reads the shared ones.
    public func held(by profile: String) -> [Held] {
        let out = layersOut[profile] ?? []
        let mine = (own[profile] ?? []).filter { !out.contains($0.layer) }
        let left = marks[profile] ?? []
        return shared.filter { row in
            !out.contains(row.layer) && !left.contains(row.id)
                && !mine.contains { Self.answers($0, for: row) }
        }.map { Held(row: $0, isOwn: false) }
            + mine.map { Held(row: $0, isOwn: true) }
    }

    /// Whether `profile` has the own rows and left-out marks it has in
    /// `other`.
    func holdsSame(_ profile: String, as other: Self) -> Bool {
        own[profile] ?? [] == other.own[profile] ?? []
            && marks[profile] ?? [] == other.marks[profile] ?? []
    }

    public func rows(for profile: String) -> [KeyRow] {
        held(by: profile).map(\.row)
    }

    /// Whether a profile's own `row` answers in place of `shared`:
    /// `KeyLayerOverride.resolved(onto:)`'s rule. Derived, never
    /// stored, so the shared row is back once the own one moves.
    static func answers(_ row: KeyRow, for shared: KeyRow) -> Bool {
        row.layer == shared.layer
            && row.binding.combo == shared.binding.combo
            && (!row.binding.combo.isEmpty
                || row.binding.lua == shared.binding.lua)
    }

    /// Every value `profile` holds for the action `key`.
    public func values(_ key: String, for profile: String) -> [String] {
        Self.values(key, in: rows(for: profile))
    }

    /// Every shared value of the action `key`.
    public func sharedValues(_ key: String) -> [String] {
        Self.values(key, in: shared)
    }

    private static func values(_ key: String, in rows: [KeyRow])
        -> [String]
    {
        var seen: Set<String> = []
        return rows.filter { $0.key == key }.map(\.value)
            .filter { seen.insert($0).inserted }
    }

    /// Every action any file names, sorted.
    public var allKeys: [String] {
        Set((shared + own.values.joined()).compactMap(\.key)).sorted()
    }

    /// A row of any file that runs the action `key`, for its name.
    public func row(for key: String) -> KeyBinding? {
        (shared.first { $0.key == key }
            ?? own.sorted { $0.key < $1.key }.lazy.flatMap(\.value)
            .first { $0.key == key })?.binding
    }

    /// The row `id` names on `profile`'s page.
    func ref(_ id: UUID, for profile: String) -> KeyRowRef? {
        if own[profile]?.contains(where: { $0.id == id }) == true {
            return .own(profile, id)
        }
        return shared.contains { $0.id == id } ? .shared(id) : nil
    }

    func row(_ ref: KeyRowRef) -> KeyRow? {
        switch ref {
        case .shared(let id): shared.first { $0.id == id }
        case .own(let profile, let id):
            own[profile]?.first { $0.id == id }
        }
    }

    /// Whether `row` of `profile` is one beside a shared row of the
    /// same action: its own addition, no other profile's.
    func isFurther(_ row: KeyRow, for profile: String) -> Bool {
        held(by: profile).contains {
            !$0.isOwn && $0.row.sharesAction(with: row)
        }
    }

    /// The other profiles with an own row equal to `row` of `profile`,
    /// each with that row's id: they were given it together. The files
    /// share no id, so this one matches by content.
    func twins(of row: KeyRow, in profile: String) -> [String: UUID] {
        guard row.key != nil, !isFurther(row, for: profile) else {
            return [:]
        }
        var result: [String: UUID] = [:]
        for other in profiles where other != profile {
            guard
                let twin = own[other]?.first(where: { $0.runsAs(row) }),
                !isFurther(twin, for: other)
            else { continue }
            result[other] = twin.id
        }
        return result
    }

    /// Whether one of two rows on one chord opens a key sequence: no
    /// tick takes that chord, nor gives it up (#3124 ▸ Ruling 1).
    static func clashes(_ a: KeyRow, _ b: KeyRow) -> Bool {
        a.binding.isSequence || b.binding.isSequence
    }
}
