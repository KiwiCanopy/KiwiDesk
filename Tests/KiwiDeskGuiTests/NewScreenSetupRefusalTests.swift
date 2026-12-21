import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile that changes under the open New Screen Setup window:
/// Core refuses the arrangement shown, the window says why and goes
/// back to the suggestion, and the next answer works (#3992).
@MainActor
@Suite("New Screen Setup refusals (#3992)", .serialized)
struct NewScreenSetupRefusalTests {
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

    /// The window open on Desk, which knows one screen, with one of
    /// its Spaces moved to the second.
    private func editedModel(
        close: @escaping () -> Void
    ) throws -> NewScreenSetupModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3992-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([right]))
        let one = try #require(ScreenSlotKey(parsing: "1/1"))
        core.execute("save_profile", args: [.string("Desk")])
        var desk = try core.profiles.read(name: "Desk")
        for space in desk.spaces { desk.pin(space, to: one) }
        try core.profiles.write(desk)
        core.handle(.displaysChanged([left, right]))
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: "Desk",
                fingerprints: core.liveFingerprints
            ),
            core: core,
            close: close
        )
        let space = try #require(desk.spaces.first)
        model.move(space, toScreen: 2)
        try #require(model.isEdited)
        return model
    }

    @Test("a lost Space is named as a changed profile, and Use works again")
    func lostSpaceRecovers() throws {
        var closed = false
        let model = try editedModel { closed = true }
        var desk = try model.core.profiles.read(name: "Desk")
        let gone = try #require(desk.spaces.last)
        try #require(desk.spaces.count > 1)
        desk.unpinAll(gone)
        desk.spaces.removeAll { $0 == gone }
        desk.spaceModes[gone] = nil
        try model.core.profiles.write(desk)

        model.primary()

        let failure = try #require(model.failure)
        #expect(failure.title == "Couldn't Set Up the Screens")
        #expect(failure.message.hasPrefix("The profile changed while"))
        #expect(!closed)
        #expect(!model.isEdited)
        #expect(model.arrangement[gone] == nil)

        model.primary()
        #expect(closed)
    }

    /// The answer landed, so the window must not offer it again.
    @Test("an answer that landed closes the window once its alert ends")
    func landedAnswerCloses() throws {
        var closes = 0
        let model = try editedModel { closes += 1 }
        let core = model.core
        try core.profiles.write(
            Profile(
                name: "Other",
                monitorSets: [MonitorSet(monitors: core.liveFingerprints)],
                spaces: ["1"],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let path = try core.profiles.fileURL(name: "Other").path
        let lock = { (on: Bool) in
            try FileManager.default.setAttributes(
                [.immutable: on],
                ofItemAtPath: path
            )
        }
        try lock(true)
        defer { try? lock(false) }

        model.primary()

        // The load landed: the title names only the claim (#4119).
        #expect(model.failure?.title == "Couldn't Update the Other Profile")
        let said = model.failure?.message ?? ""
        #expect(said.contains("“Desk” was loaded"))
        #expect(closes == 0)
        model.dismissFailure()
        model.dismissFailure()
        #expect(model.failure == nil)
        #expect(closes == 1)
    }

    /// The Profiles page gives Desk another setup of two screens.
    @Test("a count stored meanwhile is read again, and Use works")
    func storedCountRecovers() throws {
        var closed = false
        let model = try editedModel { closed = true }
        try #require(!model.storesArrangement)
        try model.core.claimMonitorSet(["A", "B"], for: "Desk")

        model.primary()

        #expect(
            model.failure?.message == NewScreenSetupWords.arrangementStored
        )
        #expect(!closed)
        #expect(model.storesArrangement)

        model.primary()
        #expect(closed)
    }
}
