import KiwiDeskCore

/// The windows picked up to be dropped elsewhere, by KiwiHub's
/// Spaces side (#1229) and the Space overview (#4528).
struct WindowCarry: Equatable {
    /// In pick order, which is the order they are dropped in.
    private(set) var ids: [WindowID] = []
    /// True once the search is edited during the carry, until the
    /// next pick-up or the carry's end: the search then steers the
    /// carry (#3624).
    private(set) var queryLeads = false

    var isActive: Bool { !ids.isEmpty }

    func contains(_ id: WindowID) -> Bool { ids.contains(id) }

    /// Picks `id` up, or puts it back.
    mutating func toggle(_ id: WindowID) {
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
            if ids.isEmpty { queryLeads = false }
        } else {
            ids.append(id)
            queryLeads = false
        }
    }

    /// Lets go of the windows that are gone.
    mutating func keep(_ stands: (WindowID) -> Bool) {
        ids.removeAll { !stands($0) }
        if ids.isEmpty { queryLeads = false }
    }

    /// Puts every window back.
    mutating func cancel() { self = WindowCarry() }

    mutating func noteQuery(_ text: String) {
        queryLeads = isActive && !text.isEmpty
    }

    /// What a drag of `id` takes along: every picked window where it
    /// is one of them.
    func dragged(_ id: WindowID) -> [WindowID] {
        contains(id) ? ids : [id]
    }
}
