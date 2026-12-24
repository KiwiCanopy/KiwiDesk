import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The overview's strip of lineups (#4229), pure: stepping changes
/// the selection alone, a digit or ↩ shows, and the line left comes
/// back.
@Suite("Desktop overview lineup strip (#4229)")
@MainActor
struct DesktopsLineupStripTests {
    typealias Lineup = DesktopOverview.Lineup

    /// Three that can show and two that cannot, the latter defined
    /// between them so a strip in definition order reds.
    static func lineups(current: String? = "Work") -> [Lineup] {
        [
            Lineup(
                name: "Work",
                isCurrent: current == "Work",
                spaces: ["1", "5"]
            ),
            Lineup(name: "Lost", spaces: [], block: .noSpace),
            Lineup(
                name: "Mail",
                isCurrent: current == "Mail",
                spaces: ["2", "5"]
            ),
            Lineup(name: "Gone", spaces: [], block: .noSpace),
            Lineup(name: "Play", spaces: ["2"]),
        ]
    }

    static func overview(_ lineups: [Lineup]) -> DesktopOverview {
        let plain = DesktopsStateTests.overview()
        return DesktopOverview(
            screens: plain.screens,
            yours: plain.yours,
            lineups: lineups
        )
    }

    static func state(current: String? = "Work") -> DesktopsState {
        DesktopsStateTests.state(overview(lineups(current: current)))
    }

    /// Presses `keys` fresh; the selected lineup after each.
    private func walk(
        _ state: inout DesktopsState,
        _ keys: [JumpKey]
    ) -> [String?] {
        keys.map {
            #expect(state.press($0, repeated: false) == .moved)
            return state.strip?.lineup
        }
    }

