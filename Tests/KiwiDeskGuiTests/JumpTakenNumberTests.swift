import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A ⌘ number whose digit a shortcut of the current layer answers
/// under the keys held now stays hidden, each number on its own
/// (#4269): that shortcut runs ahead of the panel (#3761).
@Suite("KiwiHub hides a ⌘ number a shortcut takes (#4269)", .tags(.census))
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
            input.pickModifiers = held.subtracting(Self.opener)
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
            input.pickModifiers = held.subtracting(Self.opener)
            let side = JumpViewSide(
                list: list,
                settings: TilingSettings(),
                input: input,
                layer: try layer("ctrl+opt+cmd+1"),
                isNaming: false,
                onApply: { _ in },
                onHover: { _ in },
                onHoverEnd: { _ in }
            )
            // The digits reach the selected line alone.
            let other: ViewPickList.Line = line == .layout ? .profile : .layout
            #expect(![0, 1].contains { side.showsNumber(other, $0) })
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
        // Window 3 floats: ⌥⌘ says why it cannot swap.
        model.hold.hyperHeld = false
        model.noteModifiers([.command, .option])
        #expect(try drawn(2).digit == "⌥⌘3")
        #expect(try drawn(2).refusal != nil)
        model.layerChords = try layer("cmd+opt+3").chords
        #expect(try drawn(2).digit == nil)
        #expect(try drawn(2).refusal == nil)
    }

    private struct NotAWindow: Error {}

    /// Every mount of a number, in a file added later too.
    @Test("no number is drawn without asking the layer")
    func everyNumberAsks() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var mounts = 0
        var readers: [String] = []
        for file in try SourceScan.censusSources(under: root) {
            let name = file.lastPathComponent
            let text = try SourceScan.strippedSource(at: file)
                .split(whereSeparator: \.isWhitespace).joined()
            for tail in text.components(separatedBy: "showsNumber:")
                .dropFirst() where !tail.hasPrefix("Bool")
            {
                mounts += 1
                #expect(tail.hasPrefix("showsNumber("), "\(name)")
            }
            if text.contains("JumpList.number(ofRow:") {
                readers.append(name)
                #expect(
                    text.occurrences(of: "JumpList.number(ofRow:")
                        == text.occurrences(
                            of: "layerKeys.shown(JumpList.number(ofRow:"
                        ),
                    "\(name)"
                )
            }
        }
        #expect(mounts >= 3)
        #expect(readers == ["JumpModel+DrawnRows.swift"])
    }

    @Test("the panel hands both sides the model's reading")
    func wiring() throws {
        let panel = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Jump")
                .appendingPathComponent("JumpPanelView.swift")
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(panel.occurrences(of: "layer:model.layerKeys") == 2)
    }
}
