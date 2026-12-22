import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A whole app's move has one sender, whose callers ask first
/// (#3943, os-private-apis-desktop-routes.md).
@MainActor
@Suite("Desktop move of a whole app, its callers", .tags(.census))
struct DesktopAppMoveSeamTests {
    private static let core = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDeskCore")

    private func files(spelling needle: String) throws -> [String] {
        try SourceScan.censusSources(under: Self.core).filter {
            try SourceScan.strippedSource(at: $0).contains(needle)
        }.map(\.lastPathComponent).sorted()
    }

    /// A caller that skips the count moves every window of the app.
    /// A new one joins this list with its `moveTakesOtherWindows`.
    @Test("one assigner is built, and two verbs send through it")
    func oneAssignerTwoSenders() throws {
        #expect(
            try files(spelling: "AppDesktopMove()")
                == ["DesktopMemory.swift"]
        )
        #expect(
            try files(spelling: "SkyLight.assignProcess(")
                == ["AppDesktopMove.swift"]
        )
        #expect(
            try files(spelling: "appMove.move(")
                == ["KiwiCore+DesktopMoveRoute.swift"]
        )
        #expect(
            try files(spelling: "sendToDesktop(") == [
                "KiwiCore+DesktopMove.swift",
                "KiwiCore+DesktopMoveAway.swift",
                "KiwiCore+DesktopMoveRoute.swift",
            ]
        )
        #expect(
            try files(spelling: "after: moveReapDelay")
                == ["KiwiCore+DesktopMove.swift"]
        )
        #expect(
            try files(spelling: "moveTakesOtherWindows(") == [
                "KiwiCore+AwayMoveVerdict.swift",
                "KiwiCore+DesktopMoveRefusal.swift",
                "KiwiCore+DesktopMoveRoute.swift",
            ]
        )
    }

    /// What no host can show: the version gate and the wiring.
    @Test("the production defaults and wiring stand")
    func productionWiring() throws {
        func squeezed(_ path: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/" + path)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let move = try squeezed("KiwiDeskCore/OS/AppDesktopMove.swift")
        #expect(move.contains("guard#available(macOS27.3,*)else{return"))
        #expect(move.contains("SkyLight.assignProcess($0,to:$1)"))
        #expect(
            try squeezed("KiwiDeskCore/App/KiwiCore+Bootstrap.swift")
                .contains("desktopMemory.appMove.onLog=log")
        )
        #expect(
            try squeezed(
                "KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
            ).contains("after:followReapDelay")
        )
        // `makeTestModel` pins the reach, so only the source shows
        // where it comes from (#4155).
        #expect(
            try squeezed("KiwiDesk/Settings/SettingsModel.swift")
                .contains(
                    "self.desktopCapability=DesktopCapability(core:core)"
                )
        )
        #expect(
            try squeezed("KiwiDesk/Settings/DesktopCapability.swift")
                .contains("move:core.canMoveToDesktops")
        )
        #expect(SkyLight.assignsProcesses)
    }

    @Test("Settings offers the moves where only they are possible")
    func settingsOffersMoves() {
        let model = makeTestModel()
        func offer() -> Set<Int>? {
            ShortcutsFamilyRows.ofDraft(model, layer: KeyLayer.defaultName)
                .desktops.boundMoves
        }
        #expect(offer() != nil)
        model.canMoveToDesktops = true
        #expect(offer() == nil)
    }
}
