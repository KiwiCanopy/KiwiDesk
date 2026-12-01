import Foundation

/// The sets of one screen count a profile could take on the Profiles
/// page (#3768), and whether the profile knows that count already.
public struct ClaimableSetGroup: Equatable, Sendable {
    public let count: Int
    public let known: Bool
    public let sets: [ClaimableMonitorSet]
}

extension KiwiCore {
    /// The sets `name` could take, by screen count (#3768): every set
    /// a profile holds and the connected one, minus `name`'s own. The
    /// counts `name` knows come first, a dormant one included, then
    /// the others, each ascending; a count with nothing to take is
    /// left out. Each group is `monitorSets(count:)`'s, in its order.
    public func claimableMonitorSetGroups(
        for name: String
    ) -> [ClaimableSetGroup] {
        guard let profile = try? profiles.read(name: name)
        else { return [] }
        let own = Set(profile.monitorSets.map(\.sortedKey))
        var counts = Set(
            profiles.allProfiles().flatMap {
                $0.monitorSets.map(\.monitors.count)
            }
        )
        counts.insert(liveFingerprints.count)
        return
            counts
            .filter { $0 > 0 }
            .sorted {
                (profile.knows(count: $0) ? 0 : 1, $0)
                    < (profile.knows(count: $1) ? 0 : 1, $1)
            }
            .compactMap { count in
                let sets = monitorSets(count: count).filter {
                    !own.contains(MonitorSet(monitors: $0.monitors).sortedKey)
                }
                guard !sets.isEmpty else { return nil }
                return ClaimableSetGroup(
                    count: count,
                    known: profile.knows(count: count),
                    sets: sets
                )
            }
    }
}
