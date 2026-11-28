import Foundation

/// Monitor-set profile matching queries for ProfileManager.
extension ProfileManager {
    /// Matches a live monitor set: exact stored set (sorted
    /// arrays, ties alphabetical) → this Mac's default for the
    /// count (#3648) → none (the caller composes the Standard).
    public func match(fingerprints: [String]) -> ProfileMatch {
        let profiles = allProfiles()
        if let exact = profiles.first(where: {
            $0.set(matching: fingerprints) != nil
        }) {
            return .exact(exact)
        }
        if let fallback = defaultProfile(count: fingerprints.count) {
            return .countDefault(fallback)
        }
        return .none
    }
}
