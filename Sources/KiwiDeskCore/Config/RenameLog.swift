/// A draft's rename log, stored name → drafted name (#3644, #3821).
/// A name one item left may be another's by now, so a reader asks
/// for the stored side here and never compares names itself.
extension Dictionary where Key == Value {
    /// The stored name of what the draft calls `name`, itself where
    /// nothing renamed it; nil for a new item under a name another
    /// left.
    public func storedName(of name: Key) -> Key? {
        first { $0.value == name }?.key ?? (self[name] == nil ? name : nil)
    }

    /// Logs that `old` is called `new` now. A new item is not logged,
    /// and an entry deleted under `new` gives the name up.
    public mutating func logRename(from old: Key, to new: Key) {
        let stored = storedName(of: old)
        self = filter { $0.value != new && $0.value != old }
        if let stored, stored != new { self[stored] = new }
    }
}
