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
    /// The rule as the edited profile has it (#4448): a shared one
    /// goes with the base, an own one from each profile with an equal
    /// own value, and with the base where that is every profile.
    case everywhere
    /// The named profiles that hold it, the edited one among them,
    /// shared or their own; the others and the base keep theirs
    /// (#4393), save that naming every profile takes an equal base too.
    case from(Set<String>)
    /// The shared rule, where "All profiles" was ticked on the page:
    /// gone for the edited profile, those `joining` it and every
    /// follower. An own value the tick did not join stays (#4590).
    case shared(joining: Set<String>)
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

    /// Whether `profile` inherits `key` from the base: an entry makes
    /// the value its own, equal to the base or not (#4448).
    public func follows(_ key: String, _ profile: String) -> Bool {
        base[key] != nil && entries[profile]?[key] == nil
    }

    /// The profiles with `editing`'s value on the same ground, `editing`
    /// too: those that follow where it follows, else those that own it.
    public func sharers(of key: String, editing: String) -> Set<String> {
        let value = resolved(key, for: editing)
        let following = follows(key, editing)
        return Set(
            profiles.filter {
                value != nil && resolved(key, for: $0) == value
                    && follows(key, $0) == following
            }
        ).union([editing])
    }

    /// The reach a stored rule has from `editing`'s page: shared
    /// when it follows the base, otherwise the profiles that own the
    /// same value.
    public func reach(of key: String, editing: String) -> RuleReach {
        if follows(key, editing) { return .shared(joining: []) }
        return .listed(sharers(of: key, editing: editing))
    }

    /// Profiles that leave an inherited `key` out — they resolve
    /// nothing while the base holds it.
    public func leftOut(_ key: String) -> [String] {
        guard base[key] != nil else { return [] }
        return profiles.filter { entries[$0]?[key] == .some(nil) }
    }

    /// The profiles with a value for `key` that is not `editing`'s:
    /// another one, or an equal one that is the shared value to one of
    /// the two and its own to the other (#4448).
    public func differing(_ key: String, editing: String) -> [String] {
        let sharers = sharers(of: key, editing: editing)
        return profiles.filter {
            resolved(key, for: $0) != nil && !sharers.contains($0)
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

    /// Profiles whose `keys` differ between `old` and this table, in
    /// value or in whether they follow the base (#4448) — every profile
    /// a write of these keys reached.
    public func profilesChanged(
        from old: Self,
        keys: Set<String>
    ) -> [String] {
        profiles.filter { profile in
            keys.contains {
                old.resolved($0, for: profile) != resolved($0, for: profile)
                    || old.follows($0, profile) != follows($0, profile)
            }
        }
    }

    /// Writes `value` for `key` from `editing`'s page at `reach`,
    /// or removes it (`value == nil`) per `removal`. A listed profile
    /// gets `value` as its own, equal to the base or not, and a later
    /// shared one leaves it; only a shared pick that names the profile
    /// has it follow again (#4398, #4448).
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
            setBase(key, value)
            setEntry(key, for: editing, .none)
            for profile in joining { setEntry(key, for: profile, .none) }
        case .listed(let members):
            // The ticked profiles get `value`; an unticked one keeps
            // what it resolved — taking a rule away is the removal's.
            for profile in profiles {
                if members.contains(profile) || profile == editing {
                    setEntry(key, for: profile, .some(value))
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
            if old != nil, base[key] == old, names.isSuperset(of: profiles) {
                setBase(key, nil)
                for profile in profiles
                where entries[profile]?[key] == .some(old) {
                    setEntry(key, for: profile, .none)
                }
                dropIdleMarks(key)
                return
            }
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
        case .shared(let joining):
            // A rule the files never gave the page is not the one ticked.
            guard old != nil else { return }
            _ = release(
                key,
                reach: .shared(joining: joining),
                editing: editing
            )
        case .everywhere:
            // An own value takes an equal shared one with it only where
            // every profile owns it: the trash names its owners (#4448).
            let sharers = sharers(of: key, editing: editing)
            if follows(key, editing)
                || base[key] == old && sharers.isSuperset(of: profiles)
            {
                setBase(key, nil)
                // An own value equal to the shared one stays.
                for profile in sharers { setEntry(key, for: profile, .none) }
                dropIdleMarks(key)
                return
            }
            // Where another shared value survives, a holder of this
            // one is left out of it rather than handed it.
            var holders: Set<String> = []
            for profile in profiles {
                guard entries[profile]?[key] == .some(old) else { continue }
                if base[key] == nil {
                    setEntry(key, for: profile, .none)
                } else {
                    holders.insert(profile)
                }
            }
            dropIdleMarks(key)
            if !holders.isEmpty { leaveOut(key, holders) }
        }
    }

    /// `.none` drops the entry (follow the base); `.some(nil)`
    /// leaves the rule out; `.some(v)` is the profile's own.
    mutating func setEntry(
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

    mutating func setBase(_ key: String, _ value: Value?) {
        guard base[key] != value else { return }
        base[key] = value
        baseTouched.insert(key)
    }
}
