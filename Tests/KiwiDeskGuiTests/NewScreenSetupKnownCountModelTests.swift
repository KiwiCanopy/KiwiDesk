import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The New Screen Setup window on a screen count the picked profile
/// already stores (#3644 ▸ ruling 2026-12-03): Use only renumbers,
/// its chips plain and its caption pointing at Settings ▸ Screens,
/// while Copy… still moves Spaces and keeps its edits across a
/// visit to Use. Built, never shown.
@MainActor
@Suite("New Screen Setup on a known count, window (#3644)", .serialized)
struct NewScreenSetupKnownCountModelTests {
    private let left = Display(
        id: DisplayID(3),
        name: "DELL",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )
    private let right = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 1920, y: 0, width: 1440, height: 900)
    )

    /// Desk saved on these two screens, so it stores count 2.
    private func deskModel() throws -> (KiwiCore, NewScreenSetupModel) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-kc-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([left, right]))
        core.execute("save_profile", args: [.string("Desk")])
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: "Desk",
                fingerprints: core.liveFingerprints
            ),
            core: core,
            close: {}
        )
        return (core, model)
    }

    /// A Space on Screen 1, moved to Screen 2.
    private func moveOne(
        _ model: NewScreenSetupModel
    ) throws -> SpaceID {
        let first = try #require(model.screens.first { $0.number == 1 })
        let space = try #require(
            first.spaces.first { !model.followingMain.contains($0) }
        )
        model.move(space, toScreen: 2)
        return space
    }

    @Test("Use keeps the stored arrangement and refuses a move")
    func useFixesTheArrangement() throws {
        let (_, model) = try deskModel()
        #expect(model.storesArrangement)
        #expect(model.fixesArrangement)
        #expect(!model.movesSpaces)
        let space = try moveOne(model)
        #expect(!model.holdsEdits)
        #expect(!model.isEdited)
        #expect(model.screenNumber(of: space) == 1)
    }

    @Test("Copy moves, and its edits wait out a visit to Use")
    func copyEditsSurviveUse() throws {
        let (_, model) = try deskModel()
        model.choose(.copy)
        #expect(model.movesSpaces)
        let space = try moveOne(model)
        #expect(model.isEdited)
        model.choose(.use)
        #expect(!model.isEdited)
        #expect(model.shownArrangement == model.suggestion)
        #expect(model.screenNumber(of: space) == 1)
        model.choose(.copy)
        #expect(model.isEdited)
        #expect(model.screenNumber(of: space) == 2)
    }

    @Test("Use after Copy's edits stores the profile as it was")
    func useIgnoresCopyEdits() throws {
        let (core, model) = try deskModel()
        let before = try core.profiles.read(name: "Desk").spaceMonitorMap
        model.choose(.copy)
        _ = try moveOne(model)
        model.choose(.use)
        model.primary()
        #expect(model.failure == nil)
        #expect(
            try core.profiles.read(name: "Desk").spaceMonitorMap == before
        )
    }

    @Test("Later after Copy's edits runs the stored arrangement")
    func laterIgnoresCopyEdits() throws {
        let (core, model) = try deskModel()
        model.choose(.copy)
        let space = try moveOne(model)
        model.setNumber(2, forScreenNumbered: 1)
        model.later()
        #expect(model.failure == nil)
        #expect(core.sessionScreenOrder(for: "Desk") == model.order)
        let desk = try core.profiles.read(name: "Desk")
        #expect(
            core.arrangement(of: desk, in: model.order)[space]
                == model.order.view(of: desk.spaceMonitorMap)[space]
        )
    }

    @Test("the caption names where the Spaces move")
    func captionPointsAtSettings() {
        LocalizationManager.shared.select("en")
        #expect(
            NewScreenSetupWords.knownCaption("Desk")
                == "Once Desk is in use, you can move its Spaces in "
                + "Settings ▸ Screens."
        )
    }
}
