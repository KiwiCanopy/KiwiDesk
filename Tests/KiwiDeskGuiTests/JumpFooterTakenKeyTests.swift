import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A hint whose key a shortcut of the current layer answers under the
/// keys held now stays unlit (#4267): that shortcut runs ahead of the
/// panel (#3761).
@Suite("KiwiHub footer leaves a taken key unlit (#4267)", .tags(.census))
@MainActor
struct JumpFooterTakenKeyTests {
    private static let opener: NSEvent.ModifierFlags = [.control, .option]

    private func chords(_ texts: String...) throws -> Set<KeyCombo> {
        try Set(texts.map { try #require(KeyCombo.parse($0)) })
    }

    /// A footer under `fresh` with the opener's `stale` keys still
    /// held.
    private func footer(
        _ scope: JumpScope,
        _ fresh: NSEvent.ModifierFlags,
        stale: NSEvent.ModifierFlags = opener,
        taken: Set<KeyCombo>
    ) -> JumpFooter {
        JumpFooter(
            scope: scope,
            modifiers: fresh,
            heldNow: fresh.union(stale),
            opensNewWindow: true,
            desktops: scope == .desktops
                ? DesktopsFooterState(DesktopsLineupStripTests.state())
                : nil,
            layerChords: taken
        )
    }

    @Test("a bound chord leaves only its own ⌘ hint unlit")
    func overview() throws {
        // Step, Open Space and the digits, in that order.
        let cases: [(Set<KeyCombo>, Set<Int>)] = [
            ([], [3, 4, 5]),
            (try chords("ctrl+opt+cmd+right"), [4, 5]),
            (try chords("ctrl+opt+cmd+down"), [3, 5]),
            (try chords("ctrl+opt+cmd+1"), [3, 4]),
            // Another chord on the same key takes nothing.
            (try chords("cmd+right", "ctrl+opt+right"), [3, 4, 5]),
        ]
        for (taken, lit) in cases {
            #expect(footer(.desktops, .command, taken: taken).lit == lit)
        }
        // The opener let go, the same shortcut is no longer pressed.
        #expect(
            footer(
                .desktops,
                .command,
                stale: [],
                taken: try chords("ctrl+opt+cmd+right")
            ).lit == [3, 4, 5]
        )
    }

    @Test("↩, the digits, ⌘↩ and Tab ask it on the other sides")
    func otherSides() throws {
        let enter = try chords("ctrl+opt+return")
        let jump = WindowsHint.jump.rawValue
        #expect(footer(.windows, [], taken: []).lit.contains(jump))
        #expect(!footer(.windows, [], taken: enter).lit.contains(jump))
        #expect(footer(.view, [], taken: []).lit.contains(0))
        #expect(!footer(.view, [], taken: enter).lit.contains(0))

        let digits = WindowsHint.digits.rawValue
        let newWindow = WindowsHint.newWindow.rawValue
        #expect(
            footer(.windows, .command, taken: []).lit
                .isSuperset(of: [digits, newWindow])
        )
        let one = footer(
            .windows,
            .command,
            taken: try chords("ctrl+opt+cmd+1")
        ).lit
        #expect(!one.contains(digits) && one.contains(newWindow))
        let entered = footer(
            .windows,
            .command,
            taken: try chords("ctrl+opt+cmd+return")
        ).lit
        #expect(entered.contains(digits) && !entered.contains(newWindow))
        #expect(footer(.view, .command, taken: []).lit.contains(1))
        #expect(
            !footer(.view, .command, taken: try chords("ctrl+opt+cmd+1"))
                .lit.contains(1)
        )

        for scope in [JumpScope.desktops, .windows, .shortcuts, .view] {
            let free = footer(scope, [], stale: [], taken: [])
            let last = free.hints.count - 1
            #expect(free.lit.contains(last), "\(scope)")
            let tab = footer(
                scope,
                [],
                stale: [],
                taken: try chords("tab")
            )
            #expect(!tab.lit.contains(last), "\(scope)")
        }
    }

    @Test("the opener's own binding keeps its hint lit")
    func openerStaysLit() throws {
        func tab(_ taken: Set<KeyCombo>) -> Bool? {
            var line = footer(.windows, .command, stale: [], taken: taken)
            line.acts = JumpFooterActs()
            line.lastAppCombo = KeyCombo.parse("cmd+tab")
            return line.commandLine?.last?.lit
        }
        #expect(tab(try chords("cmd+tab")) == true)
    }

    @Test("a Hyper row answers the bare key only while Hyper is held")
    func hyper() throws {
        var held = footer(
            .windows,
            [],
            stale: [],
            taken: try chords("hyper+return")
        )
        #expect(held.lit.contains(WindowsHint.jump.rawValue))
        held.hyperHeld = true
        #expect(!held.lit.contains(WindowsHint.jump.rawValue))
    }

    @Test("the panel hands the footer the layer's chords")
    func wiring() throws {
        func read(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/KiwiDesk/Jump")
                    .appendingPathComponent(name)
            )
            .split(whereSeparator: \.isWhitespace).joined()
        }
        let needle = "model.layerChords=core.keys.layerChords"
        for file in [
            "JumpPanelController.swift",
            "JumpPanelController+Shortcuts.swift",
        ] {
            #expect(try read(file).contains(needle), "\(file)")
        }
        #expect(
            try read("JumpPanelView+Footer.swift")
                .contains("layerChords:model.layerChords")
        )
    }
}
