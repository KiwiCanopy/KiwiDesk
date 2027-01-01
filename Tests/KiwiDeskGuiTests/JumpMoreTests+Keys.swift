import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// What the keys do on the line of More windows, and its words.
extension JumpMoreTests {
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

    /// KiwiHub opened by the last-app shortcut, still held.
    private func opened(
        _ rows: [JumpEntry],
        yours: JumpEntry? = nil
    ) -> (JumpModel, Log) {
        let (model, log) = model(rows, yours: yours)
        model.openOnLastApp()
        model.release = JumpRelease(KeyCombo.parse("opt+tab"))
        return (model, log)
    }

    private func letGo(_ model: JumpModel) {
        #expect(model.noteRelease([]))
        model.landRelease()
    }

    /// Picture-in-picture beside the window you are in: a quick press
    /// has nowhere to go back to.
    @Test(
        "letting go jumps to no extra window by itself",
        arguments: [
            JumpMoreTests.row(3, more: true),
            JumpMoreTests.row(3, extra: true),
        ]
    )
    func lastAppAlone(extra: JumpEntry) {
        let (model, log) = opened([extra])
        #expect(model.releasePasses)
        letGo(model)
        #expect(log.closed == 1 && log.picks.isEmpty)
        // An arrow key chooses it, and ↩ takes it as it stands.
        let (chosen, picked) = opened([extra])
        chosen.handle(.step(1), repeated: true)
        #expect(!chosen.releasePasses)
        letGo(chosen)
        #expect(picked.closed == 0 && picked.picks == [extra.target])
        let (entered, taken) = opened([extra])
        entered.handle(.pick(moveHere: false), repeated: false)
        #expect(taken.picks == [extra.target])
    }

    /// A second press steps to your own app's tile, which may hold its
    /// video alone, before KiwiHub is drawn.
    @Test("nor after a step to your own app's tile")
    func heldStep() {
        let (model, log) = opened(
            [Self.row(3, more: true)],
            yours: Self.row(2)
        )
        model.handle(.step(1), repeated: false)
        model.stepTile(1, wrap: true)
        #expect(model.list.tile == 1 && model.list.selection == 1)
        letGo(model)
        #expect(log.closed == 1 && log.picks.isEmpty)
    }

    /// A rule put it in the list, so its app has a tile to ask for it.
    @Test("a step to an app's tile reaches its listed extra window")
    func heldStepListed() {
        let mini = Self.row(3, pid: 30, extra: true)
        let (model, log) = opened([mini], yours: Self.row(2))
        while model.list.stripApp?.pid != 30 {
            model.stepTile(1, wrap: false)
            guard model.list.tile < model.list.tileCount - 1 else { break }
        }
        #expect(model.list.stripApp?.pid == 30)
        letGo(model)
        #expect(log.picks == [mini.target])
    }

    @Test("↩ on the closed line opens it though the rest just left")
    func opensPastTheGone() {
        var list = list([Self.row(1), Self.row(3, more: true)])
        list.select(1)
        list.toggleMore(dropping: [.window(WindowID(1))])
        #expect(drawn(list) == [0, 3])
        #expect(list.selection == 1)
    }

    @Test("a tile's own open section leaves the whole list's closed")
    func tileDefault() {
        let rows = [
            Self.row(1, pid: 20), Self.row(2), Self.row(3, more: true),
        ]
        let yours = JumpSnapshot(
            entries: [rows[0], rows[2]],
            here: "1",
            hereIcon: nil,
            yours: rows[1]
        )
        var mine = JumpList(snapshot: yours)
        let tile = (yours.apps.firstIndex { $0.pid == 10 } ?? 0) + 1
        mine.pickTile(tile)
        #expect(drawn(mine) == [0, 3])
        mine.refresh(yours, candidates: [])
        #expect(mine.tile == tile && mine.isMoreOpen)
        mine.pickTile(0)
        #expect(drawn(mine) == [1, 0])
    }

    @Test("VoiceOver counts the windows listed, never the line")
    func resultsSpoken() {
        let (model, _) = model()
        #expect(model.resultsSpoken == "Results: 3")
        model.query = "window"
        #expect(model.resultsSpoken == "Results: 5")
    }

    @Test("the drawn ⌘ numbers run on past the line")
    func drawnNumbers() {
        let (model, _) = model()
        model.noteModifiers(.command)
        let digits = model.drawnRows().map { row -> String? in
            switch row {
            case .window(let drawn): drawn.digit
            case .app(let drawn): drawn.digit
            case .more: "line"
            }
        }
        #expect(digits == ["⌘1", "⌘2", "line", "⌘3"])
    }

    // MARK: - The words

    @Test("the footer is told of the line, and lights no other act")
    func footerWiring() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Jump/JumpPanelView+Footer.swift"
            )
        ).split(whereSeparator: \.isWhitespace).joined()
        for needle in [
            "letonMore=model.list.isOnMore",
            "selectionSwaps:!opens&&!onMore&&",
            "selectionMoves:!opens&&!onMore&&",
            "moreOpen:onMore?model.list.isMoreOpen:nil",
            "release:model.releasePasses?nil:model.release,",
        ] {
            #expect(source.contains(needle), "\(needle)")
        }
    }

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
