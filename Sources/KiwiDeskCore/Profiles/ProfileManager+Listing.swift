import Foundation

extension ProfileManager {
    /// The saved profiles' names, or nil where none is listed: an
    /// unreadable directory lists empty too, so that proves none gone.
    var namesOnDisk: Set<String>? {
        let saved = Set(list())
        return saved.isEmpty ? nil : saved
    }
}
