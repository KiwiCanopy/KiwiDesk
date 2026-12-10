/// What a draft renamed, stored name → drafted name (#3644, #3821).
/// A name one item left may be another's by now, so a reader asks
/// here and never compares names itself. An item deleted and added
/// again under a name the log holds reads as that item.
public struct RenameLog<Name: Hashable & Sendable>: Equatable, Sendable {
    public private(set) var names: [Name: Name]

    public init(_ names: [Name: Name] = [:]) { self.names = names }

    /// Logs that `old` is called `new` now. A new item under a freed
    /// name is not logged, and an entry deleted under `new` gives
    /// the name up.
    public mutating func log(from old: Name, to new: Name) {
        let stored = storedName(of: old)
        names = names.filter { $0.value != new && $0.value != old }
        if let stored, stored != new { names[stored] = new }
    }

    /// The stored name of what the draft calls `name`, itself where
    /// nothing renamed it; nil for a new item under a name another
    /// left.
    public func storedName(of name: Name) -> Name? {
        names.first { $0.value == name }?.key
            ?? (names[name] == nil ? name : nil)
    }

    /// The way back, drafted name → stored name.
    public var inverted: RenameLog {
        RenameLog(names.reduce(into: [:]) { $0[$1.value] = $1.key })
    }

    /// The renames that still pair a stored item with a drafted one.
    public func pairs(stored: Set<Name>, drafted: Set<Name>) -> RenameLog {
        RenameLog(
            names.filter {
                stored.contains($0.key) && drafted.contains($0.value)
            }
        )
    }
}
