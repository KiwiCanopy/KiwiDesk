import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// ⌃⌘1–9 on KiwiHub's Desktops (#4472): the lineup a move shows, by
/// the strip's own numbers. Space 1 is in Work, Mail and Play, of
/// five that can show; Space 2 in Mail alone.
@Suite("KiwiHub ⌃⌘1–9 choose the lineup (#4472)", .serialized)
@MainActor
struct DesktopsChooseLineupTests {
    private typealias Lineup = DesktopOverview.Lineup
    private static let both: NSEvent.ModifierFlags = [.control, .command]

    static func overview(yours: UInt32? = 1) -> DesktopOverview {
        DesktopOverview(
            screens: DesktopsStateTests.overview().screens,
            yours: yours.map(WindowID.init),
            lineups: [
                Lineup(name: "Work", isCurrent: true, spaces: ["1", "5"]),
                Lineup(name: "Lost", spaces: ["1"], block: .noSpace),
                Lineup(name: "Read", spaces: ["3", "5"]),
                Lineup(name: "Mail", spaces: ["1", "2"]),
                Lineup(name: "Play", spaces: ["1"]),
                Lineup(name: "Calls", spaces: ["5"]),
            ],
            moveLineups: ["1": "Work", "2": "Mail", "3": "Read"]
        )
    }

    private static func state(yours: UInt32? = 1) -> DesktopsState {
        DesktopsStateTests.state(overview(yours: yours))
    }

    private func target(_ lineup: String) -> DesktopsTarget {
        DesktopsTarget(space: "1", lastFocused: WindowID(6), lineup: lineup)
    }

    /// Window 1 of Space 1 picked up.
    private func carrying() -> DesktopsState {
        var state = Self.state()
        state.select(
            window: WindowID(1),
            in: DesktopsPlace(screen: 1, line: 0)
        )
        _ = state.press(.pickUp, repeated: false)
        return state
    }

