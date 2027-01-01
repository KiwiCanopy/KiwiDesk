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

    /// Live ones halve the frames of the opening.
    @Test("the overview holds no live bar")
    func noLiveBars() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/SpaceOverview")
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 30)
        for file in files {
            let text = try SourceScan.strippedSource(at: file)
            #expect(
                !text.contains("HostedShelfView"),
                "\(file.lastPathComponent)"
            )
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

    /// Whatever else ran meanwhile would act on a desk that is not.
    @Test("one place swaps the state, for a Space's bars and a preview")
    func oneStateSwap() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 400)
        var calls: [String] = []
        var writes: [String] = []
        for file in files {
            let text = try SourceScan.strippedSource(at: file)
            calls += text.matches(of: #/\bonProbe\(/#)
                .map { _ in file.lastPathComponent }
            guard text.contains("extension KiwiCore") else { continue }
            // A whole new state; a local of that name is none.
            writes += text.replacing(#/\b(let|var) state = /#, with: "")
                .matches(of: #/(^|[\s{;]|self\.)state = /#)
                .map { _ in file.lastPathComponent }
        }
        let bars = "KiwiCore+SpaceShelf.swift"
        let preview = "KiwiCore+OverviewPreview.swift"
        #expect(Set(calls) == [bars, preview], "its callers: \(calls)")
        #expect(calls.count == 2, "\(calls)")
        let own = "KiwiCore+StateProbe.swift"
        #expect(Set(writes) == [own], "\(writes)")
        let read =
            try [
                ("spaceShelf", bars),
                ("restingShelves", "KiwiCore+RestingShelves.swift"),
                ("overviewPreview", preview),
                ("fileUnseen", preview),
                ("plateFits", "KiwiCore+PlateFit.swift"),
                ("writePlateFits", "KiwiCore+PlateFit.swift"),
            ].map {
                try SourceScan.functionBody(of: $0, in: $1, under: "App")
            }
            .joined()
            + SourceScan.functionBody(
                of: "place",
                labeled: "\n        _ windows: [WindowID]",
                in: "KiwiCore+OverviewDrop.swift",
                under: "App"
            )
            + SourceScan.functionBody(
                of: "addFocusedToSpace",
                in: "KiwiCore+SpaceCommands.swift",
                under: "Commands"
            )
            + ["settleAsRetiled", "persistRunHeads"].map {
                try SourceScan.functionBody(
                    of: $0,
                    labeled: $0 == "persistRunHeads" ? "of cover" : "",
                    in: "KiwiCore+RunRest.swift",
                    under: "Tiling"
                )
            }.joined()
            + SourceScan.functionBody(
                of: "persistScrollRest",
                in: "KiwiCore+ScrollRest.swift",
                under: "Tiling"
            )
        // What draws or records stays out of the swapped turn.
        for call in [
            "updateBars", "retile", "execute(", "bus.", ".sync(", "onLog",
            "noteHistory", "recordingLayoutStep", "fitPlates(in",
        ] {
            #expect(!read.contains(call), "\(call)")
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
