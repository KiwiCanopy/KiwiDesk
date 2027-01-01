import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What the Space overview shares with the rest of the app (#4528).
@Suite("The Space overview's seams (#4528)", .tags(.census))
@MainActor
struct SpaceOverviewSeamTests {
    private func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/" + path)
        )
    }

    @Test("a hidden windows' count and a name stand on one plate")
    func onePlate() throws {
        for path in ["Borders/OverflowMarkView", "Bar/ShelfChipView"] {
            let text = try source("KiwiDeskCore/\(path).swift")
            #expect(text.contains("plate = ShelfPlateView()"), "\(path)")
            #expect(text.contains("plate.paint("), "\(path)")
        }
    }

    /// Each is one closure: a second assignment silences the first.
    @Test(
        "Core's one-reader hooks are assigned once in the app",
        arguments: [
            "onRetile", "onScreensRest", "onDesktopsRead", "onTitleChange",
            "onWindowResize",
        ]
    )
    func hooksAssignedOnce(hook: String) throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 100)
        let assignments = try files.flatMap { file in
            try SourceScan.strippedSource(at: file)
                .components(separatedBy: ".\(hook) =").dropFirst()
                .map { _ in file.lastPathComponent }
        }
        #expect(assignments.count == 1, "\(assignments)")
    }

    /// The card, the line and the Settings row; the command is Core's.
    @Test("every way to the permission runs Core's one act")
    func onePermissionAct() throws {
        for path in [
            "KiwiDesk/SpaceOverview/SpaceOverviewPermission",
            "KiwiDesk/SpaceOverview/SpaceOverviewController",
            "KiwiDesk/Settings/SettingsModel+SpaceOverview",
            "KiwiDeskCore/Commands/KiwiCore+SpaceOverview",
        ] {
            let text = try source("\(path).swift")
            #expect(text.contains("openPicturePermission()"), "\(path)")
        }
    }

    @Test("a call showing a lineup too stays a Lua binding on import")
    func importedCall() throws {
        let lua = #"KiwiDesk.focus_space_and_show_lineup("1", "Work")"#
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+1",
                        lua: lua,
                        kind: .custom
                    )
                ]
            )
        ]
        KeybindingImportClassifier.classify(&config)
        let row = try #require(config.layers.first?.bindings.first)
        #expect(row.lua == lua)
        #expect(row.kind == .custom)
    }
}
