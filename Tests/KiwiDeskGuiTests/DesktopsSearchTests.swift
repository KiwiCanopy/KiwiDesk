import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The Desktops side's search (#3624 ▸ Ruling): match-only keys, a
/// carry reaching every line, a query change settling the
/// selection. KiwiHub's screen has Spaces 1 to 6, Terminal in 3 and
/// Xcode in 5; the other screen holds Mail in its one Space.
@Suite("Desktops side search")
struct DesktopsSearchTests {
    typealias Fixture = DesktopsStateTests

    static func window(
        _ id: UInt32,
        _ app: String,
        title: String = ""
    ) -> DesktopOverview.Window {
        DesktopOverview.Window(
            id: WindowID(id),
            pid: 900_500,
            app: app,
            title: title,
            block: nil
        )
    }

    static func overview() -> DesktopOverview {
        let here = Fixture.screen([
            Fixture.line(
                "1",
                [window(1, "1Password"), window(2, "Notes", title: "v3")],
                shown: true
            ),
            Fixture.line("2", [window(3, "Safari")]),
            Fixture.line("3", [window(4, "Terminal")]),
            Fixture.line("4", []),
            Fixture.line("5", [window(5, "Xcode")]),
            Fixture.line("6", []),
        ])
        let other = DesktopOverview.Screen(
            display: DisplayID(2),
            name: "DELL",
            isMain: false,
            isHere: false,
            spaces: [Fixture.line("9", [window(9, "Mail")])]
        )
        return DesktopOverview(screens: [here, other], yours: WindowID(1))
    }

    static func state() -> DesktopsState { Fixture.state(overview()) }

    /// The line of Space `space` on KiwiHub's screen.
    static func place(_ space: Int) -> DesktopsPlace {
        DesktopsPlace(screen: 0, line: space - 1)
    }

    /// Every place a run of presses selects.
    static func visits(
        _ state: inout DesktopsState,
        _ keys: [JumpKey]
    ) -> Set<DesktopsPlace> {
        var seen: Set<DesktopsPlace> = []
        for key in keys {
            _ = state.press(key, repeated: false)
            if let place = state.place { seen.insert(place) }
        }
        return seen
    }

    @Test("under a query the arrows land only on matches")
    func matchOnly() {
        var state = Self.state()
        state.setQuery("ter")
        #expect(state.place == Self.place(3))
        let keys: [JumpKey] =
            Array(repeating: .step(1), count: 6)
            + Array(repeating: .step(-1), count: 6)
            + [.page(1), .page(-1), .side(1), .side(-1)]
        #expect(Self.visits(&state, keys) == [Self.place(3)])
    }

    @Test("a carry reaches every line and lifts the dimming")
    func carryReachesAll() {
        var state = Self.state()
        state.setQuery("ter")
        _ = state.press(.openSpace, repeated: false)
        _ = state.press(.pickUp, repeated: false)
        _ = state.press(.leaveSpace, repeated: false)
        #expect(state.isCarrying)
        let column = state.columnOrder(screen: 0)
        let keys = Array(repeating: JumpKey.step(1), count: column.count)
        #expect(Self.visits(&state, keys) == Set(column))
        #expect(column.allSatisfy(state.reaches))
        // The icons keep their emphasis.
        let safari = Self.window(3, "Safari")
        #expect(!state.matches(safari))
    }

    @Test("a cancelled carry leaves a dimmed line for a match")
    func cancelSettles() {
        var state = Self.state()
        state.setQuery("ter")
        _ = state.press(.openSpace, repeated: false)
        _ = state.press(.pickUp, repeated: false)
        _ = state.press(.leaveSpace, repeated: false)
        _ = state.press(.step(2), repeated: false)
        #expect(state.place == Self.place(5))
        _ = state.press(.escape, repeated: false)
        #expect(!state.isCarrying)
        #expect(state.place == Self.place(3))
    }

