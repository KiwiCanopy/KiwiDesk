/// A rule that got another key (#4419): the old one goes from every
/// profile the row is written in, and the rest keep what they had.
extension RuleReachTable {
    /// Takes `key` from the profiles `reach` names, `editing` too, and
    /// the shared rule with it where that is every profile or a shared
    /// reach. Returns the profiles a shared reach passes by: they left
    /// the old rule out, or have one of their own that stays.
    public mutating func release(
        _ key: String,
        reach: RuleReach,
        editing: String
    ) -> Set<String> {
        switch reach {
        case .listed(let members):
            let losing = members.union([editing])
            if losing.isSuperset(of: profiles) { setBase(key, nil) }
            for profile in profiles
            where losing.contains(profile)
                && resolved(key, for: profile) != nil
            {
                setEntry(
                    key,
                    for: profile,
                    base[key] == nil ? .none : .some(nil)
                )
            }
            dropIdleMarks(key)
            return []
        case .shared(let joining):
            let joined = joining.union([editing])
            let kept = Set(
                profiles.filter { profile in
                    // An entry equal to the base reads as following it.
                    guard !joined.contains(profile),
                        let entry = entries[profile]?[key]
                    else { return false }
                    return entry == nil || entry != base[key]
                }
            )
            setBase(key, nil)
            for profile in profiles where !kept.contains(profile) {
                setEntry(key, for: profile, .none)
            }
            dropIdleMarks(key)
            return kept
        }
    }

    /// Gives `profile` back what it had on `key` before a shared rule
    /// took it: `value`, or the rule left out.
    public mutating func restore(
        _ key: String,
        for profile: String,
        to value: Value?
    ) {
        guard resolved(key, for: profile) != value else { return }
        setEntry(key, for: profile, .some(value))
    }

    /// A left-out mark goes with the shared rule it left out.
    private mutating func dropIdleMarks(_ key: String) {
        guard base[key] == nil else { return }
        for profile in profiles where entries[profile]?[key] == .some(nil) {
            setEntry(key, for: profile, .none)
        }
    }
}
