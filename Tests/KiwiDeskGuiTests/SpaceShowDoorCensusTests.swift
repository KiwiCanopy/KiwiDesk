import Foundation
import Testing

/// Every place Core activates or shows a Space, and whether the user
/// asked for it there (#3821 ruling 24). One that they did records it
/// through `recordingSwitch`, or `focus_space_or_lineup_last` reverts
/// the switch before. It cannot see a Space shown by a write other
/// than these two calls and `showSwitched`, and it counts per file,
/// so which call sits inside the scope is `LastSwitchDoorTests`'.
@Suite("Space show doors (#3821)", .tags(.census))
struct SpaceShowDoorCensusTests {
    private struct Door {
        /// `activate(` and `show(` calls on `workspaces`, and
        /// `showSwitched(`, its declaration included.
        let calls: Int
        /// `recordingSwitch` scopes in the file.
        let records: Int
    }

    private let doors: [String: Door] = [
        "Commands/KiwiCore+SpaceSwitch.swift": Door(calls: 4, records: 1),
        // The focus follow and `followSwitch`, which records only a
        // follow the user asked for. `handFollowFocus` pays the hover,
        // onto a Space already shown, and the Desktop follow, which is
        // part of the Desktop switch.
        "Commands/KiwiCore+DisplayFocus.swift": Door(calls: 4, records: 2),
        "Commands/KiwiCore+SpaceDisplayCommands.swift":
            Door(calls: 1, records: 1),
        "Bar/KiwiCore+SpaceBarDrop.swift": Door(calls: 1, records: 1),
        // Boot, on the window the user left focused.
        "Commands/KiwiCore+SpaceCommands.swift": Door(calls: 1, records: 0),
        // A profile restore's follow.
        "Profiles/KiwiCore+RestoreFollow.swift": Door(calls: 1, records: 0),
        // A macOS Desktop switch.
        "Profiles/KiwiCore+DesktopAreaSpaces.swift":
            Door(calls: 3, records: 0),
        // A shared Desktop's switch, and a replugged screen, each
        // showing the other screens what they showed there (#4423).
        "Profiles/KiwiCore+SharedDesktopScreens.swift":
            Door(calls: 2, records: 0),
        // A drag onto a Space its area shows already: the focus moves.
        "Tiling/KiwiCore+DragCrossing.swift": Door(calls: 2, records: 0),
        "Tiling/KiwiCore+DragRelocate.swift": Door(calls: 1, records: 0),
        // Probes, on a copy of the state.
        "Tiling/KiwiCore+DragEmptyZone.swift": Door(calls: 1, records: 0),
        "App/KiwiCore+HoverFocus.swift": Door(calls: 1, records: 0),
        // The overview's bars: a read, with the live state put back.
        "App/KiwiCore+SpaceShelf.swift": Door(calls: 1, records: 0),
        // A renamed Space shown again under its new id: no switch.
        "Profiles/KiwiCore+SpaceRename.swift": Door(calls: 2, records: 0),
        // The restart's replay.
        "Models/StateSnapshot+Adopt.swift": Door(calls: 1, records: 0),
        // The scope itself.
        "App/KiwiCore+SpaceHistory.swift": Door(calls: 0, records: 1),
    ]

    /// `followSwitch(` per file, and how many are no act of the
    /// user's, which hand it `byUser: false`.
    private let follows: [String: [Int]] = [
        // The delayed close's return.
        "App/KiwiCore+CloseReturn.swift": [1, 1],
        // An app the user opened, or its new window.
        "App/KiwiCore+LaunchFollow.swift": [1, 0],
        "App/KiwiCore+SpaceBarClick.swift": [1, 0],
        "Commands/KiwiCore+DesktopMove.swift": [1, 0],
        // Its declaration.
        "Commands/KiwiCore+DisplayFocus.swift": [1, 0],
        "Commands/KiwiCore+FocusEdge.swift": [2, 0],
        "Commands/KiwiCore+LaunchCycle.swift": [1, 0],
        "Commands/KiwiCore+MoveToWindow.swift": [1, 0],
        "Commands/KiwiCore+MoveWindow.swift": [2, 0],
        "Profiles/KiwiCore+RestoreFollow.swift": [1, 1],
        "Profiles/KiwiCore+UnplugFocus.swift": [1, 1],
    ]

    /// Per file under Core, what `counts` finds there, save nothing.
    private func census(
        _ counts: (String) -> [Int]
    ) throws -> [String: [Int]] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let prefix = root.path + "/"
        var found: [String: [Int]] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let hits = counts(source)
            guard hits.contains(where: { $0 > 0 }) else { continue }
            found[String(file.path.dropFirst(prefix.count))] = hits
        }
        return found
    }

    @Test("every follow says whether the user asked for it")
    func followsAreListed() throws {
        let found = try census {
            [
                $0.occurrences(of: "followSwitch("),
                $0.occurrences(of: "byUser: false"),
            ]
        }
        for file in Set(found.keys).union(follows.keys).sorted() {
            let advice =
                "\(file): [follows, not the user's] are "
                + "\(found[file] ?? []), listed \(follows[file] ?? []). "
                + "A follow nobody asked for passes byUser: false"
            #expect(found[file] == follows[file], Comment(rawValue: advice))
        }
    }

    @Test("every door is listed, and records where the user switched")
    func doorsAreListed() throws {
        let found = try census {
            [
                $0.occurrences(of: "workspaces.activate(")
                    + $0.occurrences(of: "workspaces.show(")
                    + $0.occurrences(of: "showSwitched("),
                $0.occurrences(of: "recordingSwitch"),
            ]
        }
        for file in Set(found.keys).union(doors.keys).sorted() {
            let listed = doors[file].map { [$0.calls, $0.records] }
            let advice =
                "\(file): [calls, records] are \(found[file] ?? []), "
                + "listed \(listed ?? []). A door the user switches "
                + "through records with recordingSwitch; list it here"
            #expect(found[file] == listed, Comment(rawValue: advice))
        }
    }
}
