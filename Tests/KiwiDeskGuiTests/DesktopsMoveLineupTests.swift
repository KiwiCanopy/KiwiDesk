import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// ⌃⌘↩ on KiwiHub's Desktops (#4472): the move or the drop names the
/// lineup Core picked, and the footer says which before the press.
/// Main-actor spend: one hosting measurement per line per locale.
@Suite("KiwiHub ⌃⌘↩, move and show lineup (#4472)", .serialized)
@MainActor
struct DesktopsMoveLineupTests {
    private static let long = String(
        repeating: "Quarterly planning ",
        count: 5
    )

    /// The strip suite's desk, where a move into Space 1 shows
    /// `name` and one into Space 3 shows none.
    static func overview(
        name: String = "Work",
        yours: UInt32? = 1,
        lineups: [DesktopOverview.Lineup] =
            DesktopsLineupStripTests
            .lineups()
    ) -> DesktopOverview {
        DesktopOverview(
            screens: DesktopsStateTests.overview().screens,
            yours: yours.map(WindowID.init),
            lineups: lineups,
            moveLineups: ["1": name]
        )
    }

    private static func state(
        _ overview: DesktopOverview = DesktopsMoveLineupTests.overview()
    ) -> DesktopsState {
        DesktopsStateTests.state(overview)
    }

    private func press(_ state: inout DesktopsState) -> DesktopsOutcome {
        state.press(.followLineup, repeated: false)
    }

    private var one: DesktopsTarget {
        DesktopsTarget(space: "1", lastFocused: WindowID(6), lineup: "Work")
    }

    @Test("a Space line moves your window and names its lineup")
    func movesYours() {
        var state = Self.state()
        #expect(press(&state) == .act(.moveYours(one, follow: true)))
        // ⌃↩ stays the plain follow.
        guard
            case .act(.moveYours(let target, follow: true)) =
                state.press(.follow, repeated: false)
        else {
            Issue.record("⌃↩ did not follow")
            return
        }
        #expect(target.lineup == nil)
    }

    @Test("a Space in no lineup refuses")
    func refuses() {
        var state = Self.state()
        _ = state.press(.step(1), repeated: false)
        _ = state.press(.step(1), repeated: false)
        #expect(press(&state) == .refuse(.noLineup))
        var empty = Self.state(Self.overview(yours: nil))
        #expect(press(&empty) == .refuse(.nothingYours))
    }

    @Test("dead where no lineup can show, on the strip and inside")
    func dead() {
        var none = Self.state(Self.overview(lineups: []))
        #expect(press(&none) == .dead)
        var strip = Self.state()
        strip.select(lineup: "Work")
        #expect(press(&strip) == .dead)
        var inside = Self.state()
        _ = inside.press(.openSpace, repeated: false)
        #expect(press(&inside) == .dead)
    }

    /// Opens Space 3 and picks window 20 up, then goes to line 0.
    private func carrying() -> DesktopsState {
        var state = Self.state()
        _ = state.press(.step(1), repeated: false)
        _ = state.press(.step(1), repeated: false)
        _ = state.press(.openSpace, repeated: false)
        _ = state.press(.pickUp, repeated: false)
        _ = state.press(.leaveSpace, repeated: false)
        _ = state.press(.step(-1), repeated: false)
        _ = state.press(.step(-1), repeated: false)
        return state
    }

