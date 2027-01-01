import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// More windows in Jump to window (#4539): its line's place, its ⌘
/// numbers, and what the keys do on it.
@MainActor
@Suite("More windows in Jump to window (#4539)")
struct JumpMoreTests {
    private static func row(
        _ id: UInt32,
        pid: pid_t = 10,
        more: Bool = false,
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
            place: more ? .more : .list
        )
    }

    /// Two open windows, two under More windows and a minimized one.
    private static let all = [
        row(1), row(2, pid: 20), row(3, more: true),
        row(4, pid: 20, more: true), row(5, status: .minimized),
    ]

    private static func snapshot(_ rows: [JumpEntry]) -> JumpSnapshot {
        JumpSnapshot(entries: rows, here: "1", hereIcon: nil)
    }

    private func list(_ rows: [JumpEntry] = Self.all) -> JumpList {
        JumpList(snapshot: Self.snapshot(rows))
    }

    /// A window's ID, or 0 for the line.
    private func drawn(_ list: JumpList) -> [UInt32] {
        list.rows.indices.map { index in
            guard case .window(let id)? = list.windowRow(index)?.entry.target
            else { return 0 }
            return id.raw
        }
    }

    private final class Log {
        var dead = 0
        var closed = 0
        var picks: [JumpEntry.Target] = []
        var acts = 0
        var spoken: [String] = []
        var slides = 0
    }

    private func model(
        _ rows: [JumpEntry] = Self.all
    ) -> (JumpModel, Log) {
        LocalizationManager.shared.select("en")
        let log = Log()
        let model = JumpModel(
            snapshot: Self.snapshot(rows),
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

    // MARK: - The keys

    @Test("↩ and a click open and close it, and pick nothing")
    func toggles() {
        let (model, log) = model()
        model.handle(.step(1), repeated: false)
        model.handle(.step(1), repeated: false)
        #expect(log.spoken.last == "More windows: 2, collapsed")
        model.handle(.pick(moveHere: false), repeated: false)
        #expect(model.list.isMoreOpen)
        #expect(log.spoken.last?.hasPrefix("expanded, App 10") == true)
        #expect(log.slides == 1)
        model.clickRow(2, pick: .jump)
        #expect(!model.list.isMoreOpen)
        #expect(log.spoken.last == "More windows: 2, collapsed")
        #expect(log.picks.isEmpty && log.dead == 0 && log.closed == 0)
        // The ⌘ number after the line picks the window it is drawn on.
        model.handle(.quick(2, moveHere: false), repeated: false)
        #expect(log.picks == [.window(WindowID(5))])
    }

    @Test("every other act is dead on the line")
    func dead() {
        let (model, log) = model()
        // A tile's app must not be what ⌘Q falls back to.
        model.moveStrip { $0.pickTile(1) }
        model.moveStrip { $0.select($0.moreIndex ?? 0) }
        #expect(model.list.isOnMore && model.list.stripApp != nil)
        for key in [.pick(moveHere: true), .swapHere, .newWindow]
            as [JumpKey]
        {
            model.handle(key, repeated: false)
        }
        #expect(log.dead == 3)
        for act in [.quit, .hide, .close] as [JumpAct] {
            #expect(!model.acts(act))
            model.handle(.act(act), repeated: false)
        }
        #expect(log.dead == 6)
        #expect(!model.opensNewWindow)
        #expect(!model.list.isMoreOpen && log.picks.isEmpty)
    }

    /// A let-go never acts on a window here, and KiwiHub stays for the
    /// next pick.
    @Test("letting go of the opener on the line opens it and stays")
    func release() {
        let (model, log) = model()
        model.release = JumpRelease(KeyCombo.parse("opt+tab"))
        model.moveStrip { $0.select(2) }
        #expect(model.noteRelease([]))
        model.landRelease()
        #expect(model.list.isMoreOpen)
        #expect(model.release == nil)
        #expect(log.closed == 0 && log.picks.isEmpty)
    }

    // MARK: - The words

    @Test("the footer says what ↩ does there")
    func footer() {
        LocalizationManager.shared.select("en")
        var footer = JumpFooter(scope: .windows)
        #expect(footer.pickHint == "↩ Jump")
        footer.moreOpen = false
        #expect(footer.pickHint == "↩ Expand")
        footer.moreOpen = true
        #expect(footer.pickHint == "↩ Collapse")
    }

    @Test("a row under it says the state no header says for it")
    func stateWords() {
        LocalizationManager.shared.select("en")
        let entry = Self.row(1, more: true, status: .minimized)
        let place = JumpRowText.place(of: entry, inMore: true)
        #expect(place?.text == "Minimized")
        #expect(JumpRowText.place(of: entry)?.text != "Minimized")
        let (model, _) = model([Self.row(2), entry])
        model.toggleMore()
        guard case .window(let drawn)? = model.drawnRows().last else {
            Issue.record("no row")
            return
        }
        #expect(drawn.inMore)
    }

    @Test("the line draws its count, its state and the selection")
    func drawnLine() {
        let (model, _) = model()
        model.moveStrip { $0.select(2) }
        #expect(
            model.drawnRows()[2]
                == .more(
                    JumpMoreRowDrawn(
                        count: 2,
                        isOpen: false,
                        isSelected: true
                    )
                )
        )
    }
}
