import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Make Default on the Settings model sets this Mac's default for
/// the screen count its control names, never the connected count in
/// its place (#4088).
@MainActor
@Suite("Make Default sets the count it names (#4088)")
struct MakeDefaultCountTests {
    /// One screen connected; "Two" is saved for two screens, "One"
    /// for the connected one and is its default.
    private func seeded() throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        for (name, screens) in [("One", ["A"]), ("Two", ["B", "C"])] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [
                        MonitorSet(monitors: screens.map { "\($0):100x100" })
                    ],
                    spaces: ["1", "2"],
                    spaceModes: ["1": .bsp, "2": .bsp],
                    settings: TilingSettings()
                )
            )
        }
        core.loadConfig()
        try core.setDefaultProfile("One", count: 1)
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.connectedScreenCount == 1)
        return (model, core)
    }

    private func defaults(_ model: SettingsModel) -> [String: Set<Int>] {
        Dictionary(
            uniqueKeysWithValues: model.profileSummaries.map {
                ($0.name, $0.defaultCounts)
            }
        )
    }

    private func pick(_ model: SettingsModel, _ name: String, _ count: Int) {
        model.makeDefault(named: name)
    }

    @Test("a two-screen profile becomes the default for two screens")
    func setsTheNamedCount() throws {
        let (model, _) = try seeded()
        pick(model, "Two", 2)
        #expect(defaults(model) == ["One": [1], "Two": [2]])
    }
}
