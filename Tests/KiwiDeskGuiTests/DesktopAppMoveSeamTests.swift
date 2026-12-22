import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A whole app's move has one sender, whose callers ask first, and
/// KiwiHub keeps its panel open to say why none runs (#3943,
/// os-private-apis-desktop-routes.md).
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

    /// Past the close the reason is spoken only.
    @Test("moving your window shows the refusal in the panel")
    func yoursRefusesInThePanel() {
        LocalizationManager.shared.select("en")
        // The host may have the bridge, which refuses nothing here and
        // would move its real windows.
        WMBridge.classResolverOverride = { _ in nil }
        defer { WMBridge.classResolverOverride = nil }
        let core = makeTestCore()
        let hidden: UInt64 = 2
        var assigned = 0
        core.desktopMemory.appMove.isAvailable = { true }
        core.desktopMemory.appMove.assign = { _, _ in
            assigned += 1
            return false
        }
        core.desktopMemory.readDesktops = {
            DesktopSnapshot(
                authority: 1,
                mainUUID: "A",
                mainCurrentSpace: 1,
                currentSpaces: ["A": 1],
                spaces: [1, hidden].map {
                    NativeSpace(
                        id: $0,
                        displayUUID: "A",
                        isCurrent: $0 == 1,
                        isUser: true
                    )
                }
            )
        }
        for id: UInt32 in [1, 2] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(id),
                        pid: 900_400,
                        appName: "App"
                    )
                )
            )
        }
        let desktop = DesktopsStateTests.desktop(
            2,
            shown: false,
            [DesktopsStateTests.line("9", [])]
        )
        let overview = DesktopOverview(
            screens: [],
            yours: WindowID(1)
        )
        let controller = JumpPanelController(core: core)
        let line = DesktopsTarget(
            space: SpaceID("9"),
            desktop: desktop,
            display: DisplayID(1),
            lastFocused: nil
        )
        for action in [
            DesktopsAction.moveYoursToDesktop(desktop),
            // A shown Desktop with no Space named is the same verb.
            .moveYoursToDesktop(
                DesktopsStateTests.desktop(1, shown: true, [])
            ),
            .moveYours(line, follow: false), .moveYours(line, follow: true),
        ] {
            let model = JumpModel(
                snapshot: JumpSnapshot(
                    entries: [],
                    here: nil,
                    hereIcon: nil
                ),
                icons: [:],
                rowCap: 6
            )
            model.desktopsDoors.load = { DesktopsStateTests.overview() }
            model.setScope(.desktops)
            controller.perform(action, in: overview, model: model)
            #expect(
                model.desktops?.refusal
                    == "Only apps with one window can move to another Desktop"
            )
        }
        #expect(assigned == 0)
    }
}
