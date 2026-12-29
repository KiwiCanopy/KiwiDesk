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
    /// The named profiles that hold it, the edited one among them; the
    /// others and the base keep theirs (#4393).
    case from(Set<String>)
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

    /// The value `profile` holds itself; nil where it follows.
    func own(_ key: String, for profile: String) -> Value? {
        entries[profile]?[key].flatMap { $0 }
    }

    /// The keys `profile` has an entry for, a left-out one included.
    func ownKeys(of profile: String) -> Set<String> {
        Set((entries[profile] ?? [:]).keys)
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
    /// or removes it (`value == nil`) per `removal`. A listed
    /// profile that already holds `value` as its own keeps it, equal
    /// to the base or not (#4398); a shared pick drops it.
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
                    guard entries[profile]?[key] != .some(value)
                    else { continue }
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

    /// Writes the shared value alone; every profile's own one stays,
    /// one equal to it included (#4461).
    public mutating func setShared(_ key: String, _ value: Value?) {
        setBase(key, value)
    }

    /// Writes `profile`'s own value alone, one equal to the shared
    /// value included, so a later shared one leaves it (#4461); nil
    /// leaves the key out there.
    mutating func setOwn(_ key: String, _ value: Value?, for profile: String) {
        setEntry(key, for: profile, .some(value))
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
        case .from(let names):
            for profile in profiles
            where names.contains(profile)
                && resolved(key, for: profile) == old
            {
                if base[key] == nil {
                    setEntry(key, for: profile, .none)
                } else {
                    leaveOut(key, [profile])
                }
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
