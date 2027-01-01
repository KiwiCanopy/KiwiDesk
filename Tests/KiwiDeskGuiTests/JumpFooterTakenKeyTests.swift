import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A hint whose key a shortcut of the current layer answers under the
/// keys held now stays unlit (#4267): that shortcut runs ahead of the
/// panel (#3761).
@Suite("KiwiHub footer leaves a taken key unlit (#4267)")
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
            desktops: scope == .spaces
                ? DesktopsFooterState(DesktopsLineupStripTests.state())
                : nil,
            layer: JumpLayerKeys(chords: taken)
        )
    }

    @Test("a bound chord leaves only its own ⌘ hint unlit")
    func overview() throws {
        // Step (3) and the digits (5); ⌘↓ (4) reads the opener's keys
        // as held, so it presses nothing under them (#3677).
        let cases: [(Set<KeyCombo>, Set<Int>)] = [
            ([], [3, 5]),
            (try chords("ctrl+opt+cmd+right"), [5]),
            (try chords("ctrl+opt+cmd+1"), [3]),
            // A hint naming several keys needs every one of them.
            (try chords("ctrl+opt+cmd+left"), [5]),
            (try chords("ctrl+opt+cmd+3"), [3]),
            // Three lineups: the hint names no 4.
            (try chords("ctrl+opt+cmd+4"), [3, 5]),
            // Another chord on the same key takes nothing.
            (try chords("cmd+right", "ctrl+opt+right"), [3, 5]),
        ]
        for (taken, lit) in cases {
            #expect(footer(.spaces, .command, taken: taken).lit == lit)
        }
        // The opener let go, its chords are no longer pressed.
        func alone(_ taken: Set<KeyCombo>) -> Set<Int> {
            footer(.spaces, .command, stale: [], taken: taken).lit
        }
        #expect(alone(try chords("ctrl+opt+cmd+right")) == [3, 4, 5])
        #expect(alone(try chords("cmd+down")) == [3, 5])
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

        for scope in [JumpScope.spaces, .windows, .shortcuts, .view] {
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

    @Test("the opener stays lit on its own binding, its back form asks")
    func opener() throws {
        func lit(_ fresh: NSEvent.ModifierFlags, _ taken: Set<KeyCombo>)
            -> Bool
        {
            var line = footer(.windows, fresh, stale: .option, taken: taken)
            line.lastAppCombo = KeyCombo.parse("opt+tab")
            return !line.windowsOpenerLit.isEmpty
        }
        #expect(lit([], try chords("opt+tab")))
        #expect(lit(.shift, try chords("opt+tab")))
        #expect(!lit(.shift, try chords("opt+shift+tab")))
        // The ⌘ line's ⇥.
        var line = footer(
            .windows,
            .command,
            stale: [],
            taken: try chords("cmd+tab")
        )
        line.acts = JumpFooterActs()
        line.lastAppCombo = KeyCombo.parse("cmd+tab")
        #expect(line.commandLine?.last?.lit == true)
    }

    @Test("the let-go hint stays lit: letting go presses no key")
    func letGo() throws {
        let enter = try chords("opt+return")
        var line = footer(.windows, [], stale: .option, taken: enter)
        #expect(!line.lit.contains(WindowsHint.jump.rawValue))
        line.release = JumpRelease(KeyCombo.parse("opt+tab"))
        #expect(line.release != nil)
        #expect(line.lit.contains(WindowsHint.jump.rawValue))
    }

    @Test(
        "⌘Q, ⌘H, ⌘W and ⌘M ask it by the key the layout puts them on"
    )
    func acts() throws {
        func lit(
            _ taken: Set<KeyCombo>,
            key: UInt32?,
            hyper: Bool = false
        ) -> [JumpAct] {
            var line = footer(.windows, .command, stale: [], taken: taken)
            line.layer.hyperHeld = hyper
            line.acts = JumpFooterActs(live: Set(JumpAct.allCases))
            line.letterKey = { $0 == "h" ? key : nil }
            return (line.commandLine ?? []).filter(\.lit).compactMap(\.act)
        }
        let bound = try chords("cmd+h")
        let code = try #require(bound.first?.keyCode)
        #expect(lit([], key: code) == JumpAct.allCases)
        #expect(lit(bound, key: code) == [.quit, .close, .minimize])
        #expect(lit(bound, key: code + 1) == JumpAct.allCases)
        #expect(lit(try chords("ctrl+cmd+h"), key: code) == JumpAct.allCases)
        let hyper = try chords("hyper+cmd+h")
        #expect(lit(hyper, key: code) == JumpAct.allCases)
        #expect(
            lit(hyper, key: code, hyper: true) == [.quit, .close, .minimize]
        )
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
        held.layer.hyperHeld = true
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
        let reads = "readLayer(into:model)"
        #expect(try read("JumpPanelController.swift").contains(reads))
        let shortcuts = try read("JumpPanelController+Shortcuts.swift")
        #expect(shortcuts.contains(reads))
        #expect(
            shortcuts.contains("model.layerChords=core.keys.layerChords")
        )
        #expect(
            try read("JumpPanelView+Footer.swift")
                .contains("layer:model.layerKeys,")
        )
    }
}
