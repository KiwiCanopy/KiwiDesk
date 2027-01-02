import Foundation
import Testing

/// The calls `SyncAfterUpdateTests` and `SyncCarryDoorTests` make
/// themselves, which no test can drive in place (#4611): a boot never
/// runs in the suites, and the app delegate never launches. Needles
/// over comment-stripped source, so a call behind a condition that
/// never holds still matches; a deleted or moved one reds.
@Suite("Sync carry wiring (#4611)")
struct SyncCarryWiringTests {
    private func body(of function: String, in path: String) throws -> String {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/" + path)
        )
        return try #require(
            SourceScan.declarationBody(
                after: "func \(function)(",
                in: source
            )
        )
    }

    private let boot = "KiwiDeskCore/App/KiwiCore+Boot.swift"

    /// Ahead of what reads the stores, which migrates them.
    @Test("the boot loads its config carried, before any other reader")
    func startCarries() throws {
        let start = try body(of: "start", in: boot)
        let load = try #require(start.range(of: "loadConfigCarryingSync()"))
        for reader in ["clipboard.launch()", "sweepWallpapers()"] {
            let read = try #require(start.range(of: reader))
            #expect(load.upperBound < read.lowerBound)
        }
        #expect(!start.contains("loadConfig()"))
    }

    /// The POSITION, so that a writer added to the tail ahead of the
    /// pass is inside by construction; `BootArrangeWiringTests` ▸
    /// `arrangementComesFirst` holds what stands before the door.
    @Test("the boot tail is carried up to the first pass")
    func tailCarries() throws {
        let tail = try body(of: "finishBoot", in: boot)
        let carried = try #require(
            SourceScan.declarationBody(after: "carryingSync", in: tail)
        )
        for writer in [
            "arrangeBootDesk(", "retireGoneRestoredFilings()",
            "topUpShortcutsAtBoot()",
        ] {
            #expect(carried.contains(writer))
        }
        let end = try #require(tail.range(of: carried)).upperBound
        #expect(
            tail[end...].drop { $0 == "}" || $0.isWhitespace }
                .hasPrefix("followSyncFolder(sync.followedFolder())")
        )
    }

    @Test("a Desktop switch during the scan is carried, its top-up too")
    func desktopSwitchCarries() throws {
        let handle = try body(
            of: "handle",
            in: "KiwiDeskCore/App/KiwiCore+Events.swift"
        )
        #expect(
            handle.contains("carryingSyncAtBoot { handleDesktopChange() }")
        )
        let change = try body(
            of: "handleDesktopChange",
            in: "KiwiDeskCore/Profiles/KiwiCore+Desktops.swift"
        )
        let carried = try #require(
            SourceScan.declarationBody(
                after: "self?.carryingSyncAtBoot",
                in: change
            )
        )
        #expect(carried.contains("topUpDesktopShortcuts("))
    }

    @Test("a launch that starts nothing carries before a window opens")
    func pausedLaunchCarries() throws {
        let launch = try body(
            of: "applicationDidFinishLaunching",
            in: "KiwiDesk/AppDelegate.swift"
        )
        let carry = try #require(
            launch.range(
                of: "if coreHold != .running "
                    + "{ core.carrySyncedFilesBeforeStart() }"
            )
        )
        let window = try #require(launch.range(of: "showOnboarding("))
        #expect(carry.lowerBound < window.lowerBound)
    }
}
