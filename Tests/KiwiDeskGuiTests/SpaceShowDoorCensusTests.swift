import Foundation
import Testing

/// Every place Core activates or shows a Space, and whether the user
/// asked for it there (#3821 ruling 24). One that they did records it
/// through `recordingSwitch`, or `focus_space_or_lineup_last` reverts
/// the switch before. It cannot see a Space shown by a write other
/// than these two calls.
@Suite("Space show doors (#3821)")
struct SpaceShowDoorCensusTests {
    private struct Door {
        /// `activate(` and `show(` calls on `workspaces`.
        let calls: Int
        /// `recordingSwitch` scopes in the file.
        let records: Int
    }

    private let doors: [String: Door] = [
        "Commands/KiwiCore+SpaceSwitch.swift": Door(calls: 2, records: 1),
        // The focus follow and `followSwitch`, which records only a
        // follow the user asked for. `handFollowFocus` pays the
        // Desktop follow and the hover, onto a Space already shown.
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
        // A drag onto a Space its area shows already: the focus moves.
        "Tiling/KiwiCore+DragCrossing.swift": Door(calls: 2, records: 0),
        "Tiling/KiwiCore+DragRelocate.swift": Door(calls: 1, records: 0),
        // Probes, on a copy of the state.
        "Tiling/KiwiCore+DragEmptyZone.swift": Door(calls: 1, records: 0),
        "App/KiwiCore+HoverFocus.swift": Door(calls: 1, records: 0),
        // The restart's replay.
        "Models/StateSnapshot.swift": Door(calls: 1, records: 0),
        // The scope itself.
        "App/KiwiCore+SpaceHistory.swift": Door(calls: 0, records: 1),
    ]

    @Test("every door is listed, and records where the user switched")
    func doorsAreListed() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let prefix = root.path + "/"
        var found: [String: [Int]] = [:]
        for file in try SourceScan.swiftSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let calls =
                source.occurrences(of: "workspaces.activate(")
                + source.occurrences(of: "workspaces.show(")
            let records = source.occurrences(of: "recordingSwitch")
            guard calls + records > 0 else { continue }
            found[String(file.path.dropFirst(prefix.count))] = [
                calls, records,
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
