import Foundation
import Testing

/// The capture's touches stay where a test pins them (#4167): the
/// developer's pasteboard holds whatever they copied last, passwords
/// included, so no test names it and Core reaches it from one file.
@Suite("The clipboard capture's seams", .tags(.census))
struct ClipboardCaptureSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let core = "Sources/KiwiDeskCore"
    // Split so this file never matches its own scan.
    private static let type = "NS" + "Pasteboard"

    private func files(naming needle: String, in tree: String) throws
        -> Set<String>
    {
        Set(
            try SourceScan.identifierSites(
                of: needle,
                under: Self.root.appendingPathComponent(tree)
            ).map { $0.file.lastPathComponent }
        )
    }

    /// A Lua door that names itself wrongly lets an event delete the
    /// history at every start (#4167).
    @Test("only a press runs Lua as the user, only a load as the body")
    func luaOrigins() throws {
        #expect(
            try files(naming: "as: .userAct", in: "Sources")
                == [
                    "KeybindingManager+Firing.swift",
                    "KiwiCore+GestureRunner.swift",
                ]
        )
        #expect(
            try files(naming: "as: .body", in: "Sources")
                == ["KiwiCore+Config.swift"]
        )
    }

    @Test("Core touches a pasteboard from one file")
    func oneFile() throws {
        #expect(
            try files(naming: Self.type, in: Self.core)
                == ["ClipboardPasteboard.swift"]
        )
    }

    @Test("No test names the general pasteboard")
    func noTest() throws {
        let trees = SourceScan.targetTrees(
            under: Self.root.appendingPathComponent("Tests")
        )
        try #require(!trees.isEmpty)
        for needle in [
            Self.type + ".general", "Clipboard" + "Pasteboard.general",
        ] {
            for tree in trees {
                let sites = try SourceScan.identifierSites(
                    of: needle,
                    under: tree
                )
                #expect(sites.isEmpty, "\(sites.map(\.site))")
            }
        }
        #expect(
            try files(
                naming: "Clipboard" + "Pasteboard.general",
                in: Self.core
            )
                == ["ClipboardMachine.swift"]
        )
    }

    /// Stored formatting stays bytes: AppKit's HTML reader may load
    /// what a copy links to, and so tell its server it was looked at.
    /// The needles are the labels and names AppKit's readers take,
    /// whole where a call wraps. Blind to a reader reached through a
    /// framework of another name.
    @Test("Nothing draws or parses stored formatting")
    func formattingIsOpaque() throws {
        let readers = [
            "documentAttributes", "documentType", "DocumentType",
            "loadFromHTML", "WebKit",
        ]
        let trees = SourceScan.targetTrees(
            under: Self.root.appendingPathComponent("Sources")
        )
        try #require(!trees.isEmpty)
        for needle in readers {
            for tree in trees {
                let sites = try SourceScan.identifierSites(
                    of: needle,
                    under: tree
                )
                #expect(sites.isEmpty, "\(sites.map(\.site))")
            }
        }
    }

    /// The recorder signals every change and asks before every ⌘V, so
    /// neither is reached around it. Blind to a store or a machine
    /// held under another name.
    @Test("The list changes, and ⌘V is pressed, through the recorder")
    func oneDoor() throws {
        #expect(
            try files(naming: "clipboard.store", in: Self.core)
                == ["KiwiCore+Clipboard.swift"]
        )
        let changes = [
            "setFavorite(", "delete(", "undoDelete(", "forgetDeleted(",
            "clear(", "cleanUp(", "record(", "deleteEverything(",
        ]
        var doors: Set<String> = []
        for change in changes {
            doors.formUnion(
                try files(
                    naming: "store." + change,
                    in: Self.core + "/Clipboard"
                )
            )
        }
        #expect(
            doors == [
                "ClipboardRecorder.swift", "ClipboardRecorder+Acts.swift",
                "ClipboardRecorder+Switch.swift",
            ]
        )
        #expect(
            try files(naming: "machine.pressPaste(", in: Self.core)
                == ["ClipboardRecorder+Paste.swift"]
        )
    }

    /// Each opening may put up a keychain prompt, so only a launch
    /// and an act of the user reach one. Blind to a recorder held
    /// under another name.
    @Test("The history opens at a launch or an act of the user")
    func startDoors() throws {
        for call in ["start(", "resume(", "follow(", "open("] {
            #expect(
                try files(naming: "clipboard." + call, in: Self.core)
                    .isEmpty
            )
        }
        #expect(
            try files(naming: "clipboard.launch(", in: Self.core)
                == ["KiwiCore+Boot.swift"]
        )
        // Not before `init.lua` has run: its limits and skipped apps
        // hold by the first cleanup and the first copy.
        let boot = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                Self.core + "/App/KiwiCore+Boot.swift"
            )
        )
        let load = try #require(
            boot.range(of: "        loadConfigCarryingSync()")
        )
        let launch = try #require(boot.range(of: "clipboard.launch("))
        #expect(load.upperBound < launch.lowerBound)
        for call in ["turnOn(", "turnOnWithDefaults(", "turnOff("] {
            #expect(
                try files(naming: "clipboard." + call, in: Self.core)
                    == ["KiwiCore+ClipboardSettings.swift"]
            )
        }
        // Settings alone, whose model asks before it deletes.
        for call in [
            "turnOnClipboard(", "turnOnClipboardWithDefaults(",
            "core.turnOffClipboard(", "changeClipboard(",
            "clearClipboard(",
        ] {
            #expect(
                try files(naming: call, in: "Sources/KiwiDesk")
                    == ["SettingsModel+Clipboard.swift"]
            )
        }
        // One writer, so nothing stores a session's values.
        #expect(
            try files(naming: "file.write(", in: Self.core + "/Clipboard")
                == ["ClipboardRecorder+Settings.swift"]
        )
        // A retry only opens a history that is on, and may put up a
        // keychain prompt: Try Again alone asks for one.
        #expect(
            try files(naming: "clipboard.retry(", in: Self.core)
                == ["KiwiCore+Clipboard.swift"]
        )
        #expect(
            try files(naming: "retryClipboard(", in: Self.core)
                == [
                    "KiwiCore+Clipboard.swift",
                    "KiwiCore+ClipboardCommands.swift",
                ]
        )
        #expect(
            try files(naming: "retryClipboard(", in: "Sources/KiwiDesk")
                == [
                    "ClipboardHistoryStatus.swift",
                    "ClipboardSideView.swift",
                    "JumpModel+ClipboardKeys.swift",
                    "JumpPanelController+Clipboard.swift",
                    "SettingsModel+Clipboard.swift",
                ]
        )
        #expect(
            try files(naming: "clipboard.shutDown(", in: Self.core)
                == ["KiwiCore+Lifecycle.swift"]
        )
    }
}
