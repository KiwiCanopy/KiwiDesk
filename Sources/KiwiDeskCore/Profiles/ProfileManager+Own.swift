import Foundation

/// Which profiles are the user's own (#3644 ▸ newcomers ruling 5):
/// every profile but the Starter, which a user Save never writes.
extension ProfileManager {
    /// The readable profiles the user saved — `isStarterSetup`
    /// false — sorted by name. The one split the newcomer gate, the
    /// New Screen Setup preselection and the Profiles page share.
    public var ownProfiles: [Profile] {
        scan().compactMap { try? $0.result.get() }
            .filter { !$0.isStarterSetup }
    }

    /// Whether the user saved a profile of their own. A file that
    /// does not decode counts as theirs: only the seed and a
    /// Standard's apply stamp the Starter, and an unreadable file
    /// says nothing either way, so the window keeps asking.
    public var hasOwnProfile: Bool {
        scan().contains { entry in
            guard case .success(let profile) = entry.result else {
                return true
            }
            return !profile.isStarterSetup
        }
    }
}
