import Foundation
import Testing

@testable import KiwiDeskCore

/// A config load has one shape (#4009): callers pass inputs to one
/// entry, one read of `gui.json` serves the load's readers after the
/// Lua run, and every whole-arrangement apply ends on one tail.
/// Behaviour lives in each step's own suite; these hold the wiring
/// no fixture can see.
@Suite("Config load shape (#4009)")
struct ConfigLoadShapeTests {
    /// The file, line comments dropped and whitespace squashed.
    private static func source(_ path: String) throws -> String {
        try String(
            contentsOf: scriptFixtureRepoRoot().appendingPathComponent(
                "Sources/KiwiDeskCore/" + path
            ),
            encoding: .utf8
        )
        .split(separator: "\n", omittingEmptySubsequences: false)
        .map { line in
            line.range(of: "//").map { line[..<$0.lowerBound] } ?? line
        }
        .joined().split(whereSeparator: \.isWhitespace).joined()
    }

    /// The overlay and the keep run inside the entry, so a caller
    /// cannot order them its own way (V4-8).
    @Test("each caller hands the load its inputs")
    func callersPassInputs() throws {
        let adopt = try Self.source("App/KiwiCore+GuiAdopt.swift")
        #expect(
            adopt.contains(
                "loadConfig(overlaying:config,keepingModesExcept:nil)"
            )
        )
        #expect(!adopt.contains("applyProfileScopedState("))
        let restore = try Self.source("App/KiwiCore+BackupRestore.swift")
        #expect(
            restore.contains(
                "loadConfig(overlaying:initLua.leavesSettingsToGui"
                    + "?bundle.config:nil,keepingModesExcept:nil)"
            )
        )
        #expect(!restore.contains("applyProfileScopedState("))
        let save = try Self.source("App/KiwiCore+GuiConfig.swift")
        #expect(
            save.contains(
                "loadConfig(overlaying:nil,keepingModesExcept:edited)"
            )
        )
        let entry = try Self.source("App/KiwiCore+ConfigReload.swift")
        #expect(
            entry.contains(
                "letkept=edited.map{modesToKeep(except:$0)}??[:]"
            )
        )
        #expect(
            entry.contains(
                "scheduleLookSettle()"
                    + "ifletoverlay{applyProfileScopedState(from:overlay)}"
            )
        )
    }

    /// One read after the Lua run feeds its three readers (V4-9).
    @Test("the load's readers after the Lua run share one read")
    func oneSidecarRead() throws {
        let body = try Self.source("App/KiwiCore+Config.swift")
        #expect(body.contains("letsidecar=guiConfigStore.load()"))
        #expect(
            body.contains("!guiConfigIsNewer,sidecar==nil{")
        )
        #expect(body.contains("applyStructuredConfig(sidecar)"))
        #expect(body.contains("seedGuiSpaces(sidecar)"))
        let spaces = try Self.source("App/KiwiCore+GuiSpaces.swift")
        #expect(
            spaces.contains(
                "funcseedGuiSpaces(_sidecar:GuiConfig?){"
                    + "guardletconfig=sidecarelse{return}"
            )
        )
        let structured = try Self.source(
            "App/KiwiCore+StructuredConfig.swift"
        )
        #expect(
            structured.contains(
                "guardletconfig=structured(sidecar)else{return}"
            )
        )
    }

    /// The VM-failure branch resolves the families through their
    /// one home, not a hand list (V4-15).
    @Test("a failed VM resolves the behaviour families in one call")
    func vmFailureUsesTheHome() throws {
        let body = try Self.source("App/KiwiCore+Config.swift")
        #expect(
            body.contains(
                "applyBehaviorOverrides(base:nil,profile:nil)return"
            )
        )
        #expect(!body.contains("applyFocusWrap(profile:nil)"))
    }

    /// Four doors end on the shared tail (V4-14); a door that spells
    /// it by hand again drops a step the next edit adds there.
    @Test("every whole-arrangement apply ends on one tail")
    func oneTail() throws {
        let doors: [(String, Int)] = [
            ("Profiles/KiwiCore+ProfileResolution.swift", 2),
            ("App/KiwiCore+GuiConfig.swift", 1),
            ("App/KiwiCore+Reset.swift", 1),
        ]
        for (path, count) in doors {
            let text = try Self.source(path)
            #expect(
                text.components(separatedBy: "finishArrangementApply(")
                    .count - 1 == count,
                "\(path)"
            )
            #expect(!text.contains("retileFollowing("), "\(path)")
        }
        let tail = try Self.source("Profiles/KiwiCore+RestoreFollow.swift")
        #expect(
            tail.contains(
                "follow:RestoreFollow?){resolveSpaceDisplays()"
                    + "retileFollowing(follow,pass:pass)"
                    + "refreshStickyReach()}"
            )
        )
    }
}
