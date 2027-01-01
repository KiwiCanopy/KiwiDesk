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

    /// Nothing selected is for the extra window alone, never for the
    /// rows a re-read brings.
    @Test("a re-read that brings an open window selects it")
    func withheldEnds() {
        let alone = [Self.row(3, more: true)]
        var joined = JumpList(snapshot: Self.snapshot(alone))
        joined.pickLastApp()
        #expect(joined.selection == nil)
        joined.refresh(
            Self.snapshot([Self.row(1)] + alone),
            candidates: []
        )
        #expect(joined.selected?.entry.target == .window(WindowID(1)))

        // Your app quits on its tile, and the strip moves on.
        let other = Self.row(1, pid: 20)
        var left = JumpList(
            snapshot: JumpSnapshot(
                entries: [other] + alone,
                here: "1",
                hereIcon: nil,
                yours: Self.row(2)
            )
        )
        left.stepTile(1, wrap: true)
        left.withholdExtra()
        #expect(left.stripApp?.pid == 10 && left.selection == nil)
        left.refresh(Self.snapshot([other]), candidates: [])
        #expect(left.selected?.entry.target == .window(WindowID(1)))
    }

    private func openedOnLastApp(
        _ rows: [JumpEntry]
    ) -> (JumpModel, Log) {
        let (model, log) = model(rows)
        model.openOnLastApp()
        model.release = JumpRelease(KeyCombo.parse("opt+tab"))
        return (model, log)
    }

    /// Picture-in-picture beside the window you are in: a quick press
    /// of the last-app shortcut has nowhere to go back to.
    @Test("the last-app shortcut alone with the section picks nothing")
    func lastAppAlone() {
        let alone = [Self.row(3, more: true)]
        let (model, log) = openedOnLastApp(alone)
        #expect(model.list.selection == nil && model.list.isMoreOpen)
        // A re-read selects none either.
        model.moveStrip { $0.refresh(Self.snapshot(alone), candidates: []) }
        #expect(model.list.selection == nil)
        #expect(model.noteRelease([]))
        model.landRelease()
        #expect(log.closed == 1 && log.picks.isEmpty)
        // An arrow key still starts on the first window.
        let (held, _) = openedOnLastApp(alone)
        held.handle(.step(1), repeated: false)
        #expect(held.list.selection == 1)
    }

    @Test("nor an extra window a rule put in the list")
    func lastAppListedExtra() {
        let (model, log) = openedOnLastApp([Self.row(3, extra: true)])
        #expect(model.list.selection == nil)
        #expect(model.noteRelease([]))
        model.landRelease()
        #expect(log.closed == 1 && log.picks.isEmpty)
    }

    /// A second press steps to your own app's tile, which may hold its
    /// video alone, before KiwiHub is drawn.
    @Test("a held step to a tile with only the section picks nothing")
    func heldStep() {
        let snapshot = JumpSnapshot(
            entries: [Self.row(3, more: true)],
            here: "1",
            hereIcon: nil,
            yours: Self.row(2)
        )
        func stepped(held: Bool, extra: Bool = false) -> JumpModel {
            let (model, _) = model([])
            let listed = JumpSnapshot(
                entries: [Self.row(3, extra: true)],
                here: "1",
                hereIcon: nil,
                yours: Self.row(2)
            )
            model.moveStrip {
                $0.refresh(extra ? listed : snapshot, candidates: [])
            }
            if held { model.release = JumpRelease(KeyCombo.parse("opt+tab")) }
            model.stepTile(1, wrap: true)
            return model
        }
        let held = stepped(held: true)
        #expect(held.list.tile == 1 && held.list.isMoreOpen)
        #expect(held.list.selection == nil)
        #expect(stepped(held: false).list.selection == 1)
        #expect(stepped(held: true, extra: true).list.selection == nil)
        // One reached with an arrow key stays through a step that
        // finds no other tile.
        held.handle(.step(1), repeated: false)
        held.stepTile(1, wrap: false)
        #expect(held.list.tile == 1 && held.list.selection == 1)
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
