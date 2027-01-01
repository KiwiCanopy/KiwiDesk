import KiwiDeskCore

/// KiwiHub's list read again while it is open (#3951): what is gone
/// leaves, what appeared joins its section, and nothing else moves,
/// since a key pressed again acts on the order drawn (#3135). "Here"
/// is the fresh reading's, which the fresh rows were judged against.
extension JumpSnapshot {
    func refreshed(by fresh: JumpSnapshot) -> JumpSnapshot {
        // A row that meanwhile became the window you are in stays a
        // row, or ⌘Q pressed again would find nothing to quit.
        let now = fresh.entries + [fresh.yours].compactMap { $0 }
        let byTarget = Dictionary(
            now.map { ($0.target, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        // A window on `never` you left stays the one drawn greyed.
        let mine = yours.flatMap { mine in
            byTarget[mine.target]
                ?? fresh.leftOut.first { $0.target == mine.target }
        }
        let kept = entries.compactMap { byTarget[$0.target] }
        let known = Set((kept + [mine].compactMap { $0 }).map(\.target))
        let joined = fresh.entries.filter { !known.contains($0.target) }
        // `JumpSearch.matches` sorts the rows under their sections.
        let rows = kept + joined
        let listed = JumpApp.listed(in: rows, first: mine)
        let pids = Set(listed.map(\.pid))
        let stayed = apps.filter { pids.contains($0.pid) }
        let new = listed.filter { app in
            !stayed.contains { $0.pid == app.pid }
        }
        return JumpSnapshot(
            entries: rows,
            leftOut: fresh.leftOut,
            here: fresh.here,
            hereIcon: fresh.hereIcon,
            swapsInHere: fresh.swapsInHere,
            apps: stayed + new,
            lastUsed: lastUsed.flatMap { target in
                rows.contains { $0.target == target } ? target : nil
            },
            yours: mine,
            running: fresh.running
        )
    }
}

extension JumpSnapshot {
    /// The same reading without `gone`: nothing joins, and every row
    /// that stays keeps its value (#4539).
    func dropping(_ gone: Set<JumpEntry.Target>) -> JumpSnapshot {
        let rows = entries.filter { !gone.contains($0.target) }
        let pids = Set(JumpApp.listed(in: rows, first: yours).map(\.pid))
        return JumpSnapshot(
            entries: rows,
            leftOut: leftOut,
            here: here,
            hereIcon: hereIcon,
            swapsInHere: swapsInHere,
            apps: apps.filter { pids.contains($0.pid) },
            lastUsed: lastUsed.flatMap { gone.contains($0) ? nil : $0 },
            yours: yours,
            running: running
        )
    }
}

/// A list row by what it is, so a selection outlives a re-read.
enum JumpRowID: Hashable {
    case entry(JumpEntry.Target)
    case app(String)
    /// The line of More windows (#4539).
    case more
}

extension JumpList {
    var rowIDs: [JumpRowID] {
        rows.map {
            switch $0 {
            case .window(let match): .entry(match.entry.target)
            case .more: .more
            case .app(let app): .app(app.app.bundleID)
            }
        }
    }

    var selectedID: JumpRowID? {
        selection.flatMap { rowIDs.indices.contains($0) ? rowIDs[$0] : nil }
    }

    /// Where the selection goes as `before` becomes `after`: its own
    /// row, else the nearest after it that stayed, else the nearest
    /// before (#3951).
    static func settled<ID: Hashable>(
        _ index: Int?,
        from before: [ID],
        to after: [ID]
    ) -> Int? {
        guard !after.isEmpty else { return nil }
        guard let index, before.indices.contains(index) else { return 0 }
        let places = Dictionary(
            after.enumerated().map { ($1, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let order =
            Array(before[index...]) + before[..<index].reversed()
        return order.lazy.compactMap { places[$0] }.first ?? 0
    }
}
