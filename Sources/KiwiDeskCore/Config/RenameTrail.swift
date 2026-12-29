import Foundation

/// Every name a draft may have put in place of an old one (#4441). A
/// name can have several: a card's ↺ puts one entry's old name back
/// while another keeps its new one, and the next rename takes the first
/// alone. Reads whether renames alone turn one value into another,
/// never which one an entry went through.
public struct RenameTrail: Equatable, Sendable {
    public private(set) var spaces: [SpaceID: Set<SpaceID>] = [:]
    public private(set) var lineups: [String: Set<String>] = [:]

    public init() {}

    public init(_ names: PageRenames) {
        spaces = names.spaces.mapValues { [$0] }
        lineups = names.lineups.mapValues { [$0] }
    }

    public var isEmpty: Bool { spaces.isEmpty && lineups.isEmpty }

    /// Logs that the page calls `new` what it called `old` until now.
    public mutating func add(space old: SpaceID, to new: SpaceID) {
        Self.add(old, new, to: &spaces)
    }

    public mutating func add(lineup old: String, to new: String) {
        Self.add(old, new, to: &lineups)
    }

    private static func add<Name>(
        _ old: Name,
        _ new: Name,
        to names: inout [Name: Set<Name>]
    ) {
        for (name, held) in names where held.contains(old) {
            names[name] = held.subtracting([old]).union([new])
        }
        names[old, default: []].insert(new)
        for name in names.keys { names[name]?.remove(name) }
        names = names.filter { !$0.value.isEmpty }
    }

    /// What `lua` may read once renamed, its own text left out.
    public func luas(from lua: String) -> Set<String> {
        if let name = LineupLuaArg.target(of: lua) {
            return Set((lineups[name] ?? []).map(LineupLuaArg.focus))
        }
        var held: [(at: String, names: Set<SpaceID>)] = []
        var open = lua
        for (at, name) in spaces.keys.sorted(by: { $0.raw < $1.raw })
            .enumerated()
        {
            let place = PageRenames.placeholder(at)
            let next = SpaceLuaArg.rename(in: open, from: name.raw, to: place)
            guard next != open else { continue }
            open = next
            held.append((place, (spaces[name] ?? []).union([name])))
        }
        let all = held.reduce(into: [open]) { texts, slot in
            texts = texts.flatMap { text in
                slot.names.map {
                    SpaceLuaArg.rename(in: text, from: slot.at, to: $0.raw)
                }
            }
        }
        return Set(all).subtracting([lua])
    }

    func renames(_ old: SpaceID, to new: SpaceID) -> Bool {
        spaces[old]?.contains(new) == true
    }

    func renames(_ old: String, to new: String) -> Bool {
        luas(from: old).contains(new)
    }

    func renames(_ old: GestureAction, to new: GestureAction) -> Bool {
        guard old != new else { return false }
        func isIt(_ old: LuaAction, _ new: LuaAction) -> Bool {
            var renamed = old
            renamed.lua = new.lua
            return renamed == new
                && (old.lua == new.lua || renames(old.lua, to: new.lua))
        }
        switch (old, new) {
        case (.run(let old), .run(let new)): return isIt(old, new)
        case (.split(let old), .split(let new)):
            var other = new
            other.arms = old.arms
            return other == old && old.arms.count == new.arms.count
                && old.arms.allSatisfy { key, arm in
                    new.arms[key].map { isIt(arm, $0) } == true
                }
        default: return false
        }
    }
}
