import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// While the Starter is loaded the Settings Save is Save as New
/// Profile…, and that Save makes the user's own profile live
/// (#3644 ▸ newcomers ruling 5).
@Suite("Starter Save as New (#3644)", .serialized)
@MainActor
struct StarterSaveAsNewTests {
    private let screen = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )

    /// A model over a core seeded onto the Starter, tiling.
    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        try core.saveGuiConfig(GuiConfig())
        core.handle(.displaysChanged([screen]))
        core.seedFirstRunStarterProfile()
        #expect(core.profiles.activeIsStarterSetup)
        let model = makeTestModel(core: core)
        model.coreHold = .running
        model.reload()
        return model
    }

    @Test("the Starter's Save is Save as New Profile…")
    func starterSaveIsSaveAsNew() throws {
        LocalizationManager.shared.select("en")
        let model = try makeModel()
        #expect(model.activeProfile != nil)
        #expect(model.starterLoaded)
        #expect(model.primarySaveAction == .saveAsNewProfile)
        #expect(model.primarySaveLabel == "Save as New Profile…")
    }

    /// The control: a profile of the user's own keeps plain Save.
    @Test("a profile of the user's own keeps Save")
    func ownProfileKeepsSave() throws {
        let model = try makeModel()
        model.saveAsNewProfile(named: "My Setup")
        #expect(model.core.profiles.currentName == "My Setup")
        #expect(!model.core.profiles.activeIsStarterSetup)
        model.reload()
        #expect(!model.starterLoaded)
        #expect(model.primarySaveAction == .updateActiveProfile)
    }
}
