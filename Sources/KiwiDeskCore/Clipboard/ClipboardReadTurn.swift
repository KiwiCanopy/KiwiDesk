import Foundation

/// Whose turn it is to read the pasteboard (#4167). One read counts
/// at a time and the newest change waits behind it. An app that hangs
/// never hands over the data it promised, so a waiting change takes
/// over from a read that has run too long.
///
/// A read is started by `next`, reported once by `returned` when it is
/// off its thread, whether it still counts or not, and ended by
/// `finish` once its answer is kept.
struct ClipboardReadTurn {
    struct Read: Equatable {
        let id: Int
        let change: ClipboardWatch.Change
        /// When the change was seen, not when it is read.
        let date: Date
    }

    /// Ticks after which a read gives way to a newer change.
    static let patienceTicks = 10
    /// Reads that may be on a thread at once, abandoned ones included.
    static let readsAtOnce = 4

    private var waiting: (change: ClipboardWatch.Change, date: Date)?
    private var current: Int?
    private var lastID = 0
    private var ticks = 0
    private var out = 0

    /// Replaces a change already waiting.
    mutating func offer(_ change: ClipboardWatch.Change, date: Date) {
        waiting = (change, date)
    }

    /// Counts a tick; true where it abandons the read in flight.
    mutating func tick() -> Bool {
        guard current != nil else { return false }
        ticks += 1
        guard waiting != nil, ticks >= Self.patienceTicks
        else { return false }
        current = nil
        return true
    }

    /// The read to start now, nil while another one counts or too
    /// many still hang.
    mutating func next() -> Read? {
        guard current == nil, out < Self.readsAtOnce,
            let (change, date) = waiting
        else { return nil }
        waiting = nil
        ticks = 0
        out += 1
        lastID += 1
        current = lastID
        return Read(id: lastID, change: change, date: date)
    }

    func counts(_ id: Int) -> Bool { current == id }

    /// The read is off its thread; false where its answer is dropped.
    mutating func returned(_ id: Int) -> Bool {
        out -= 1
        return counts(id)
    }

    /// Ends the read; false where it was abandoned meanwhile.
    mutating func finish(_ id: Int) -> Bool {
        guard counts(id) else { return false }
        current = nil
        return true
    }

    /// Drops every change. Reads still on a thread go on counting
    /// against `readsAtOnce`, across a restart too.
    mutating func cancel() {
        waiting = nil
        current = nil
    }
}
