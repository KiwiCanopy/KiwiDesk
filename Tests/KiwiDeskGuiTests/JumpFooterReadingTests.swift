import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Each KiwiHub footer hint reads the set its key's press reads
/// (#3677): the footer mirrors `JumpPanel.key(for:)`'s split
/// between the latched set and the keys held now, so this suite
/// holds the mirror to the panel over every stale and held state
/// the model can reach. Main-actor spend: one model and one panel,
/// a few hundred key reads, one source walk.
@Suite("KiwiHub footer readings (#3677)", .tags(.census))
@MainActor
struct JumpFooterReadingTests {
    static let opener = KeyCombo.parse("option+tab")

    /// Every set of ⇧⌥⌘⌃.
    static let sets: [NSEvent.ModifierFlags] = (0..<16).map { bits in
        let all: [NSEvent.ModifierFlags] = [
            .shift, .option, .command, .control,
        ]
        return all.indices.reduce(into: []) { flags, index in
            if bits & (1 << index) != 0 { flags.insert(all[index]) }
        }
    }

    private func keyDown(
        _ code: UInt16,
        _ characters: String,
        _ flags: NSEvent.ModifierFlags
    ) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: code
        )!
    }

    /// Each stale set latched, then each held set over it noted:
    /// the model, the panel reading its latch, and the footer it
    /// draws.
    private func states(
        _ check: (JumpPanel, JumpFooter, NSEvent.ModifierFlags) -> Void
    ) {
        let model = JumpModel(
            snapshot: JumpStripTests.snapshot,
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        let panel = JumpPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        panel.pickModifiers = { model.pickModifiers($0) }
        panel.back = { JumpKey.back(of: Self.opener) }
        for stale in Self.sets {
            for held in Self.sets where held.isSuperset(of: stale) {
                model.latchOpener(stale)
                model.noteModifiers(held)
                let footer = JumpFooter(
                    scope: .windows,
                    modifiers: model.heldModifiers,
                    heldNow: model.pressedModifiers,
                    lastAppCombo: Self.opener
                )
                check(panel, footer, held)
            }
        }
    }

    @Test("Tab, ↩ and the back chord light as the panel reads them")
    func readsAsThePanel() {
        LocalizationManager.shared.select("en")
        var checked = 0
        states { panel, footer, held in
            let tab = panel.key(for: keyDown(JumpKey.tab, "\t", held))
            var step: Bool?
            if case .stepScope(let forward) = tab { step = forward }
            #expect(footer.tabStep(footer.now) == step, "⇥ \(held)")
            let back = footer.openerHint(footer.now) ?? ""
            #expect(
                back.contains("Previous app") == (tab == .side(-1)),
                "back \(held)"
            )
            let ret = panel.key(
                for: keyDown(JumpKey.returnKey, "\r", held)
            )
            #expect(
                footer.newWindowPressed(footer.modifiers)
                    == (ret == .newWindow),
                "⌘↩ \(held)"
            )
            let pick: WindowsHint? =
                switch ret {
                case .pick(let moveHere): moveHere ? .moveHere : .jump
                case .swapHere: .swapHere
                default: nil
                }
            let lit = footer.windowsPick(footer.modifiers)
            if lit != .digits {
                #expect(lit == pick, "↩ \(held)")
            }
            checked += 1
        }
        #expect(checked == 81)
    }

    /// Desktops' ⌘↑ and ⌘↓ are no picks: under a stale ⌘ they read
    /// the keys held now, as ↑ and ↓ do in the panel.
    @Test("each Desktops key reads as the panel reads it")
    func desktopsReadAsThePanel() {
        var checked = 0
        states { panel, footer, held in
            panel.scope = { .desktops }
            let desktops = JumpFooter(
                scope: .desktops,
                modifiers: footer.modifiers,
                heldNow: footer.heldNow
            )
            let keys: [(UInt16, String)] = [
                (126, "\u{F700}"), (125, "\u{F701}"),
                (JumpKey.returnKey, "\r"), (18, "1"),
            ]
            for (code, characters) in keys {
                let event = keyDown(code, characters, held)
                #expect(
                    desktops.press(code) == panel.key(for: event),
                    "\(code) \(held)"
                )
            }
            checked += 1
        }
        #expect(checked == 81)
    }

    /// The ⌘ numbers name the digit's own press (#4274), and the
    /// opener's ⌥, ⇧ and ⌃ never change it (#4353).
    @Test("each side's ⌘ number is the press the panel reads")
    func numbersReadAsThePanel() {
        var shown = 0
        states { panel, footer, held in
            for scope in [JumpScope.windows, .view, .desktops, .clipboard] {
                panel.scope = { scope }
                let press = panel.key(for: keyDown(18, "1", held))
                let acts =
                    switch press {
                    case .quick(_, moveHere: false), .quickSwap,
                        .quickLineup, .clipboard(.quick):
                        true
                    case .quick: scope == .windows
                    default: false
                    }
                let number = JumpKey.number(
                    on: scope,
                    fresh: footer.modifiers,
                    held: footer.now
                )
                #expect(
                    number == (acts ? press : nil),
                    "\(scope) \(held)"
                )
                if number != nil { shown += 1 }
                let fresh = footer.modifiers.union(
                    held.intersection(.command)
                )
                #expect(
                    press
                        == JumpKey.of(
                            keyCode: 18,
                            modifiers: fresh,
                            scope: scope,
                            naming: false
                        ),
                    "\(scope) \(held)"
                )
            }
        }
        #expect(shown > 0)
    }

    /// The ⌃ states count where the opener holds ⌃: the back chord's
    /// words are measured only under one.
    @Test("a ⌃ opener's back chord is among the fitted lines")
    func controlOpenerIsFitted() {
        LocalizationManager.shared.select("en")
        let footer = JumpFooter(
            scope: .windows,
            lastAppCombo: KeyCombo.parse("ctrl+option+tab")
        )
        let count = footer.hints.count
        #expect(
            footer.fittingLines(count).contains {
                $0.contains { $0.contains("Previous app") }
            }
        )
    }

    /// Built apart from `fittingStates`, which the fit suites read
    /// as their own oracle.
    @Test("the line fits on every latched part of every held set")
    func fittingStatesAreComplete() {
        let expected = Self.sets.flatMap { now in
            Self.sets.filter { now.isSuperset(of: $0) }.map {
                JumpFooter.Held(latched: $0.rawValue, now: now.rawValue)
            }
        }
        #expect(expected.count == 81)
        #expect(Set(JumpFooter.fittingStates) == Set(expected))
        let footer = JumpFooter(
            scope: .windows,
            stripSteps: true,
            lastAppCombo: Self.opener
        )
        for state in expected {
            let held = footer.holding(state)
            #expect(held.modifiers.rawValue == state.latched)
            #expect(held.heldNow?.rawValue == state.now)
        }
    }

    /// The deduped lines are every state's line, on every side.
    @Test("each distinct line is measured once, none dropped")
    func fittingLinesCoverEveryState() {
        LocalizationManager.shared.select("en")
        let windows = JumpFooter(
            scope: .windows,
            stripSteps: true,
            lastAppCombo: KeyCombo.parse("ctrl+option+tab")
        )
        let footers = [
            windows, JumpFooter(scope: .shortcuts), JumpFooter(scope: .view),
        ]
        for footer in footers {
            let count = footer.hints.count
            let lines = footer.fittingLines(count)
            for state in JumpFooter.fittingStates {
                let line = Array(footer.holding(state).hints.prefix(count))
                #expect(lines.contains(line), "\(footer.scope) \(state)")
            }
        }
        func drawn(_ state: JumpFooter.Held, _ level: Int) -> [String] {
            windows.holding(state).windowsDrawn(
                held: NSEvent.ModifierFlags(rawValue: state.latched),
                level: level
            )
        }
        for level in 0...JumpFooter.collapseOrder.count {
            let all = Set(JumpFooter.fittingStates.map { drawn($0, level) })
            let kept = Set(
                windows.fittingWindows(level).map { drawn($0, level) }
            )
            #expect(kept == all, "\(level)")
        }
    }

    @Test("every state the model reaches is one the line fits on")
    func modelStatesAreFitted() {
        let fitted = Set(JumpFooter.fittingStates)
        states { _, footer, held in
            let state = JumpFooter.Held(
                latched: footer.modifiers.rawValue,
                now: footer.now.rawValue
            )
            #expect(fitted.contains(state), "\(held)")
        }
    }

    /// The one mount draws the model's two sets; a second mount
    /// owes them too.
    @Test("every footer mount passes both sets")
    func mountsPassBoth() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var mounts = 0
        for url in try SourceScan.censusSources(under: root) {
            let file = url.lastPathComponent
            let source = try SourceScan.strippedSource(at: url)
                .split(whereSeparator: \.isWhitespace).joined()
            let calls = source.components(separatedBy: "JumpFooter(")
            for call in calls.dropFirst() {
                mounts += 1
                let head = call.prefix(120)
                #expect(
                    head.contains(
                        "sides:model.sides,"
                            + "modifiers:model.heldModifiers,"
                            + "heldNow:model.input.pressedModifiers,"
                    ),
                    "\(file)"
                )
            }
        }
        #expect(mounts >= 1)
    }
}
