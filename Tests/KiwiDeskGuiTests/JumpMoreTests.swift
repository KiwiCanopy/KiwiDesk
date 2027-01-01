import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// More windows in Jump to window (#4539): its line's place, its ⌘
/// numbers, and what the keys do on it.
@MainActor
@Suite("More windows in Jump to window (#4539)")
struct JumpMoreTests {
    static func row(
        _ id: UInt32,
        pid: pid_t = 10,
        more: Bool = false,
        extra: Bool = false,
        status: JumpEntry.Status = .shown,
        other: Bool = false
    ) -> JumpEntry {
        JumpEntry(
            target: .window(WindowID(id)),
            pid: pid,
            app: "App \(pid)",
            title: "Window \(id)",
            space: "1",
            spaceIcon: nil,
            status: status,
            isOtherApp: other,
            isExtra: extra,
            place: more ? .more : .list
        )
    }

    /// Two open windows, two under More windows and a minimized one.
    static let all = [
        row(1), row(2, pid: 20), row(3, more: true),
        row(4, pid: 20, more: true), row(5, status: .minimized),
    ]

    static func snapshot(
        _ rows: [JumpEntry],
        yours: JumpEntry? = nil
    ) -> JumpSnapshot {
        JumpSnapshot(entries: rows, here: "1", hereIcon: nil, yours: yours)
    }

    func list(_ rows: [JumpEntry] = Self.all) -> JumpList {
        JumpList(snapshot: Self.snapshot(rows))
    }

    /// A window's ID, or 0 for the line.
    func drawn(_ list: JumpList) -> [UInt32] {
        list.rows.indices.map { index in
            guard case .window(let id)? = list.windowRow(index)?.entry.target
            else { return 0 }
            return id.raw
        }
    }

    final class Log {
        var dead = 0
        var closed = 0
        var picks: [JumpEntry.Target] = []
        var acts = 0
        var spoken: [String] = []
        var slides = 0
    }

    func model(
        _ rows: [JumpEntry] = Self.all,
        yours: JumpEntry? = nil
    ) -> (JumpModel, Log) {
        LocalizationManager.shared.select("en")
        let log = Log()
        let model = JumpModel(
            snapshot: Self.snapshot(rows, yours: yours),
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        model.onDeadKey = { log.dead += 1 }
        model.onClose = { log.closed += 1 }
        model.onPick = { entry, _ in log.picks.append(entry.target) }
        model.onAnnounce = { log.spoken.append($0) }
        model.onStripToggle = { log.slides += 1 }
        return (model, log)
    }

    // MARK: - The list

    @Test("the line follows the open windows, closed at first")
    func place() {
        var list = list()
        #expect(drawn(list) == [1, 2, 0, 5])
        #expect(list.selection == 0)
        #expect(list.moreCount == 2)
        #expect(!list.isMoreOpen)
        #expect(list.section(at: 2) == nil)
        #expect(list.section(at: 3) == .minimized)
        list.toggleMore()
        #expect(drawn(list) == [1, 2, 0, 3, 4, 5])
        #expect(list.isMoreOpen)
        // The first window it opened on.
        #expect(list.selection == 3)
        list.toggleMore()
        #expect(drawn(list) == [1, 2, 0, 5])
        #expect(list.isOnMore)
    }

    @Test("no such window, no line; nothing else, an open one")
    func edges() {
        #expect(drawn(list([Self.row(1)])) == [1])
        let alone = list([Self.row(3, more: true)])
        #expect(drawn(alone) == [0, 3])
        #expect(alone.selection == 1)
        #expect(alone.isMoreOpen)
    }

    @Test("the line takes no ⌘ number and leaves no gap")
    func numbers() {
        var list = list()
        #expect((0..<5).map { list.row(ofDigit: $0) } == [0, 1, 3, nil, nil])
        #expect((0..<4).map { list.place(ofRow: $0) } == [0, 1, nil, 2])
        list.toggleMore()
        #expect((0..<5).map { list.row(ofDigit: $0) } == [0, 1, 3, 4, 5])
        #expect(
            (0..<6).map { list.place(ofRow: $0) } == [0, 1, nil, 2, 3, 4]
        )
    }

    @Test("typing removes the line, and clearing brings it back as it was")
    func typing() {
        for open in [false, true] {
            var list = list()
            if open { list.toggleMore() }
            list.setQuery("window")
            #expect(list.moreIndex == nil)
            #expect(Set(drawn(list)) == [1, 2, 3, 4, 5])
            list.setQuery("")
            #expect(list.isMoreOpen == open)
            #expect(list.selection == 0)
        }
    }

    @Test("a tile narrows the section to its app")
    func tile() {
        var list = list()
        list.toggleMore()
        list.pickTile(2)
        #expect(list.stripApp?.pid == 20)
        #expect(drawn(list) == [2, 0, 4])
        #expect(list.moreCount == 1)
    }

    @Test("a re-read keeps it as the user left it, and the selection")
    func refresh() {
        var list = list()
        list.toggleMore()
        list.select(4)
        let again = Self.snapshot(Self.all.filter { $0 != Self.all[2] })
        list.refresh(again, candidates: [])
        #expect(drawn(list) == [1, 2, 0, 4, 5])
        #expect(list.selection == 3)
        // Its last window gone, so is the line.
        list.drop([.window(WindowID(4))])
        #expect(drawn(list) == [1, 2, 5])
        // Open because it stood alone: it stays open.
        var alone = self.list([Self.row(3, more: true)])
        alone.refresh(
            Self.snapshot([Self.row(3, more: true), Self.row(1)]),
            candidates: []
        )
        #expect(drawn(alone).contains(3))
    }

    @Test("with a lens it is one section, before the other apps")
    func lens() {
        var list = list([
            Self.row(1), Self.row(2, pid: 20, other: true),
            Self.row(4, pid: 20, more: true, other: true),
            Self.row(3, more: true),
        ])
        #expect(drawn(list) == [1, 0, 2])
        #expect(list.otherAppsStart == 2)
        list.toggleMore()
        #expect(drawn(list) == [1, 0, 3, 4, 2])
        #expect(list.otherAppsStart == 4)
    }
}
