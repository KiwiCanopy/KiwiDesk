import Foundation

/// What a profile stores of its Spaces' arrangement beside their
/// layouts (#4480), as the keep document holds it under
/// `KeepRoot.arrangement`: the fallback Space, the lineups, the Screen
/// pins at the live screen count and the screen numbers.
struct KeepArrangement {
    static let fallbackSpace = [KeepRoot.arrangement, "fallback_space"]
    static let screenOrder = [KeepRoot.arrangement, "screen_order"]
    static let lineups = [KeepRoot.arrangement, "lineups"]
    static let pins = [KeepRoot.arrangement, "pins"]

    var fallback: SpaceID?
    var lineups: [Lineup]
    /// As slots, never as the runtime's fingerprints: a renumber
    /// moves the screens, and a pin follows its number.
    var pins: [SpaceID: ScreenSlotKey]
    /// The order a save stores, never one the fit rule made. Always
    /// there, so a save that ends the session's renumber leaves the
    /// value as it was.
    var order: ScreenOrder

    var json: JSONValue {
        var lists: [String: JSONValue] = [:]
        for lineup in lineups {
            lists[lineup.name] = JSONValue(encoding: lineup)
        }
        var slots: [String: JSONValue] = [:]
        for (space, slot) in pins {
            slots[space.raw] = .string(slot.description)
        }
        var fields: [String: JSONValue] = [
            Self.lineups[1]: .object(lists),
            Self.pins[1]: .object(slots),
            Self.screenOrder[1]: .array(
                order.fingerprints.map(JSONValue.string)
            ),
        ]
        fields[Self.fallbackSpace[1]] = fallback.map { .string($0.raw) }
        return .object(fields)
    }

    /// Whether `path` is spelled as one of the leaves; what it names
    /// may be absent, as an unpinned Space's pin is.
    static func isLeaf(_ path: [String]) -> Bool {
        switch path.count {
        case 2: path == fallbackSpace || path == screenOrder
        case 3: isLineup(path) || isPin(path)
        default: false
        }
    }

    static func isLineup(_ path: [String]) -> Bool {
        path.starts(with: lineups)
    }

    static func isPin(_ path: [String]) -> Bool {
        path.starts(with: pins)
    }

    /// The leaf `path` lies in: a lineup is one value.
    static func clipped(_ path: [String]) -> [String] {
        isLineup(path) ? Array(path.prefix(lineups.count + 1)) : path
    }

    /// Only `save_profile` stores it: the save alone settles whose the
    /// connected screens are (#4480).
    static func needsSave(_ path: [String]) -> Bool {
        isPin(path) || path == screenOrder
    }

    /// The Spaces the leaf at `path` names in `document`.
    static func spaces(
        at path: [String],
        in document: JSONValue
    ) -> Set<SpaceID> {
        guard let value = KeepPointer.value(at: path, in: document) else {
            return []
        }
        if isPin(path) { return [SpaceID(path[2])] }
        if path == fallbackSpace {
            return Set(value.stringValue.map { [SpaceID($0)] } ?? [])
        }
        guard isLineup(path),
            let cells = value.objectValue?["spaces"]?.objectValue
        else { return [] }
        return Set(cells.values.compactMap(\.stringValue).map { SpaceID($0) })
    }
}

extension TouchedLeaf {
    /// Whether nothing is left to keep: no value, or a lineup that lost
    /// its last cell, which no command can define.
    public var isEmptied: Bool {
        guard let value else { return true }
        guard let path = KeepPointer.path(id), path.count == 3,
            KeepArrangement.isLineup(path)
        else { return false }
        return value.objectValue?["spaces"]?.objectValue?.isEmpty ?? false
    }
}

extension KeepJudge {
    /// Where an arrangement leaf stands. One saved reads as stored,
    /// also where no keep could have written it, or the AI app would
    /// be told of it for good.
    func arrangementVerdict(of path: [String]) -> TouchedLeaf {
        func leaf(
            _ owner: KeepOwner,
            _ refusal: NotKeepable? = nil,
            stored: Bool = false
        ) -> TouchedLeaf {
            TouchedLeaf(
                id: KeepPointer.string(path),
                owner: owner,
                notKeepable: refusal,
                stored: stored,
                value: KeepPointer.value(at: path, in: live)
            )
        }
        guard KeepArrangement.isLeaf(path) else {
            return leaf(.none, .unknown)
        }
        guard guiManaged else { return leaf(.initLua, .luaOwned) }
        guard let profile, stored != nil else {
            return leaf(.none, profileIsNewer ? .newerFormat : .noProfile)
        }
        // Absent on both sides is a value set and taken back.
        if holds(path) { return leaf(.profile, stored: true) }
        if KeepArrangement.needsSave(path) {
            return leaf(.profile, .savedWithProfile)
        }
        let named = KeepArrangement.spaces(at: path, in: live)
        return named.isSubset(of: profile.declaredSpaces)
            ? leaf(.profile) : leaf(.none, .temporarySpace)
    }
}

extension KiwiCore {
    /// The arrangement as live holds it, off adoption state alone: a
    /// report takes it twice per command.
    var liveKeepArrangement: KeepArrangement {
        KeepArrangement(
            fallback: fallbackSpace,
            lineups: lineups.configured,
            pins: storedPins(),
            order: savedScreenOrder
        )
    }

    /// The lineups `leaves` name, as live orders them; a deleted one
    /// last.
    func keptLineups(_ leaves: [TouchedLeaf]) -> [KeptLeaves.KeptLineup] {
        typealias Kept = KeptLeaves.KeptLineup
        let names: [String] = leaves.compactMap { leaf in
            guard let path = KeepPointer.path(leaf.id),
                KeepArrangement.isLineup(path)
            else { return nil }
            return path[2]
        }
        let live = lineups.configured
        let there: [Kept] = live.compactMap { lineup in
            names.contains(lineup.name) ? Kept(lineup.name, lineup) : nil
        }
        let gone = names.filter { live.named($0) == nil }
        return there + gone.map { Kept($0, nil) }
    }

    /// The arrangement `profile`'s file holds, on the live screens.
    func storedKeepArrangement(of profile: Profile) -> KeepArrangement {
        KeepArrangement(
            fallback: profile.fallbackSpace,
            lineups: profile.lineups ?? [],
            pins: storedArrangement(
                of: profile,
                in: screenOrder(for: profile)
            ),
            order: screenOrder(holding: profile.monitorSets)
        )
    }
}
