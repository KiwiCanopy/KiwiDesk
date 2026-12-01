import Foundation

/// Which profiles are the user's own (#3644 ▸ newcomers ruling 5):
/// every profile but the Starter, which a user Save never writes.
/// The one split the newcomer gate, the Profiles page and KiwiHub
/// share (#3644 ▸ Profiles page split ruling 4).
extension ProfileManager {
    /// Whether the user saved a profile of their own — the newcomer
    /// gate on the New Screen Setup ask. A file that does not decode
    /// counts as theirs: only the seed and a Standard's apply stamp
    /// the Starter, so the window keeps asking. COST: decodes every
    /// profile file, once per unmatched screen change.
    public var hasOwnProfile: Bool { !partition().own.isEmpty }

    /// The user's own profiles by file name, sorted, an undecodable
    /// file among them as for `hasOwnProfile`, and the one Starter
    /// row (`starterRow(connected:among:)`). COST: decodes every
    /// profile file once.
    public func profileSplit(
        connected: Int
    ) -> (own: [String], starter: String?) {
        let (own, starters) = partition()
        return (own, starterRow(connected: connected, among: starters))
    }

    /// Own file names and decoded Starter files, one decode each.
    private func partition() -> (own: [String], starters: [Profile]) {
        var own: [String] = []
        var starters: [Profile] = []
        for entry in scan() {
            guard case .success(let profile) = entry.result else {
                own.append(entry.name)
                continue
            }
            if profile.isStarterSetup {
                starters.append(profile)
            } else {
                own.append(entry.name)
            }
        }
        return (own, starters)
    }

    /// The one Starter file a list shows for every Starter file
    /// among `profiles` (per count, or a tour's copy): the loaded
    /// one, else one that knows `connected` screens, else one this
    /// Mac last used with some count, else the first by name; nil
    /// with none (split ruling 2). Nothing dates a use, so the
    /// last-used rung takes the highest count's entry first.
    public func starterRow(
        connected: Int,
        among profiles: [Profile]
    ) -> String? {
        let starters = profiles.filter(\.isStarterSetup)
        if let current = currentName,
            starters.contains(where: { $0.name == current })
        {
            return current
        }
        let used = machineFile().lastProfiles
        let knowing = starters.filter { $0.knows(count: connected) }
        if let pick = knowing.first(where: { $0.id == used[connected] })
            ?? knowing.first
        {
            return pick.name
        }
        for count in used.keys.sorted(by: >) {
            if let pick = starters.first(where: { $0.id == used[count] }) {
                return pick.name
            }
        }
        return starters.first?.name
    }
}
