import Foundation

/// One of an action's shared keys past the filed one, re-recorded on a
/// page: `old` became `value`, nil for a key added there (#4312).
public struct SharedKeyMove: Equatable, Sendable {
    var key: String
    var old: String?
    var value: String
}

extension RuleReachTable where Value == String {
    /// Lays `moves` over this table, each as `applyKey` writes a filed
    /// key: a profile that left the old one out leaves the new one out,
    /// one whose own action holds the chord keeps it unless `picks`
    /// ticked it, and the shared rival loses it. `stored` is the table
    /// the page was opened on, since an earlier write may have taken
    /// the old chord.
    public mutating func applySharedMoves(
        _ moves: [SharedKeyMove],
        stored: Self,
        picks: [String: RuleReach],
        editing: String
    ) {
        for move in moves {
            var ticked: Set<String> = []
            if case .shared(let joining) = picks[move.key] {
                ticked = joining
            }
            moveShared(move, stored: stored, ticked: ticked, editing: editing)
        }
    }

    /// Files the key at its old value, moves that, and puts the filed
    /// one back.
    private mutating func moveShared(
        _ move: SharedKeyMove,
        stored: Self,
        ticked: Set<String>,
        editing: String
    ) {
        let key = move.key
        var table = self
        table.base[key] = move.old
        for profile in profiles {
            let holds =
                move.old.map(stored.values(key, for: profile).contains)
                ?? true
            if holds {
                table.entries[profile]?.removeValue(forKey: key)
            } else {
                table.entries[profile, default: [:]]
                    .updateValue(nil, forKey: key)
            }
        }
        var before = stored
        before.base[key] = move.old
        table.applyKeys(
            [
                KeyWrite(
                    key: key,
                    value: move.value,
                    reach: .shared(joining: ticked)
                )
            ],
            editing: editing,
            before: before
        )
        let holders = profiles.filter {
            $0 == editing || table.resolved(key, for: $0) == move.value
        }
        table.base[key] = base[key]
        table.baseTouched.insert(key)
        table.baseExtras[key] = Self.replacing(
            move,
            in: baseExtras[key] ?? []
        )
        for profile in profiles {
            let filed = entries[profile]?[key]
            let holds = holders.contains(profile)
            var further = (sharedExtras[profile]?[key] ?? []).filter {
                $0 != move.old && $0 != move.value
            }
            if let old = move.old, filed == .some(old) {
                // This profile leaves the first one out and files this.
                let next =
                    holds
                    ? move.value
                    : further.isEmpty ? nil : further.removeFirst()
                table.entries[profile]?.updateValue(next, forKey: key)
                table.touched[profile, default: []].insert(key)
            } else {
                if let filed {
                    table.entries[profile, default: [:]]
                        .updateValue(filed, forKey: key)
                } else {
                    table.entries[profile]?.removeValue(forKey: key)
                }
                if holds { further.append(move.value) }
            }
            table.sharedExtras[profile, default: [:]][key] =
                further.isEmpty ? nil : further
        }
        self = table
    }

    private static func replacing(
        _ move: SharedKeyMove,
        in values: [String]
    ) -> [String] {
        var result = values.filter { $0 != move.value }
        if let at = result.firstIndex(where: { $0 == move.old }) {
            result[at] = move.value
        } else {
            result.append(move.value)
        }
        return result
    }
}