    @Test("⌘→ and ⌘← step from the current lineup and wrap")
    func stepsFromCurrent() {
        var state = Self.state()
        #expect(
            walk(&state, [.stepLineup(1), .stepLineup(1), .stepLineup(1)])
                == ["Mail", "Play", "Work"]
        )
        state = Self.state()
        #expect(
            walk(&state, [.stepLineup(-1), .stepLineup(-1)])
                == ["Play", "Mail"]
        )
    }

    @Test("with none shown a step comes in from the end it leaves")
    func stepsWithNoneShown() {
        var state = Self.state(current: nil)
        #expect(walk(&state, [.stepLineup(1)]) == ["Work"])
        state = Self.state(current: nil)
        #expect(walk(&state, [.stepLineup(-1)]) == ["Play"])
    }

    @Test("a held step stops at the end")
    func heldStepStops() {
        var state = Self.state(current: "Mail")
        for _ in 0..<3 {
            _ = state.press(.stepLineup(1), repeated: true)
        }
        #expect(state.strip?.lineup == "Play")
        // Inside the strip a held plain arrow stops there too.
        for _ in 0..<2 {
            _ = state.press(.side(1), repeated: true)
        }
        #expect(state.strip?.lineup == "Play")
    }

    @Test("the only lineup selects itself")
    func onlyLineup() {
        var state = DesktopsStateTests.state(
            Self.overview([
                Lineup(name: "One", isCurrent: true, spaces: ["1"])
            ])
        )
        #expect(walk(&state, [.stepLineup(1)]) == ["One"])
    }

    @Test("the strip takes the selection off the lines")
    func noLineIsSelected() {
        var state = Self.state()
        _ = state.press(.openSpace, repeated: false)
        let place = state.place
        let window = state.window
        #expect(window != nil)
        _ = state.press(.stepLineup(1), repeated: false)
        #expect(state.place == nil && state.window == nil)
        #expect(state.selectedLine == nil)
        #expect(state.press(.escape, repeated: false) == .moved)
        #expect(state.strip == nil)
        #expect(state.place == place && state.window == window)
    }

    @Test("the selected lineup's Spaces are outlined, and only those")
    func outlines() {
        var state = Self.state()
        func outlined() -> Set<String> {
            let places = state.overview.screens.indices.flatMap {
                state.columnOrder(screen: $0)
            }
            return Set(
                places.filter(state.outlines)
                    .compactMap { state.line($0)?.space?.raw }
            )
        }
        #expect(outlined().isEmpty)
        _ = state.press(.stepLineup(1), repeated: false)
        #expect(outlined() == ["2", "5"])
        _ = state.press(.stepLineup(1), repeated: false)
        #expect(outlined() == ["2"])
    }

    @Test("↩ shows the selected lineup, and other ↩ chords do nothing")
    func returnShows() {
        var state = Self.state()
        _ = state.press(.stepLineup(1), repeated: false)
        #expect(
            state.press(.pick(moveHere: false), repeated: false)
                == .act(.showLineup("Mail"))
        )
        for key in [JumpKey.pick(moveHere: true), .follow, .pickUp, .swapHere]
        {
            #expect(state.press(key, repeated: false) == .dead, "\(key)")
        }
    }

    @Test("a digit shows at once from anywhere, skipping the dimmed")
    func digitsShow() {
        let line = Self.state()
        var inside = line
        _ = inside.press(.openSpace, repeated: false)
        var strip = line
        _ = strip.press(.stepLineup(1), repeated: false)
        for start in [line, inside, strip] {
            for (index, name) in ["Work", "Mail", "Play"].enumerated() {
                var state = start
                #expect(
                    state.press(
                        .quick(index, moveHere: false),
                        repeated: false
                    ) == .act(.showLineup(name))
                )
            }
            var state = start
            for key in [
                JumpKey.quick(3, moveHere: false), .quick(0, moveHere: true),
            ] {
                #expect(state.press(key, repeated: false) == .dead, "\(key)")
            }
        }
    }

    @Test("the lineups that cannot show come last and take no number")
    func dimmedLast() {
        let state = Self.state()
        #expect(
            state.lineups.map(\.name)
                == ["Work", "Mail", "Play", "Lost", "Gone"]
        )
        #expect(
            state.lineups.map(state.number(of:)) == [1, 2, 3, nil, nil]
        )
    }

    @Test("a lineup that cannot show is greyed with its reason")
    func faces() {
        LocalizationManager.shared.select("en")
        let lineups = Self.lineups()
        let work = ViewChip.Face(lineups[0], number: 1)
        #expect(work.isCurrent && work.isApplicable && work.refusal == nil)
        let lost = ViewChip.Face(lineups[1], number: nil)
        #expect(!lost.isCurrent && !lost.isApplicable)
        #expect(lost.refusal == "No Space to show")
    }

    @Test("only nine lineups take a number")
    func nineNumbers() {
        let state = DesktopsStateTests.state(
            Self.overview(
                (1...10).map { Lineup(name: "L\($0)", spaces: ["1"]) }
            )
        )
        #expect(state.lineups.map(state.number(of:)).last == .some(nil))
        #expect(state.number(of: state.lineups[8]) == 9)
    }

    @Test("a fresh ↑ from the top line enters on the current lineup")
    func upEnters() {
        var state = Self.state(current: "Mail")
        let top = state.columnOrder(screen: 1)[0]
        // From any other line ↑ goes one line up.
        state.select(state.columnOrder(screen: 1)[1])
        #expect(state.press(.step(-1), repeated: false) == .moved)
        #expect(state.strip == nil && state.place == top)
        #expect(state.press(.step(-1), repeated: true) == .moved)
        #expect(state.strip == nil && state.place == top)
        #expect(walk(&state, [.step(-1)]) == ["Mail"])
        #expect(walk(&state, [.side(1), .side(-1)]) == ["Play", "Mail"])
    }

    @Test("↓ leaves to the column's top line, ↑ to its bottom one")
    func leaves() {
        let order = Self.state().columnOrder(screen: 1)
        for (key, line) in [
            (JumpKey.step(1), order.first), (.step(-1), order.last),
            // ⌘ still held from the step reads as let go.
            (.openSpace, order.first), (.leaveSpace, order.last),
        ] {
            var state = Self.state()
            state.select(order[1])
            _ = state.press(.stepLineup(1), repeated: false)
            #expect(state.press(key, repeated: false) == .moved)
            #expect(state.strip == nil)
            #expect(state.place == line, "\(key)")
            #expect(!state.isInside)
        }
    }

    @Test("entering ends the search, and typing leaves the strip")
    func searchAndStrip() {
        var state = Self.state()
        let place = state.place
        state.setQuery("App")
        _ = state.press(.stepLineup(1), repeated: false)
        #expect(state.query.isEmpty && state.strip != nil)
        state.setQuery("A")
        #expect(state.strip == nil)
        #expect(state.place == place && state.query == "A")
    }

    @Test("a search that finds nothing keeps the lineup keys")
    func stepsUnderNoMatch() {
        var state = Self.state()
        state.setQuery("nothing has this name")
        #expect(state.matchesNothing)
        #expect(walk(&state, [.stepLineup(1)]) == ["Mail"])
    }

    @Test("the strip is inert while windows ride along")
    func inertWhileCarrying() {
        var state = Self.state()
        _ = state.press(.openSpace, repeated: false)
        _ = state.press(.pickUp, repeated: false)
        #expect(state.isCarrying)
        state.leave()
        state.select(state.columnOrder(screen: 1)[0])
        for key in [JumpKey.stepLineup(1), .quick(0, moveHere: false)] {
            #expect(state.press(key, repeated: false) == .dead, "\(key)")
        }
        // ↑ wraps down the lines as without a strip.
        _ = state.press(.step(-1), repeated: false)
        #expect(state.strip == nil)
        #expect(state.place == state.columnOrder(screen: 1).last)
        state.select(lineup: "Mail")
        #expect(state.strip == nil)
    }

    @Test("with none that can show the keys reach no lineup")
    func noneCanShow() {
        for lineups in [[], [Self.lineups()[1]]] {
            var state = DesktopsStateTests.state(Self.overview(lineups))
            #expect(!state.stepsLineups)
            #expect(state.press(.stepLineup(1), repeated: false) == .dead)
            state.select(state.columnOrder(screen: 1)[0])
            _ = state.press(.step(-1), repeated: false)
            #expect(state.place == state.columnOrder(screen: 1).last)
        }
    }

    @Test("the strip takes its height from the columns, or none")
    func geometry() {
        func sized(_ overview: DesktopOverview) -> DesktopsGeometry {
            DesktopsGeometry(overview: overview, width: 600, cap: 411)
        }
        let plain = sized(DesktopsStateTests.overview())
        let strip = sized(Self.overview(Self.lineups()))
        #expect(plain.strip == 0)
        #expect(strip.strip == DesktopsGeometry.stripHeight)
        #expect(strip.columnsHeight == strip.height - strip.strip)
        #expect(strip.height <= 411)
        // Under a cap the columns, never the strip, give way.
        let tight = DesktopsGeometry(
            overview: Self.overview(Self.lineups()),
            width: 600,
            cap: 120
        )
        #expect(tight.height == 120)
        #expect(tight.strip == DesktopsGeometry.stripHeight)
    }
}