    @Test("⌃⌘N shows the lineup ⌘N shows, with the window moved")
    func numbers() {
        for (index, name) in [(0, "Work"), (2, "Mail"), (3, "Play")] {
            var state = Self.state()
            #expect(
                state.press(.quick(index, moveHere: false), repeated: false)
                    == .act(.showLineup(name))
            )
            #expect(
                state.press(.quickLineup(index), repeated: false)
                    == .act(.moveYours(target(name), follow: true))
            )
        }
        var state = carrying()
        #expect(
            state.press(.quickLineup(2), repeated: false)
                == .act(.drop([WindowID(1)], target("Mail"), follow: true))
        )
    }

    @Test("a lineup without the Space refuses by name; no Nth one beeps")
    func refusals() {
        LocalizationManager.shared.select("en")
        var state = Self.state()
        let outcome = state.press(.quickLineup(1), repeated: false)
        #expect(outcome == .refuse(.notInLineup("1", "Read")))
        #expect(
            DesktopsText.refusal(.notInLineup("1", "Read"))
                == "Space 1 is not in the lineup “Read”"
        )
        #expect(state.press(.quickLineup(5), repeated: false) == .dead)
        var none = Self.state(yours: nil)
        #expect(
            none.press(.quickLineup(0), repeated: false)
                == .refuse(.nothingYours)
        )
        var strip = Self.state()
        strip.select(lineup: "Work")
        #expect(strip.press(.quickLineup(0), repeated: false) == .dead)
    }

    @Test("the keys read as the number, through a spent ⌘ too")
    func keys() {
        let keys = DesktopsLineupKeysTests()
        let box = DesktopsLineupKeysTests.Box()
        let model = keys.model(box)
        model.desktopsDoors.load = { Self.overview() }
        model.refreshDesktops()
        let panel = keys.panel(model)
        _ = keys.press(panel, model, 124, "\u{F703}", .command)
        _ = keys.press(panel, model, 125, "\u{F701}", .command)
        #expect(
            keys.press(panel, model, 20, "3", Self.both) == .quickLineup(2)
        )
        #expect(box.actions == [.moveYours(target("Mail"), follow: true)])
        // Of an opener's ⌥⌘ still held, the ⌘ alone counts (#4353).
        let opener: NSEvent.ModifierFlags = [.option, .command]
        model.latchOpener(opener)
        #expect(
            keys.press(panel, model, 20, "3", opener.union(.control))
                == .quickLineup(2)
        )
        for scope in [JumpScope.windows, .view, .shortcuts] {
            #expect(
                JumpKey.of(
                    keyCode: 20,
                    modifiers: Self.both,
                    scope: scope,
                    naming: false
                ) == nil
            )
        }
    }

    // MARK: The strip

    private func numbered(
        _ state: DesktopsState,
        _ held: NSEvent.ModifierFlags,
        stale: NSEvent.ModifierFlags = [],
        taken: String? = nil
    ) throws -> [Int] {
        let input = JumpInput()
        input.pressedModifiers = held
        input.pickModifiers = held.subtracting(stale)
        let chords = try taken.map { try #require(KeyCombo.parse($0)) }
        let strip = LineupStripView(
            state: state,
            pointer: DesktopsPointer(input: input),
            layer: JumpLayerKeys(chords: chords.map { [$0] } ?? []),
            onShow: { _ in }
        )
        return (1...9).filter(strip.showsNumber)
    }

    @Test("under ⌃⌘ only the Space's lineups show their number")
    func chips() throws {
        let state = Self.state()
        #expect(try numbered(state, Self.both) == [1, 3, 4])
        #expect(try numbered(carrying(), Self.both) == [1, 3, 4])
        #expect(
            try numbered(state, Self.both, taken: "ctrl+cmd+3") == [1, 4]
        )
        // One lineup leaves nothing to choose, and no window to
        // move leaves nothing to press for.
        var single = Self.state()
        _ = single.press(.step(1), repeated: false)
        #expect(try numbered(single, Self.both) == [])
        #expect(
            single.press(.quickLineup(2), repeated: false)
                == .act(
                    .moveYours(
                        DesktopsTarget(
                            space: "2",
                            lastFocused: nil,
                            lineup: "Mail"
                        ),
                        follow: true
                    )
                )
        )
        #expect(try numbered(Self.state(yours: nil), Self.both) == [])
        // A query matching nothing beeps on every digit.
        var unmatched = Self.state()
        unmatched.setQuery("zzz")
        #expect(unmatched.matchesNothing)
        #expect(try numbered(unmatched, Self.both) == [])
    }

    /// ⌃⌥⌘N is "Move to Space N & follow", which runs first.
    @Test("the opener's held ⌃⌥ offer no choice")
    func openerHeld() throws {
        let opener: NSEvent.ModifierFlags = [.control, .option]
        #expect(
            try numbered(
                carrying(),
                opener.union(.command),
                stale: opener
            ) == []
        )
    }

    @Test("a carry leaves the Space's lineups lit")
    func undimmed() {
        func dimmed(_ state: DesktopsState) -> [String] {
            state.lineups.filter(state.dims).map(\.name)
        }
        #expect(dimmed(Self.state()) == [])
        var state = carrying()
        #expect(dimmed(state) == ["Read", "Calls", "Lost"])
        _ = state.press(.leaveSpace, repeated: false)
        _ = state.press(.step(1), repeated: false)
        #expect(dimmed(state) == ["Work", "Read", "Play", "Calls", "Lost"])
    }

    // MARK: The footer

    private func line(
        _ state: DesktopsState,
        chords: Set<KeyCombo> = []
    ) -> [JumpFooter.CommandHint] {
        JumpFooter(
            scope: .desktops,
            modifiers: Self.both,
            desktops: DesktopsFooterState(state),
            layer: JumpLayerKeys(chords: chords)
        ).moveLineupLine ?? []
    }

    @Test("the footer offers the choice where there is one")
    func footer() throws {
        LocalizationManager.shared.select("en")
        let choice = "⌃⌘1–4 Choose lineup"
        #expect(
            line(Self.state()).map(\.text) == [
                "↩ Jump", "⇧", "⌃", "⌃⌘↩ Move window & show Work",
                choice, "⇥",
            ]
        )
        #expect(
            line(carrying()).map(\.text) == [
                "↩ Drop", "⌃", "⌃⌘↩ Drop & show Work", choice,
                "Esc Cancel", "⇥",
            ]
        )
        let lit = line(Self.state()).filter(\.lit).map(\.text)
        #expect(lit == ["⌃⌘↩ Move window & show Work", choice])
        let taken = try #require(KeyCombo.parse("ctrl+cmd+3"))
        #expect(
            line(Self.state(), chords: [taken]).filter(\.lit).count == 1
        )
        var single = Self.state()
        _ = single.press(.step(1), repeated: false)
        #expect(!line(single).contains { $0.text.contains("Choose") })
    }

    @Test("the choice folds to its keys, then goes, and ⌃⌘↩ stays")
    func shedding() {
        LocalizationManager.shared.select("en")
        let named = "⌃⌘↩ Move window & show Work"
        let steps = JumpFooter.moveLineupSteps(line(Self.state()))
            .map { $0.map(\.text) }
        #expect(
            steps.suffix(3) == [
                [named, "⌃⌘1–4 Choose lineup"],
                [named, "⌃⌘1–4"], [named],
            ]
        )
    }

    // MARK: VoiceOver

    @Test("a Space line offers one action per lineup that holds it")
    func actions() {
        LocalizationManager.shared.select("en")
        let state = Self.state()
        let first = DesktopsPlace(screen: 1, line: 0)
        #expect(state.lineupActions(first) == ["Work", "Mail", "Play"])
        #expect(Self.state(yours: nil).lineupActions(first).isEmpty)
        #expect(
            DesktopsText.lineupAction("Mail", carrying: false)
                == "Move window & show Mail"
        )
        #expect(
            DesktopsText.lineupAction("Mail", carrying: true)
                == "Drop & show Mail"
        )
        let box = DesktopsLineupKeysTests.Box()
        let model = DesktopsLineupKeysTests().model(box)
        model.desktopsDoors.load = { Self.overview() }
        model.refreshDesktops()
        // From another line, and from the strip.
        model.desktops?.state.select(lineup: "Read")
        model.moveToLineup("Play", at: first)
        #expect(box.actions == [.moveYours(target("Play"), follow: true)])
    }
}
