import Foundation

/// A monitor combination belongs to one profile: the one most
/// recently stored or loaded with it (#1530).
extension ProfileManager {
    /// Strips the combination `monitors` from every OTHER profile
    /// of that screen count, so `name` alone holds it. Returns the
    /// profiles that lost it, sorted.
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
        for var other in allProfiles()
        where other.name != name
            && other.monitorCount == monitors.count
        {
            guard Self.strip(monitors, from: &other) else { continue }
            try write(other)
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
