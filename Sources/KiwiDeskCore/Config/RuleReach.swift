import Foundation

/// Which profiles a rule reaches (#1393): the shared rule every
/// profile inherits, or an explicit list of profiles.
public enum RuleReach: Hashable, Sendable {
    /// The shared base rule. `joining` names the profiles whose
    /// own entry the save drops so they follow it.
    case shared(joining: Set<String>)
    /// These profiles get the value; the others keep what they
    /// had, and taking a rule away is a removal's.
    case listed(Set<String>)

    public var isShared: Bool {
        if case .shared = self { return true }
        return false
    }
}

/// Who wrote a rule snapshot: the Settings window, whose Save makes
/// its page what the screen does, or a write from outside it.
public enum RuleWriteOrigin: Sendable {
    case settings
    case outside
}

/// What removing a rule from the edited profile takes with it.
public enum RuleRemoval: Hashable, Sendable {
    /// The edited profile alone; the others keep theirs.
    case here
    /// Every profile holding this rule's value, and the base.
    case everywhere
}

/// One rule family across the shared base and every profile's
/// sparse override, keyed by the rule's subject (an app).
///
/// `entries[profile][key]` is that profile's own value, or `nil`
/// when it leaves an inherited rule out; an absent key follows
/// the base. Pure: built from the stored files, edited, and
/// re-encoded by the family adapters (`RuleReach+Families`).
public struct RuleReachTable<Value: Hashable & Sendable>: Equatable,
    Sendable
{
    public var base: [String: Value]
    public var entries: [String: [String: Value?]]
    /// Every profile, in listing order.
    public let profiles: [String]
    /// Keys a change touched — the only ones re-encoded.
    public private(set) var touched: [String: Set<String>] = [:]
    /// Whether the base was touched at all.
    public private(set) var baseTouched: Set<String> = []

    public init(
        base: [String: Value],
        entries: [String: [String: Value?]],
        profiles: [String]
    ) {
        self.base = base
        self.entries = entries
        self.profiles = profiles
    }

    /// The value `profile` resolves for `key`; nil when none.
    public func resolved(_ key: String, for profile: String) -> Value? {
        if let entry = entries[profile]?[key] { return entry }
        return base[key]
    }

    /// Every rule `profile` resolves.
    public func resolved(for profile: String) -> [String: Value] {
        var result = base
        for (key, entry) in entries[profile] ?? [:] {
            result[key] = entry
        }
        return result
    }

    /// Whether `profile` inherits `key` from the base.
    public func follows(_ key: String, _ profile: String) -> Bool {
        guard let base = base[key] else { return false }
        guard let entry = entries[profile]?[key] else { return true }
        return entry == base
    }

    /// The reach a stored rule has from `editing`'s page: shared
    /// when it follows the base, otherwise the profiles that
    /// resolve the same value.
    public func reach(of key: String, editing: String) -> RuleReach {
        if follows(key, editing) { return .shared(joining: []) }
        let value = resolved(key, for: editing)
        return .listed(
            Set(profiles.filter { resolved(key, for: $0) == value })
                .union([editing])
        )
    }

    /// Profiles that leave an inherited `key` out — they resolve
    /// nothing while the base holds it.
    public func leftOut(_ key: String) -> [String] {
        guard base[key] != nil else { return [] }
        return profiles.filter { entries[$0]?[key] == .some(nil) }
    }

    /// Profiles other than `editing` that resolve a DIFFERENT
    /// value for `key` — the ⚠ on the row.
    public func differing(_ key: String, editing: String) -> [String] {
        let value = resolved(key, for: editing)
        return profiles.filter {
            guard $0 != editing, let other = resolved(key, for: $0)
            else { return false }
            return other != value
        }
    }

    /// The reach a rule has before anyone picks one — the one
    /// policy the Settings encoder and an AI app's keep share
    /// (#1393, #1685): its stored reach, or for a NEW rule, shared
    /// on the loaded profile and the edited profile alone on a
    /// stored one. A rule the page leaves out is new here.
    public func defaultReach(
        of key: String,
        editing: String,
        isLoaded: Bool
    ) -> RuleReach {
        if resolved(key, for: editing) != nil {
            return reach(of: key, editing: editing)
        }
        return isLoaded ? .shared(joining: []) : .listed([editing])
    }

    /// Profiles whose resolved `keys` differ between `old` and this
    /// table — every profile a write of these keys reached.
    public func profilesChanged(
        from old: Self,
        keys: Set<String>
    ) -> [String] {
        profiles.filter { profile in
            keys.contains {
                old.resolved($0, for: profile) != resolved($0, for: profile)
            }
        }
    }

    /// Writes `value` for `key` from `editing`'s page at `reach`,
    /// or removes it (`value == nil`) per `removal`.
    public mutating func apply(
        _ key: String,
        value: Value?,
        reach: RuleReach,
        removal: RuleRemoval = .everywhere,
        editing: String
    ) {
        let old = resolved(key, for: editing)
        guard let value else {
            remove(key, old: old, removal: removal, editing: editing)
            return
        }
        switch reach {
        case .shared(let joining):
            // An entry equal to the old base READ as following it,
            // so it follows the new one too.
            if let oldBase = base[key] {
                for profile in profiles
                where entries[profile]?[key] == .some(oldBase) {
                    setEntry(key, for: profile, .none)
                }
            }
            setBase(key, value)
            setEntry(key, for: editing, .none)
            for profile in joining { setEntry(key, for: profile, .none) }
        case .listed(let members):
            // The ticked profiles get `value`; an unticked one keeps
            // what it resolved — taking a rule away is the removal's.
            for profile in profiles {
                if members.contains(profile) || profile == editing {
                    setEntry(
                        key,
                        for: profile,
                        base[key] == value ? .none : .some(value)
                    )
                } else if entries[profile]?[key] == .some(nil)
                    && base[key] == nil
                {
                    // A left-out mark with nothing left to leave out.
                    setEntry(key, for: profile, .none)
                }
            }
        }
    }

    /// A combo written for `key` takes it from `rivals` — keys bound
    /// to the same combo, which the caller names (only a family whose
    /// value is a combo has any). The base's rival leaves the base;
    /// a profile the user `ticked` gives its rival up; a profile that
    /// did not keeps its own rival, which wins on that combo, so it
    /// reads as leaving `key` out. `chord` reads the combo a key holds
    /// at a value — a key sequence carries its leader in its key — and
    /// a tick never gives up a rival `clashes` names, so `key` is left
    /// out there instead (#3124 ▸ Ruling 1).
    mutating func takeOver<Chord: Equatable>(
        _ key: String,
        value: Value,
        from old: Value?,
        rivals: [String],
        ticked: Set<String>,
        editing: String,
        chord: (String, Value) -> Chord,
        clashes: (String, String) -> Bool
    ) {
        let combo = chord(key, value)
        let previous = old.map { chord(key, $0) }
        func holds(_ rival: String, _ held: Value?, _ wanted: Chord?) -> Bool {
            guard let held, let wanted else { return false }
            return chord(rival, held) == wanted
        }
        if base[key] == value {
            for rival in rivals where holds(rival, base[rival], combo) {
                // An entry equal to it follows it, so goes with it.
                for profile in profiles
                where entries[profile]?[rival] == .some(base[rival]) {
                    setEntry(rival, for: profile, .none)
                }
                setBase(rival, nil)
            }
        }
        for profile in profiles
        where profile != editing && resolved(key, for: profile) == value {
            let held = rivals.filter {
                holds($0, resolved($0, for: profile), combo)
            }
            guard !held.isEmpty else { continue }
            if ticked.contains(profile),
                !held.contains(where: { clashes(key, $0) })
            {
                for rival in held { setEntry(rival, for: profile, .some(nil)) }
            } else {
                setEntry(key, for: profile, .some(nil))
            }
        }
        // When the shared combo moves, a "left out" that was only a
        // rival on the OLD combo ends — that profile follows again, as
        // its file will read — while a removal is re-written onto the
        // new combo, since the file stores it by combo.
        guard base[key] == value, previous != combo else { return }
        for profile in profiles
        where profile != editing && entries[profile]?[key] == .some(nil)
            && !rivals.contains(where: {
                holds($0, resolved($0, for: profile), combo)
            })
        {
            let rivalHeldOld = rivals.contains {
                holds($0, resolved($0, for: profile), previous)
            }
            if rivalHeldOld {
                setEntry(key, for: profile, .none)
            } else {
                touched[profile, default: []].insert(key)
            }
        }
    }

    /// Leaves `left` out of the shared `key`.
    private mutating func leaveOut(_ key: String, _ left: Set<String>) {
        for profile in left { setEntry(key, for: profile, .some(nil)) }
    }

    private mutating func remove(
        _ key: String,
        old: Value?,
        removal: RuleRemoval,
        editing: String
    ) {
        switch removal {
        case .here:
            if base[key] == nil {
                setEntry(key, for: editing, .none)
            } else {
                leaveOut(key, [editing])
            }
        case .everywhere:
            if base[key] == old { setBase(key, nil) }
            // Where another shared value survives, a holder of this
            // one is left out of it rather than handed it.
            var holders: Set<String> = []
            for profile in profiles {
                let entry = entries[profile]?[key]
                if entry == .some(old) {
                    if base[key] == nil {
                        setEntry(key, for: profile, .none)
                    } else {
                        holders.insert(profile)
                    }
                } else if entry == .some(nil) && base[key] == nil {
                    // A left-out mark goes with the rule it left out.
                    setEntry(key, for: profile, .none)
                }
            }
            if !holders.isEmpty { leaveOut(key, holders) }
        }
    }

    /// `.none` drops the entry (follow the base); `.some(nil)`
    /// leaves the rule out; `.some(v)` is the profile's own.
    private mutating func setEntry(
        _ key: String,
        for profile: String,
        _ entry: Value??
    ) {
        guard entries[profile]?[key] != entry else { return }
        switch entry {
        case .none: entries[profile]?.removeValue(forKey: key)
        case .some(let value):
            entries[profile, default: [:]].updateValue(
                value,
                forKey: key
            )
        }
        touched[profile, default: []].insert(key)
    }

    private mutating func setBase(_ key: String, _ value: Value?) {
        guard base[key] != value else { return }
        base[key] = value
        baseTouched.insert(key)
    }
}