    @Test("a typed digit is text, matched against titles too")
    func digitsAreText() {
        var state = Self.state()
        state.setQuery("3")
        let notes = Self.window(2, "Notes", title: "v3")
        #expect(state.matches(notes))
        #expect(state.place == Self.place(1))
        #expect(!state.reaches(Self.place(3)))
        state.setQuery("1p")
        #expect(state.matches(Self.window(1, "1Password")))
    }

    @Test("accents and outer spaces do not hide a window (#4344)")
    func foldsAccents() {
        let line = Fixture.line(
            "1",
            [Self.window(1, "Safari", title: "Café menu")],
            shown: true
        )
        let screen = Fixture.screen([
            line, Fixture.line("2", [Self.window(2, "Mail")]),
        ])
        var state = Fixture.state(
            DesktopOverview(screens: [screen], yours: nil)
        )
        for query in ["cafe", "cafe ", "CAFÉ"] {
            state.setQuery(query)
            #expect(state.reaches(Self.place(1)), "\(query)")
            #expect(!state.reaches(Self.place(2)), "\(query)")
            #expect(!state.matchesNothing, "\(query)")
        }
        state.setQuery(" ")
        #expect(state.reaches(Self.place(1)))
        #expect(state.reaches(Self.place(2)))
        #expect(!state.matchesNothing)
    }

    @Test("a space typed during a carry leaves every line in reach")
    func blankDuringACarry() {
        var state = Self.state()
        state.select(window: WindowID(1), in: Self.place(1))
        _ = state.press(.pickUp, repeated: false)
        state.setQuery(" ")
        #expect(state.reaches(Self.place(4)))
        // Esc takes the space back first, and keeps the window.
        #expect(state.press(.escape, repeated: false) == .moved)
        #expect(state.query.isEmpty)
        #expect(state.isCarrying)
    }

    @Test("a query matching nothing leaves the keys beeping")
    func nothingMatches() {
        var state = Self.state()
        state.setQuery("zzz")
        #expect(state.matchesNothing)
        #expect(state.place == Self.place(1))
        #expect(state.press(.pick(moveHere: false), repeated: false) == .dead)
        #expect(state.press(.pick(moveHere: true), repeated: false) == .dead)
        #expect(state.press(.follow, repeated: false) == .dead)
        #expect(state.press(.step(1), repeated: false) == .dead)
        #expect(state.press(.side(1), repeated: false) == .dead)
        #expect(state.press(.openSpace, repeated: false) == .dead)
        #expect(state.place == Self.place(1))
    }

    @Test("a query keeps a matching selection and moves a dimmed one")
    func querySettles() {
        var state = Self.state()
        state.setQuery("No")
        #expect(state.place == Self.place(1))
        state.setQuery("Saf")
        #expect(state.place == Self.place(2))
        // No match in this column: the next column's.
        state.setQuery("Mail")
        #expect(state.place == DesktopsPlace(screen: 1, line: 0))
    }

    @Test("clearing the query keeps the selection")
    func clearKeeps() {
        var state = Self.state()
        state.setQuery("Saf")
        state.setQuery("")
        #expect(state.place == Self.place(2))
    }

    @Test("inside a Space the window steps land only on matches")
    func windowStepsMatchOnly() {
        var state = Self.state()
        state.setQuery("pass")
        _ = state.press(.openSpace, repeated: false)
        #expect(state.window == WindowID(1))
        _ = state.press(.side(1), repeated: false)
        #expect(state.window == WindowID(1))
        _ = state.press(.step(1), repeated: false)
        #expect(state.place == Self.place(1))
    }

    @Test("a click still reaches a dimmed line")
    func clickReachesDimmed() {
        var state = Self.state()
        state.setQuery("ter")
        state.select(Self.place(5))
        #expect(state.place == Self.place(5))
        // The next arrow returns to the matches.
        _ = state.press(.step(-1), repeated: false)
        #expect(state.place == Self.place(3))
    }
}
