import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A ⌘ number whose digit a shortcut of the current layer answers
/// under the keys held now stays hidden, each number on its own
/// (#4269): that shortcut runs ahead of the panel (#3761).
@Suite("KiwiHub hides a ⌘ number a shortcut takes (#4269)")
@MainActor
struct JumpTakenNumberTests {
    private static let opener: NSEvent.ModifierFlags = [.control, .option]

    private func layer(_ texts: String..., hyper: Bool = false) throws
        -> JumpLayerKeys
    {
        JumpLayerKeys(
            chords: try Set(texts.map { try #require(KeyCombo.parse($0)) }),
            hyperHeld: hyper
        )
    }

    @Test("a number goes alone, under the held keys that take it")
    func perNumber() throws {
        let layer = try layer("ctrl+opt+cmd+3")
        let held = Self.opener.union(.command)
        let shown = (1...4).map { layer.shown($0, under: held) }
        #expect(shown == [1, 2, nil, 4])
        #expect(layer.shown(3, under: .command) == 3)
        #expect(layer.shown(nil, under: .command) == nil)
        #expect(layer.shown(10, under: .command) == nil)
    }

    @Test("Hyper's rows take a number only while Hyper is held")
    func hyper() throws {
        let up = try layer("hyper+cmd+2")
        let down = try layer("hyper+cmd+2", hyper: true)
        #expect(up.shown(2, under: .command) == 2)
        #expect(down.shown(2, under: .command) == nil)
    }

    @Test("a lineup's chip hides only its own number")
    func strip() throws {
        func shown(_ held: NSEvent.ModifierFlags) throws -> [Bool] {
            let input = JumpInput()
            input.pressedModifiers = held
            input.staleModifiers = held.intersection(Self.opener)
            let strip = LineupStripView(
                state: DesktopsLineupStripTests.state(),
                pointer: DesktopsPointer(input: input),
                layer: try layer("ctrl+opt+cmd+2"),
                onShow: { _ in }
            )
            return [1, 2, 3, nil].map(strip.showsNumber)
        }
        #expect(
            try shown(Self.opener.union(.command))
                == [true, false, true, false]
        )
        // The opener let go, ⌘ still down.
        #expect(try shown(.command) == [true, true, true, false])
        #expect(try shown([]) == [false, false, false, false])
    }

    @Test("the View side's items hide theirs, tiles and chips alike")
    func view() throws {
        func shown(_ line: ViewPickList.Line, _ held: NSEvent.ModifierFlags)
            throws -> [Bool]
        {
            var list = JumpScopeModelTests.viewList()
            list.select(list.items(line)[0].pick)
            let input = JumpInput()
            input.pressedModifiers = held
            input.commandHeld = true
            let side = JumpViewSide(
                list: list,
                settings: TilingSettings(),
                input: input,
                layer: try layer("ctrl+opt+cmd+1"),
                onApply: { _ in },
                onHover: { _ in },
                onHoverEnd: { _ in }
            )
            return [0, 1].map { side.showsNumber(line, $0) }
        }
        for line in [ViewPickList.Line.layout, .profile] {
            #expect(
                try shown(line, Self.opener.union(.command)) == [false, true]
            )
            #expect(try shown(line, .command) == [true, true])
        }
    }

    /// The digit, ⇧⌘'s route and its reason go together; the row ⇧
    /// itself acts on keeps its route.
    @Test("a window row drops its digit and the route it reaches by it")
    func rows() throws {
        let model = JumpRowRenderCountTests.model()
        func drawn(_ index: Int) throws -> JumpRowDrawn {
            guard case .window(let row) = model.drawnRows()[index] else {
                throw NotAWindow()
            }
            return row
        }
        model.noteModifiers([.command, .shift])
        #expect(model.list.selection == 0)
        #expect(try drawn(1).digit == "⇧⌘2")
        #expect(try drawn(1).route?.expanded == true)
        model.layerChords = try layer("cmd+shift+1", "cmd+shift+2").chords
        #expect(try drawn(1).digit == nil)
        #expect(try drawn(1).route?.expanded == false)
        #expect(try drawn(0).digit == nil)
        #expect(try drawn(0).route?.expanded == true)
        #expect(try drawn(2).digit == "⇧⌘3")
        model.layerChords = try layer("hyper+cmd+shift+3").chords
        #expect(try drawn(2).digit == "⇧⌘3")
        model.hold.hyperHeld = true
        #expect(try drawn(2).digit == nil)
    }

    private struct NotAWindow: Error {}

    @Test("the panel hands both sides the model's reading")
    func wiring() throws {
        func read(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/KiwiDesk/Jump")
                    .appendingPathComponent(name)
            )
            .split(whereSeparator: \.isWhitespace).joined()
        }
        #expect(
            try read("JumpPanelView.swift")
                .occurrences(of: "layer:model.layerKeys") == 2
        )
        #expect(
            try read("DesktopsSideView.swift").contains("layer:layer,")
        )
        #expect(
            try read("LineupStripView.swift")
                .contains("showsNumber:showsNumber(number)")
        )
        let view = try read("JumpViewSide.swift")
        #expect(view.contains("showsNumber:showsNumber(.layout,index)"))
        #expect(view.contains("showsNumber:showsNumber(line,index)"))
        // The window rows and the Applications rows.
        let rows = try read("JumpModel+DrawnRows.swift")
        #expect(rows.contains("number:number(ofRow:index)"))
        #expect(rows.contains("?number(ofRow:index).map{"))
    }
}
