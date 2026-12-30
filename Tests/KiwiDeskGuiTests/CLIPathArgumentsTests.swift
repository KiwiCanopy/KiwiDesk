import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The CLI resolves a backup verb's path against the caller's
/// directory before sending it (#2517): the app's own working
/// directory is not the shell's, and Core refuses a relative one.
@Suite("CLI path arguments (#2517)")
struct CLIPathArgumentsTests {
    @Test("a relative path resolves against the caller's directory")
    func relativeResolves() {
        #expect(
            CLIPathArguments.resolved(
                ["backups/../kd.json", KiwiCore.initLuaFlag],
                command: KiwiCore.restoreSetupCommand,
                directory: "/Users/me"
            ) == ["/Users/me/kd.json", KiwiCore.initLuaFlag]
        )
    }

    @Test("a log's range stays beside its path")
    func logRangeStays() {
        #expect(
            CLIPathArguments.resolved(
                ["log.txt", "last_hour"],
                command: KiwiCore.exportLogCommand,
                directory: "/Users/me"
            ) == ["/Users/me/log.txt", "last_hour"]
        )
    }

    /// Resolved, it would name the shell's directory, and
    /// `set_sync_folder ""` would start syncing it (#4370).
    @Test("an empty path is sent empty")
    func emptyStaysEmpty() {
        func sent(_ path: String) -> [String] {
            CLIPathArguments.resolved(
                [path],
                command: KiwiCore.setSyncFolderCommand,
                directory: "/Users/me"
            )
        }
        #expect(sent("") == [""])
        #expect(sent("Sync") == ["/Users/me/Sync"])
    }

    @Test("a name ahead of the path is left alone (#4361)")
    func nameStays() {
        #expect(
            CLIPathArguments.resolved(
                [KiwiCore.includeWallpaperFlag, "My look", "look.json"],
                command: KiwiCore.exportLookCommand,
                directory: "/Users/me"
            ) == [
                KiwiCore.includeWallpaperFlag, "My look",
                "/Users/me/look.json",
            ]
        )
        // A call that misses its path sends the name as typed.
        #expect(
            CLIPathArguments.resolved(
                ["My palette"],
                command: KiwiCore.exportPaletteCommand,
                directory: "/Users/me"
            ) == ["My palette"]
        )
        #expect(
            CLIPathArguments.resolved(
                ["look.json"],
                command: KiwiCore.importLookCommand,
                directory: "/Users/me"
            ) == ["/Users/me/look.json"]
        )
        #expect(
            CLIPathArguments.resolved(
                ["Glass", "file", "sky.png"],
                command: KiwiCore.setLookWallpaperCommand,
                directory: "/Users/me"
            ) == ["Glass", "file", "/Users/me/sky.png"]
        )
        #expect(
            CLIPathArguments.resolved(
                ["Glass", "current"],
                command: KiwiCore.setLookWallpaperCommand,
                directory: "/Users/me"
            ) == ["Glass", "current"]
        )
    }

    @Test("a flag first, an absolute path or a tilde stays a path")
    func flagFirstAndAbsolute() {
        #expect(
            CLIPathArguments.resolved(
                [KiwiCore.includeInitLuaFlag, "/Volumes/Disk/kd.json"],
                command: KiwiCore.exportSetupCommand,
                directory: "/Users/me"
            ) == [KiwiCore.includeInitLuaFlag, "/Volumes/Disk/kd.json"]
        )
        let home = CLIPathArguments.resolved(
            ["~/kd.json"],
            command: KiwiCore.exportSetupCommand,
            directory: "/Users/me"
        )
        #expect(home.first?.hasPrefix("/") == true)
        #expect(home.first?.hasSuffix("/kd.json") == true)
    }

    @Test("another verb's arguments are sent as given")
    func otherVerbsUntouched() {
        #expect(
            CLIPathArguments.resolved(
                ["2"],
                command: "focus_space",
                directory: "/Users/me"
            ) == ["2"]
        )
    }

    /// The resolver and the restore hook are inert unless wired:
    /// the CLI resolves before it sends, and the app re-reads an
    /// open Settings after `restore_setup`.
    @Test("the resolver and the restore hook are wired")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        let cli = try SourceScan.strippedSource(
            at: root.appendingPathComponent("Sources/KiwiDesk/CLIMain.swift")
        )
        #expect(cli.contains("CLIPathArguments.resolved(rest"))
        let app = try SourceScan.strippedSource(
            at: root.appendingPathComponent(
                "Sources/KiwiDesk/AppDelegate.swift"
            )
        )
        #expect(app.contains("core.onSetupReplaced = {"))
        #expect(app.contains("reloadReplacedSetup()"))
        // The hook's target re-reads, or the wiring reloads nothing.
        let reload = try SourceScan.functionBody(
            of: "reloadReplacedSetup",
            in: "SettingsWindowController.swift",
            under: "Settings",
            root: "Sources/KiwiDesk"
        )
        #expect(reload.contains("model.reload()"))
    }
}
