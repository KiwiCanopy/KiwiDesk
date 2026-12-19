import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The open list read again after ⌘Q, ⌘H or ⌘W (#3951): the drawn
/// order holds, and the selection moves only where its row is gone.
@Suite("KiwiHub list refresh (#3951)")
struct JumpRefreshTests {
    private func fresh(
        _ entries: [JumpEntry],
        yours: JumpEntry? = nil
    ) -> JumpSnapshot {
        JumpSnapshot(
            entries: entries,
            here: "1",
            hereIcon: nil,
            apps: [],
            yours: yours
        )
    }

    private func titles(_ list: JumpList) -> [String] {
        list.results.map(\.entry.title)
    }

    @Test("rows keep their drawn order, a new one joins its section")
    func keepsTheOrder() {
        let old = JumpStripTests.snapshot
        let new = JumpStripTests.row(9, pid: 40, "Maps", "Route")
        let hidden = JumpStripTests.row(0, pid: 20, "Notes", hidden: true)
        // Core answers by recency: the reverse of what is drawn.
        let rows = [hidden, new] + [old.entries[2], old.entries[0]]
        let merged = old.refreshed(by: fresh(rows))
        #expect(
            JumpList(snapshot: merged).results.map(\.entry.target)
                == [old.entries[0], old.entries[2], new, hidden].map(\.target)
        )
        // Xcode lists nothing, so its tile goes; Maps joins last.
        #expect(merged.apps.map(\.name) == ["Notes", "Mail", "Maps"])
    }

    /// The rows' blocks were judged against the fresh "here".
    @Test("the Space you are in is the fresh reading's")
    func freshHere() {
        let merged = JumpStripTests.snapshot.refreshed(
            by: JumpSnapshot(
                entries: JumpStripTests.snapshot.entries,
                here: "7",
                hereIcon: nil,
                swapsInHere: false
            )
        )
        #expect(merged.here == "7")
        #expect(!merged.swapsInHere)
    }

    @Test("a row that became the current window stays a row")
    func becameTheCurrentWindow() {
        let old = JumpStripTests.snapshot
        let merged = old.refreshed(
            by: fresh(
                Array(old.entries.dropFirst(2)),
                yours: old.entries[1]
            )
        )
        #expect(merged.entries.map(\.title) == ["Ideas", "Inbox", "List"])
        #expect(merged.yours == nil)
    }

    @Test("the selection stays on its row, else takes a neighbour")
    func selection() {
        let old = JumpStripTests.snapshot
        var list = JumpList(snapshot: old)
        list.select(1)
        list.refresh(
            fresh(Array(old.entries.dropFirst())),
            candidates: []
        )
        #expect(list.selected?.entry.title == "Ideas")
        // Gone: the next row, then, at the end, the one before.
        list.refresh(
            fresh([old.entries[2], old.entries[3]]),
            candidates: []
        )
        #expect(list.selected?.entry.title == "Inbox")
        list.select(1)
        list.refresh(fresh([old.entries[2]]), candidates: [])
        #expect(list.selected?.entry.title == "Inbox")
        list.refresh(fresh([]), candidates: [])
        #expect(list.selected == nil)
    }

    @Test("an emptied tile hands on to the next, then to All")
    func emptiedTile() {
        let old = JumpStripTests.snapshot
        var list = JumpList(snapshot: old)
        list.pickTile(1)
        #expect(list.stripApp?.name == "Notes")
        let mail = old.entries.filter { $0.app == "Mail" }
        list.refresh(fresh(mail), candidates: [])
        #expect(list.stripApp?.name == "Mail")
        #expect(titles(list) == ["Draft", "Inbox"])
        list.refresh(fresh([]), candidates: [])
        #expect(list.tile == 0)
    }

    @Test("the neighbour is the next one that stayed, else the last")
    func settled() {
        let before = [1, 2, 3, 4]
        #expect(JumpList.settled(1, from: before, to: [1, 3, 4]) == 1)
        #expect(JumpList.settled(1, from: before, to: [4, 1, 2]) == 2)
        #expect(JumpList.settled(3, from: before, to: [1, 2]) == 1)
        #expect(JumpList.settled(2, from: before, to: [1]) == 0)
        #expect(JumpList.settled(2, from: before, to: []) == nil)
        #expect(JumpList.settled(nil, from: before, to: [1]) == 0)
    }
}
