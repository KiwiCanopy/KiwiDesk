import Foundation
import KiwiDeskCore

/// The Windows side's app strip (#3135): All, then the snapshot's
/// apps most recently used first. A tile narrows the list to its
/// app's rows, in the list's own order, so its first row is the
/// app's most recent window; a query keeps covering every app.
extension JumpList {
    /// The app the strip is on; nil on All.
    var stripApp: JumpApp? {
        tile == 0 ? nil : snapshot.apps[tile - 1]
    }

    /// How many tiles the strip draws, All included.
    var tileCount: Int { snapshot.apps.count + 1 }

    /// The current window, drawn greyed at the top of All and of
    /// its app's tile (#3168); nil under a query, which never
    /// matches it, and where KiwiDesk tracks none.
    var yours: JumpEntry? {
        guard JumpSearch.isBlank(query), let yours = snapshot.yours,
            tile == 0 || stripApp?.pid == yours.pid
        else { return nil }
        return yours
    }

    /// The list's rows as drawn: the results, and the current
    /// window above them where it shows.
    var drawnRows: Int { rowCount + (yours == nil ? 0 : 1) }

    /// Whether tile `index` holds a match for the query; All always.
    func tileMatches(_ index: Int) -> Bool {
        guard index > 0, snapshot.apps.indices.contains(index - 1) else {
            return index == 0
        }
        return matchedApps.contains(snapshot.apps[index - 1].pid)
    }

    /// How many windows the app has: its rows, save a hidden app's
    /// and one under More windows (#4525), and the current window
    /// where it is the app's.
    func windowCount(of app: JumpApp) -> Int {
        let listed = snapshot.entries.filter {
            $0.pid == app.pid && !$0.isHiddenApp && !$0.isUnderMore
        }.count
        return listed + (snapshot.yours?.pid == app.pid ? 1 : 0)
    }

    /// Moves the strip by `delta` tiles, over the tiles with a
    /// match, wrapping on a fresh press only (#2897).
    mutating func stepTile(_ delta: Int, wrap: Bool) {
        let walkable = (0..<tileCount).filter(tileMatches)
        guard let at = walkable.firstIndex(of: tile) else { return }
        let next = Self.stepped(
            at,
            by: delta,
            count: walkable.count,
            wrap: wrap
        )
        pickTile(walkable[next])
    }

    /// The list as a fresh open draws it: no query, All, the strip
    /// hidden (#3769, amending #3168's "until the panel closes").
    mutating func rest() {
        self = JumpList(snapshot: snapshot, candidates: candidates)
    }

    /// Selects no window of More windows where a tile holds nothing
    /// else: a let-go can come before the list is drawn (#4539).
    mutating func deselectMore() {
        if let entry = selected?.entry, isInMore(entry) { deselect() }
    }

    /// The first listed window that is no extra one (#4525).
    private var firstWorkedIn: JumpEntry.Target? {
        rows.indices.compactMap { windowRow($0)?.entry }
            .first { !$0.isExtra && !isInMore($0) }?.target
    }

    /// Puts the strip on the app of the window used last — Core's
    /// `lastUsed`, else row 1 — and selects that window: the opener
    /// for the last app (#3135), so ↩ goes back. With none to go back
    /// to it selects no extra window, or a quick let-go would jump to
    /// one unseen (#4539).
    mutating func pickLastApp() {
        guard
            let target = snapshot.lastUsed ?? firstWorkedIn,
            let entry = snapshot.entries.first(where: { $0.target == target }),
            let index = snapshot.apps.firstIndex(where: {
                $0.pid == entry.pid
            })
        else {
            if let entry = selected?.entry,
                entry.isExtra || isInMore(entry)
            {
                deselect()
            }
            return
        }
        pickTile(index + 1)
        if let row = rowIDs.firstIndex(of: .entry(target)) { select(row) }
    }
}
