import Foundation

/// A monitor combination belongs to one profile: the one most
/// recently stored or loaded with it (#1530).
extension ProfileManager {
    /// Strips the combination `monitors` from every OTHER profile,
    /// whatever counts it knows (#3644), so `name` alone holds it.
    /// Returns the profiles that lost it, sorted; a profile that
    /// takes no write ends it as a `ProfileClaimFailed`.
    ///
    /// Non-adopting writes only. The caller writes `name`'s own set
    /// first. Boot calls this only through the one-time
    /// `settleSharedSets`; a duplicate hand-edited in later
    /// resolves as `match` always has.
    @discardableResult
    func claim(
        _ monitors: [String],
        for name: String
    ) throws -> [String] {
        var released: [String] = []
        for var other in allProfiles() where other.name != name {
            guard Self.strip(monitors, from: &other) else { continue }
            do {
                try write(other)
            } catch {
                throw ProfileClaimFailed(
                    claimant: name,
                    holder: other.name,
                    released: released.sorted(),
                    cause: error
                )
            }
            released.append(other.name)
        }
        return released.sorted()
    }

    /// The one release a claim and a forget share (#1530, #3324):
    /// `profile` gives up `monitors`; false when it holds no such
    /// set. A per-Mac default it leaves dormant stays (#3648). The
    /// caller writes `profile`.
    static func strip(
        _ monitors: [String],
        from profile: inout Profile
    ) -> Bool {
        profile.release(monitors)
    }
}