    @Test("a drop carries the picked windows and names the lineup")
    func drops() {
        var state = carrying()
        #expect(state.isCarrying)
        #expect(
            press(&state) == .act(.drop([WindowID(20)], one, follow: true))
        )
    }

    @Test("a drop on the windows' own Space still shows the lineup")
    func dropAtHome() {
        var state = Self.state()
        _ = state.press(.openSpace, repeated: false)
        _ = state.press(.pickUp, repeated: false)
        let picked = state.carried
        #expect(picked.count == 1)
        #expect(press(&state) == .act(.drop(picked, one, follow: true)))
        #expect(
            state.press(.follow, repeated: false)
                == .refuse(.alreadyThere("1"))
        )
    }

    // MARK: The footer

    private func footer(
        _ state: DesktopsState,
        _ held: NSEvent.ModifierFlags,
        now: NSEvent.ModifierFlags? = nil
    ) -> JumpFooter {
        JumpFooter(
            scope: .desktops,
            modifiers: held,
            heldNow: now,
            desktops: DesktopsFooterState(state)
        )
    }

    private func line(
        _ state: DesktopsState,
        _ held: NSEvent.ModifierFlags
    ) -> [String]? {
        footer(state, held).moveLineupLine?.map(\.text)
    }

    private func lit(
        _ state: DesktopsState,
        _ held: NSEvent.ModifierFlags
    ) -> [String] {
        (footer(state, held).moveLineupLine ?? []).filter(\.lit).map(\.text)
    }

    @Test("⌃ offers the key and ⌃⌘ names the lineup")
    func footerWords() {
        LocalizationManager.shared.select("en")
        let state = Self.state()
        #expect(
            line(state, .control) == [
                "↩ Jump", "⇧", "⌃↩ Move window & follow",
                "⌃⌘↩ Move window & show lineup", "⇥",
            ]
        )
        #expect(lit(state, .control) == ["⌃↩ Move window & follow"])
        #expect(
            line(state, [.control, .command]) == [
                "↩ Jump", "⇧", "⌃",
                "⌃⌘↩ Move window & show Work", "⇥",
            ]
        )
        #expect(
            lit(state, [.control, .command])
                == ["⌃⌘↩ Move window & show Work"]
        )
        #expect(
            line(carrying(), [.control, .command]) == [
                "↩ Drop", "⌃",
                "⌃⌘↩ Drop & show Work", "Esc Cancel", "⇥",
            ]
        )
        for held: NSEvent.ModifierFlags in [
            [], .command, .shift, [.control, .option],
        ] {
            #expect(line(state, held) == nil, "\(held)")
        }
    }

    @Test("no lineup for the Space: generic and unlit; none at all: gone")
    func footerWithoutOne() {
        LocalizationManager.shared.select("en")
        var state = Self.state()
        _ = state.press(.step(1), repeated: false)
        _ = state.press(.step(1), repeated: false)
        let both: NSEvent.ModifierFlags = [.control, .command]
        #expect(
            line(state, both)?.contains("⌃⌘↩ Move window & show lineup")
                == true
        )
        #expect(lit(state, both).isEmpty)
        #expect(
            line(Self.state(Self.overview(lineups: [])), .control) == nil
        )
    }

    @Test("nothing lights where the press has no window or no line")
    func footerWithoutAWindow() {
        var unmatched = Self.state()
        unmatched.setQuery("zzz")
        #expect(unmatched.matchesNothing)
        for state in [Self.state(Self.overview(yours: nil)), unmatched] {
            #expect(lit(state, .control).isEmpty)
            #expect(lit(state, [.control, .command]).isEmpty)
        }
    }

    /// The opener's ⌃⌥ still down count for no pick, so ⌘ added over
    /// them is ⌘↩, and the line says so.
    @Test("the opener's held keys name no lineup")
    func openerHeld() {
        let held = footer(
            Self.state(),
            .command,
            now: [.control, .option, .command]
        )
        #expect(held.moveLineupLine == nil)
    }

    @Test("⌃⌘↩ and the lit hint never shed")
    func shedding() throws {
        LocalizationManager.shared.select("en")
        for state in [Self.state(), carrying()] {
            for held: NSEvent.ModifierFlags in [
                .control, [.control, .command],
            ] {
                let line = try #require(footer(state, held).moveLineupLine)
                let steps = JumpFooter.moveLineupSteps(line)
                let kept = line.filter { $0.text.hasPrefix("⌃⌘↩") }
                #expect(kept.count == 1)
                #expect(steps.first == line)
                for step in steps {
                    #expect(step.contains(kept[0]))
                    #expect(step.filter(\.lit).count == 1)
                }
                #expect(steps[1].last?.text != "⇥")
                let last = steps.last?.map(\.text)
                #expect(
                    last == (held == .control ? ["⌃"] : [])
                        + [kept[0].text]
                )
            }
        }
    }

    /// Beside the tray of four windows, the narrowest room the line
    /// gets, with a name past its cap.
    @Test("the shortest line fits beside the tray in every language")
    func fits() throws {
        defer { LocalizationManager.shared.select("en") }
        let directory = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Resources/Locales")
        let codes = try FileManager.default.contentsOfDirectory(
            atPath: directory.path
        ).filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }
        #expect(codes.count > 1)
        typealias Row = JumpFooterRow<EmptyView, EmptyView>
        var state = Self.state(Self.overview(name: Self.long))
        _ = state.press(.openSpace, repeated: false)
        for _ in 0..<4 {
            _ = state.press(.pickUp, repeated: false)
            _ = state.press(.side(1), repeated: false)
        }
        #expect(state.carried.count == 4)
        let image = NSImage(size: NSSize(width: 16, height: 16))
        let icons = Dictionary(
            state.overview.windows.map { ($0.pid, image) },
            uniquingKeysWith: { first, _ in first }
        )
        for code in codes {
            LocalizationManager.shared.select(code)
            let room = JumpFooterMidline.room(
                JumpPanelView.width - 2 * Row.inset,
                leading: width(DesktopsTray(state: state, icons: icons)),
                trailing: 0,
                spacing: Row.spacing
            )
            for held: NSEvent.ModifierFlags in [
                .control, [.control, .command],
            ] {
                let drawn = footer(state, held)
                let line = try #require(drawn.moveLineupLine)
                let last = try #require(
                    JumpFooter.moveLineupSteps(line).last
                )
                let needed = width(drawn.commandRow(last).font(.caption))
                #expect(needed <= room, "\(code): \(needed) in \(room)")
            }
        }
    }

    private func width(_ view: some View) -> CGFloat {
        NSHostingController(rootView: view)
            .sizeThatFits(in: CGSize(width: 4000, height: 400)).width
    }

    @Test("a held ⌃⌘ line is the one the footer draws")
    func wired() throws {
        let chrome = try SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/JumpPanelChrome.swift"
                )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(
            chrome.contains(
                "elseifletline=moveLineupLine{moveLineupFitted(line)"
            )
        )
    }
}
