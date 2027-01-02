import Foundation
import Testing

/// The calls `SyncAfterUpdateTests` makes itself, which no test can
/// drive in place (#4611): a boot never runs in the suites, and the
/// app delegate never launches. Substring needles over
/// comment-stripped source, so a call behind a condition that never
/// holds still matches; a deleted or moved one reds.
@Suite("Sync carry wiring (#4611)")
struct SyncCarryWiringTests {
    private func body(of function: String, in path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(path)
        let text = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        let needle = "func \(function)\\([\\s\\S]*?\\n    \\}"
        return String(
            text[
                try #require(
                    text.range(of: needle, options: .regularExpression)
                )
            ]
        )
    }

    private let boot = "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"

    @Test("the boot loads its config inside a carried stretch")
    func startCarries() throws {
        let start = try body(of: "start", in: boot)
        #expect(start.contains("loadConfigCarryingSync()"))
        #expect(!start.contains("loadConfig()"))
    }

    @Test("the boot tail tops up and follows through the one door")
    func tailCarries() throws {
        let tail = try body(of: "finishBoot", in: boot)
        #expect(tail.contains("topUpAndFollowSync()"))
        for bare in ["followSyncFolder(", "topUpGenerationShortcuts("] {
            #expect(!tail.contains(bare))
        }
    }

    @Test("a launch that starts nothing carries before a window opens")
    func pausedLaunchCarries() throws {
        let launch = try body(
            of: "applicationDidFinishLaunching",
            in: "Sources/KiwiDesk/AppDelegate.swift"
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
