import Foundation

/// Which profiles are the user's own (#3644 ▸ newcomers ruling 5):
/// every profile but the Starter, which a user Save never writes.
extension ProfileManager {
    /// The readable profiles the user saved — `isStarterSetup`
    /// false — sorted by name. COST: decodes every profile file.
    public var ownProfiles: [Profile] {
        scan().compactMap { try? $0.result.get() }
            .filter { !$0.isStarterSetup }
    }

    /// Whether the user saved a profile of their own — the newcomer
    /// gate on the New Screen Setup ask. A file that does not decode
    /// counts as theirs, which `ownProfiles` cannot list: only the
    /// seed and a Standard's apply stamp the Starter, so the window
    /// keeps asking. COST: decodes every profile file, once per
    /// unmatched screen change.
    public var hasOwnProfile: Bool {
        scan().contains { entry in
            guard case .success(let profile) = entry.result else {
                return true
            }
            return !profile.isStarterSetup
        }
    }
}
