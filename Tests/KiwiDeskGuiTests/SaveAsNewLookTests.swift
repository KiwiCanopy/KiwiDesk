import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Save as new profile… stores the page's look by the switch of the
/// profile it is made from (#4520).
@Suite("Save as new profile… and the shared look (#4520)", .serialized)
@MainActor
struct SaveAsNewLookTests {
    private static let own = "#0A0B0C"
    private static let edit = "#0A0B0D"

    /// Work loaded beside a shared look, following it or not.
    private func makeModel(follows: Bool) throws -> SettingsModel {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        core.crossWith(LookBody(of: TilingSettings()))
        var settings = TilingSettings()
        if !follows { settings.kiwishelf.fillColor = Self.own }
        try core.profiles.save(
            Profile(
                name: "Work",
                monitorSets: [MonitorSet(monitors: [])],
                spaces: ["1"],
                spaceModes: [:],
                settings: settings,
                look: follows ? nil : .own
            )
        )
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    @Test("a look of one's own goes along, edit included")
    func ownGoesAlong() throws {
        let model = try makeModel(follows: false)
        let shared = try #require(model.core.sharedLook)
        model.config.settings.kiwishelf.fillColor = Self.edit
        model.saveAsNewProfile(named: "Travel")
        #expect(model.profileWarning == nil)
        let travel = try model.core.profiles.read(name: "Travel")
        #expect(travel.look == .own)
        #expect(travel.settings.kiwishelf.fillColor == Self.edit)
        #expect(model.core.sharedLook == shared)
        #expect(model.core.guiConfigStore.load()?.look == shared)
    }

    @Test("a follower's edit goes to the shared look")
    func followerFollows() throws {
        let model = try makeModel(follows: true)
        model.config.settings.kiwishelf.fillColor = Self.edit
        model.saveAsNewProfile(named: "Travel")
        #expect(model.profileWarning == nil)
        #expect(try model.core.profiles.read(name: "Travel").look == nil)
        #expect(
            model.core.sharedLook?.colors["kiwishelf.fill_color"]
                == Self.edit
        )
    }
}
