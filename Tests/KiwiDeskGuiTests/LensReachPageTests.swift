import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An open lens page beside `set_reach` (#4542): its checklist shows
/// what the command stored.
@Suite("Lens page beside set_reach (#4542)", .serialized)
@MainActor
struct LensReachPageTests {
    @Test("a clean page takes the command's profiles")
    func cleanPageFollows() throws {
        let core = makeTestCore()
        core.eventLoop.ownKeyWindow = { nil }
        try core.guiConfigStore.save(GuiConfig())
        for name in ["Home", "Work"] {
            try core.profiles.write(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: [])],
                    spaceModes: [:],
                    settings: TilingSettings()
                )
            )
        }
        core.setAppWide(persisting: true) {
            $0.visionLenses = [VisionLens(name: "Writing")]
        }
        let model = makeTestModel(core: core)
        model.reload()
        core.onRulesKept = { model.adoptRuleKeep() }
        #expect(model.lensReach("Writing") == ["Home", "Work"])
        let answer = core.execute(
            "set_reach",
            args: [.string("/lenses/Writing"), .string("Home")]
        )
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(model.lensReach("Writing") == ["Home"])
        #expect(!model.isDirty)
    }
}
