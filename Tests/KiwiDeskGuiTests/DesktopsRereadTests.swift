import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The open Desktops side reads the desk again and keeps what the
/// user has: the selection, the search, a refusal and a carry
/// (#3951, #4233). The overview is `DesktopsStateTests.overview()`:
/// screen 1 is KiwiHub's.
@MainActor
@Suite("Desktops side reads the desk again")
struct DesktopsRereadTests {
    /// Space "3", which window 3 moves into.
    private let target = DesktopsPlace(screen: 1, line: 2)

    @Test("window events read the desk again")
    func eventsThatMoveWindows() {
        let reads = KiwiNotification.allCases.filter(
            JumpPanelController.movesWindows
        )
        #expect(
            Set(reads)
                == [
                    .windowCreated, .windowDestroyed, .windowMovedToSpace,
                    .spaceChange,
                ]
        )
    }

    @Test("the shown lineup and the screens read it again")
    func eventsThatChangeLineups() {
        let reads = KiwiNotification.allCases.filter(
            JumpPanelController.changesLineups
        )
        #expect(Set(reads) == [.lineupChange, .monitorChange])
    }

    /// The overview with window 3 moved off Space "1" into Space "3".
    private static func movedOverview() -> DesktopOverview {
        let old = DesktopsStateTests.overview()
        let lines = old.screens[1].spaces.enumerated().map { index, line in
            var windows = line.windows
            if index == 0 { windows.removeAll { $0.id.raw == 3 } }
            if index == 2 {
                windows.append(DesktopsStateTests.window(3, "App 3"))
            }
            return DesktopOverview.SpaceLine(
                space: line.space,
                mode: line.mode,
                isShown: line.isShown,
                marker: line.marker,
                windows: windows,
                lastFocused: line.lastFocused
            )
        }
        return DesktopOverview(
            screens: [old.screens[0], DesktopsStateTests.screen(lines)],
            yours: old.yours
        )
    }

    @Test("a re-read keeps the selection, the search and the refusal")
    func refreshKeepsWhatTheUserHas() throws {
        var overview = DesktopsStateTests.overview()
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        model.desktopsDoors.load = { overview }
        model.setScope(.desktops)
        let first = DesktopsPlace(screen: 1, line: 0)
        model.desktops?.state.select(window: WindowID(5), in: first)
        model.refuseDesktops("refused")
        overview = Self.movedOverview()
        model.refreshDesktops()
        let state = try #require(model.desktops?.state)
        #expect(state.place == first)
        #expect(state.window == WindowID(5))
        #expect(model.desktops?.refusal == "refused")
        #expect(state.line(target)?.windows.count == 2)
    }

    @Test("a re-read keeps a place away from the start, and the search")
    func refreshKeepsAPlaceAndTheSearch() throws {
        var overview = DesktopsStateTests.overview()
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        model.desktopsDoors.load = { overview }
        model.setScope(.desktops)
        model.setDesktopsQuery("App")
        let away = DesktopsPlace(screen: 1, line: 2)
        model.desktops?.state.select(away)
        overview = Self.movedOverview()
        model.refreshDesktops()
        let state = try #require(model.desktops?.state)
        #expect(state.place == away)
        #expect(state.window == nil)
        #expect(state.query == "App")
    }

    @Test("a screen that joins leaves the selection on its Space")
    func refreshFollowsItsSpace() throws {
        var overview = DesktopsStateTests.overview()
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        model.desktopsDoors.load = { overview }
        model.setScope(.desktops)
        model.desktops?.state.select(target)
        let joined = DesktopOverview.Screen(
            display: DisplayID(3),
            name: "Studio",
            isMain: false,
            isHere: false,
            spaces: [DesktopsStateTests.line("7", [])]
        )
        overview = DesktopOverview(
            screens: [joined] + overview.screens,
            yours: overview.yours
        )
        model.refreshDesktops()
        let state = try #require(model.desktops?.state)
        #expect(state.place == DesktopsPlace(screen: 2, line: 2))
        #expect(state.selectedLine?.space == "3")
    }

    @Test("the selection follows its Space to another screen")
    func placeFollowsItsSpace() {
        let old = DesktopsStateTests.overview()
        let here = old.screens[1].spaces
        let other = old.screens[0]
        let state = DesktopsStateTests.state(
            DesktopOverview(
                screens: [
                    DesktopOverview.Screen(
                        display: other.display,
                        name: other.name,
                        isMain: other.isMain,
                        isHere: other.isHere,
                        spaces: other.spaces + [here[2]]
                    ),
                    DesktopsStateTests.screen([here[0], here[1], here[3]]),
                ],
                yours: nil
            )
        )
        #expect(
            state.place(of: "3", near: target, on: DisplayID(1))
                == DesktopsPlace(screen: 0, line: 1)
        )
    }

    @Test("the last line gone, the selection keeps its screen")
    func refreshClampsToItsScreen() throws {
        var overview = DesktopsStateTests.overview()
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        let studio = { (names: [String]) in
            DesktopOverview.Screen(
                display: DisplayID(3),
                name: "Studio",
                isMain: false,
                isHere: false,
                spaces: names.map {
                    DesktopsStateTests.line($0, [])
                }
            )
        }
        let rest = overview.screens
        overview = DesktopOverview(
            screens: rest + [studio(["7", "8"])],
            yours: overview.yours
        )
        model.desktopsDoors.load = { overview }
        model.setScope(.desktops)
        let screen = rest.count
        model.desktops?.state.select(DesktopsPlace(screen: screen, line: 1))
        overview = DesktopOverview(
            screens: rest + [studio(["7"])],
            yours: overview.yours
        )
        model.refreshDesktops()
        #expect(
            model.desktops?.state.place
                == DesktopsPlace(screen: screen, line: 0)
        )
    }

    @Test("without a Space to follow, the selection keeps its screen")
    func placeKeepsItsScreen() {
        let old = DesktopsStateTests.overview()
        let unfiled = DesktopOverview.SpaceLine(
            space: nil,
            mode: nil,
            isShown: false,
            marker: nil,
            windows: [DesktopsStateTests.window(30, "Loose")],
            lastFocused: nil
        )
        let state = DesktopsStateTests.state(
            DesktopOverview(
                screens: [
                    DesktopOverview.Screen(
                        display: DisplayID(3),
                        name: "Studio",
                        isMain: false,
                        isHere: false,
                        spaces: [DesktopsStateTests.line("7", [])]
                    ),
                    old.screens[0],
                    DesktopsStateTests.screen(
                        old.screens[1].spaces + [unfiled]
                    ),
                ],
                yours: nil
            )
        )
        let was = DesktopsPlace(screen: 1, line: 1)
        func now(_ space: SpaceID?) -> DesktopsPlace? {
            state.place(of: space, near: was, on: DisplayID(1))
        }
        #expect(now("gone") == DesktopsPlace(screen: 2, line: 1))
        #expect(now(nil) == DesktopsPlace(screen: 2, line: 4))
    }

    @Test("a re-read leaves a carry alone and comes as it ends")
    func refreshWaitsOutACarry() throws {
        var overview = DesktopsStateTests.overview()
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        model.desktopsDoors.load = { overview }
        model.setScope(.desktops)
        model.clickWindow(
            WindowID(5),
            in: DesktopsPlace(screen: 1, line: 0),
            count: 1,
            modifiers: .command
        )
        overview = Self.movedOverview()
        model.refreshDesktops()
        #expect(model.desktops?.state.carried == [WindowID(5)])
        let state = try #require(model.desktops?.state)
        #expect(state.line(target)?.windows.count == 1)
        model.clickWindow(
            WindowID(5),
            in: DesktopsPlace(screen: 1, line: 0),
            count: 1,
            modifiers: .command
        )
        let after = try #require(model.desktops?.state)
        #expect(!after.isCarrying)
        #expect(after.line(target)?.windows.count == 2)
        #expect(model.desktops?.owesRead == false)
    }

    @Test("a carry's end speaks the selection the owed read leaves")
    func spokenAfterTheOwedRead() throws {
        var overview = DesktopsStateTests.overview()
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        model.desktopsDoors.load = { overview }
        model.setScope(.desktops)
        let first = DesktopsPlace(screen: 1, line: 0)
        model.desktops?.state.select(window: WindowID(3), in: first)
        model.handle(.pickUp, repeated: false)
        #expect(model.desktops?.state.isCarrying == true)
        overview = Self.movedOverview()
        model.refreshDesktops()
        var spoken: [String] = []
        model.onAnnounce = { spoken.append($0) }
        let stale = model.desktopsSpoken
        model.handle(.escape, repeated: false)
        #expect(spoken == [model.desktopsSpoken])
        #expect(spoken != [stale])
    }

    /// A switch alone starts the reads, and the close ends them.
    @Test("the controller watches from the wiring to the close")
    func controllerWiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let desktops = try squash("JumpPanelController+Desktops.swift")
        #expect(desktops.occurrences(of: "watchDesktops()") == 1)
        let controller = try squash("JumpPanelController.swift")
        #expect(
            controller.contains(
                "privatefuncfadeOut(holdUnseen:TimeInterval){"
                    + "endDesktopWatch()"
            )
        )
        let watch = try squash("JumpPanelController+DesktopSwitch.swift")
        #expect(
            watch.contains(
                "funcendDesktopWatch(){owesDesktopRead=false"
                    + "core.onDesktopsRead={}"
                    + "guardlettoken=desktopSinkelse{return}"
                    + "core.bus.removeSink(token)desktopSink=nil}"
            )
        )
        // A second watch drops the first one's sink.
        #expect(
            watch.contains(
                "funcwatchDesktops(){endDesktopWatch()"
            )
        )
        // What the events do: `JumpDesktopReadTests`.
    }
}
