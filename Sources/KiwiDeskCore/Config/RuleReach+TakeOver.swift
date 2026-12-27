import Foundation

// A chord written for one action leaves the others that hold it
// (#1393), as their filed value or a further one (#4312).

extension RuleReachTable {
    /// A combo written for `key` takes it from `rivals` — keys bound
    /// to the same combo, which the caller names (only a family whose
    /// value is a combo has any). The base's rival leaves the base;
    /// a profile the user `ticked` gives its rival up; a profile that
    /// did not keeps its own rival, which wins on that combo, so it
    /// reads as leaving `key` out. A rival's other values stay.
    /// `before` is the table ahead of the write.
    /// `chord` reads the combo a key holds at a value — a key sequence
    /// carries its leader in its key — and a tick never gives up a
    /// rival `clashes` names, so `key` is left out there instead
    /// (#3124 ▸ Ruling 1).
    mutating func takeOver<Chord: Equatable>(
        _ key: String,
        value: Value,
        before: Self,
        rivals: [String],
        ticked: Set<String>,
        editing: String,
        chord: (String, Value) -> Chord,
        clashes: (String, String) -> Bool
    ) {
        let combo = chord(key, value)
        let previous = before.base[key].map { chord(key, $0) }
        func holds(
            _ rival: String,
            _ profile: String,
            _ wanted: Chord?,
            in table: Self
        ) -> Bool {
            guard let wanted else { return false }
            return table.values(rival, for: profile).contains {
                chord(rival, $0) == wanted
            }
        }
        if base[key] == value {
            for rival in rivals {
                giveUpShared(rival) { chord(rival, $0) == combo }
            }
        }
        for profile in profiles
        where profile != editing && resolved(key, for: profile) == value {
            let held = rivals.filter {
                holds($0, profile, combo, in: self)
            }
            guard !held.isEmpty else { continue }
            if ticked.contains(profile),
                !held.contains(where: { clashes(key, $0) })
            {
                for rival in held {
                    giveUp(rival, for: profile) { chord(rival, $0) == combo }
                }
                // Its file held the rival over the shared row, which
                // reads as left out once the rival goes.
                touched[profile, default: []].insert(key)
            } else {
                setEntry(key, for: profile, .some(nil))
            }
        }
        // When the shared combo moves, a "left out" that was only a
        // rival on the OLD combo ends — that profile follows again, as
        // its file will read — while a removal is re-written onto the
        // new combo, since the file stores it by combo.
        guard base[key] == value, previous != combo else { return }
        // A mark left on the rival that held this combo would hide `key`
        // instead, so that profile's file is written again (#4312).
        for profile in profiles
        where profile != editing && follows(key, profile)
            && rivals.contains(where: { rival in
                before.baseValues(rival).contains {
                    chord(rival, $0) == combo
                } && !holds(rival, profile, combo, in: before)
            })
        {
            touched[profile, default: []].insert(key)
        }
        // One holding another value has the old combo left out by its
        // own mark or row, so its file is written again too (#4312).
        for profile in profiles
        where profile != editing && !follows(key, profile)
            && resolved(key, for: profile) != nil
        {
            touched[profile, default: []].insert(key)
        }
        for profile in profiles
        where profile != editing && entries[profile]?[key] == .some(nil)
            && !rivals.contains(where: {
                holds($0, profile, combo, in: self)
            })
        {
            if rivals.contains(where: {
                holds($0, profile, previous, in: before)
            }) {
                setEntry(key, for: profile, .none)
            } else {
                touched[profile, default: []].insert(key)
            }
        }
    }

    /// The base's `key` without its values `gone` names; a further
    /// shared one is filed in place of the first. A profile keeps the
    /// shared ones it held and gains none.
    mutating func giveUpShared(
        _ key: String,
        _ gone: (Value) -> Bool
    ) {
        let shared = baseValues(key)
        let left = shared.filter { !gone($0) }
        guard left.count < shared.count else { return }
        var kept: [String: [Value]] = [:]
        for profile in profiles {
            guard let value = resolved(key, for: profile),
                shared.contains(value), gone(value)
            else { continue }
            kept[profile] = left.filter(
                values(key, for: profile).contains
            )
        }
        setBase(key, left.first)
        baseTouched.insert(key)
        let further = Array(left.dropFirst())
        baseExtras[key] = further.isEmpty ? nil : further
        for profile in profiles {
            sharedExtras[profile]?[key]?.removeAll(where: gone)
        }
        for (profile, held) in kept {
            if left.isEmpty || held.first == left.first {
                setEntry(key, for: profile, .none)
            } else {
                setEntry(key, for: profile, .some(held.first))
            }
        }
    }

    /// `profile`'s `key` without its values `gone` names; its next one
    /// is filed where the first went.
    private mutating func giveUp(
        _ key: String,
        for profile: String,
        _ gone: (Value) -> Bool
    ) {
        let left = values(key, for: profile).filter { !gone($0) }
        let filed = resolved(key, for: profile)
        extras[profile]?[key]?.removeAll(where: gone)
        sharedExtras[profile]?[key]?.removeAll(where: gone)
        touched[profile, default: []].insert(key)
        guard let filed, gone(filed) else { return }
        guard let next = left.first else {
            setEntry(key, for: profile, .some(nil))
            return
        }
        setEntry(key, for: profile, base[key] == next ? .none : .some(next))
        extras[profile]?[key]?.removeAll { $0 == next }
    }
}
