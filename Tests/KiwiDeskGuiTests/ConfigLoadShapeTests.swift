import Foundation
import Testing

/// A config load has one shape (#4009). The behaviour each step owes
/// is held by its own suite (`LayoutChangeSettleTests`,
/// `SettingsSaveKeepsLiveModesTests`); these hold what no fixture
/// sees: no caller or door spells a step the shared one owns.
@Suite("Config load shape (#4009)")
struct ConfigLoadShapeTests {
    private static func source(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/" + path)
        return try SourceScan.strippedSource(at: url)
    }

    private static func count(_ needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    /// An overlay goes on inside `loadConfig(.overlaying:)`, never
    /// after a caller's own bare reload (V4-8).
    @Test("no caller lays an overlay on by hand")
    func overlayInsideTheEntry() throws {
        for path in [
            "App/KiwiCore+GuiAdopt.swift",
            "App/KiwiCore+BackupRestore.swift",
        ] {
            let text = try Self.source(path)
            #expect(
                Self.count("applyProfileScopedState(", in: text) == 0,
                "\(path)"
            )
            #expect(
                Self.count("loadConfig(.overlaying(", in: text) == 1,
                "\(path)"
            )
        }
    }

    /// The load body reads `gui.json` once for its readers after
    /// the Lua run, once more only on the failed-VM branch (V4-9).
    @Test("the load body reads gui.json twice in all")
    func oneSidecarRead() throws {
        let body = try Self.source("App/KiwiCore+Config.swift")
        #expect(Self.count("guiConfigStore.load()", in: body) == 2)
    }

    /// The failed-VM branch resolves the behaviour families through
    /// their one home, never a hand list (V4-15).
    @Test("a failed VM lists no behaviour family by hand")
    func vmFailureUsesTheHome() throws {
        let body = try Self.source("App/KiwiCore+Config.swift")
        let start = try #require(
            body.range(of: "configLoadIssues = issues")
        )
        let end = try #require(
            body.range(of: "return", range: start.upperBound..<body.endIndex)
        )
        let branch = String(body[start.upperBound..<end.lowerBound])
        #expect(branch.contains("applyBehaviorOverrides(base: nil"))
        for needle in [
            "applyGestures(", "applySpaceHistory(", "applyFocusWrap(",
            "applyModeCycle(",
        ] {
            #expect(!branch.contains(needle), "\(needle)")
        }
    }

    /// The four whole-arrangement doors end on
    /// `finishArrangementApply`; a door spelling a step of it again
    /// drifts from the next one added there (V4-14).
    @Test("no whole-arrangement door spells the tail by hand")
    func oneTail() throws {
        for path in [
            "Profiles/KiwiCore+ProfileResolution.swift",
            "App/KiwiCore+GuiConfig.swift",
            "App/KiwiCore+Reset.swift",
        ] {
            let text = try Self.source(path)
            for needle in [
                "resolveSpaceDisplays()", "refreshStickyReach()",
                "emitSpaceChange()", "retile(pass:",
            ] {
                #expect(
                    Self.count(needle, in: text) == 0,
                    "\(path): \(needle)"
                )
            }
            #expect(
                Self.count("finishArrangementApply(", in: text) > 0,
                "\(path)"
            )
        }
    }
}
