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
    public var hasOwnProfile: Bool { !ownProfileNames.isEmpty }

    /// The user's own profiles by file name, sorted; an undecodable
    /// file is theirs, as for `hasOwnProfile`. COST: decodes every
    /// profile file.
    public var ownProfileNames: [String] {
        scan().compactMap { entry in
            guard case .success(let profile) = entry.result else {
                return entry.name
            }
            return profile.isStarterSetup ? nil : entry.name
        }
    }

    /// The one Starter file a list shows for every Starter file
    /// (per count, or a tour's copy): the loaded one, else one that
    /// knows `connected` screens, else the one this Mac last used
    /// with some count, else the first by name; nil with none
    /// (split ruling 2). COST: decodes every profile file.
    public func starterRow(connected: Int) -> String? {
        let starters = allProfiles().filter(\.isStarterSetup)
        if let current = currentName,
            starters.contains(where: { $0.name == current })
        {
            return current
        }
        let used = machineFile().lastProfiles
        let lastHere = used[connected]
        let knowing = starters.filter { $0.knows(count: connected) }
        if let pick = knowing.first(where: { $0.id == lastHere })
            ?? knowing.first
        {
            return pick.name
        }
        // Higher counts first: a stable order where nothing dates
        // the uses.
        for count in used.keys.sorted(by: >) {
            if let pick = starters.first(where: { $0.id == used[count] }) {
                return pick.name
            }
        }
        return starters.first?.name
    }
}
