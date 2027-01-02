import Foundation

extension ProfileManager {
    /// The `names` no saved profile answers to, by its file's name or
    /// by the name stored in it, which a file renamed by hand keeps.
    /// None where no file is listed: an unreadable directory lists
    /// empty too, so that proves none gone.
    func missingOnDisk(_ names: Set<String>) -> Set<String> {
        let files = Set(list())
        let unlisted = names.subtracting(files)
        guard !files.isEmpty, !unlisted.isEmpty else { return [] }
        return unlisted.subtracting(allProfiles().map(\.name))
    }
}
