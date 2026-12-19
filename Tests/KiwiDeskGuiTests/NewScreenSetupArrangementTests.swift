import AppKit
import Combine
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Moving a profile's Spaces in the New Screen Setup window (#3644 ▸
/// previews items 1 and 8, rulings 1, 2 and 4): a chip's pick moves
/// a Space, the caption names what moved, Restore Suggestion and a
/// profile switch drop the edits, and Later, Use and Copy… carry
/// them. The window is built and inspected, never shown.
@MainActor
@Suite("New Screen Setup arrangement (#3644)", .serialized)
struct NewScreenSetupArrangementTests {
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

    private func core(saving names: [String]) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-l6-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        // Saved on one screen, so two is a count each profile meets
        // for the first time and its Spaces move (#3644 ▸ ruling
        // 2026-12-03). Each Space is pinned to that screen rather
        // than following the main one, as a lone screen's do, so the
        // suggestion keeps them all on Screen 1.
        core.handle(.displaysChanged([right]))
        let one = try #require(ScreenSlotKey(parsing: "1/1"))
        for name in names {
            core.execute("save_profile", args: [.string(name)])
            var profile = try core.profiles.read(name: name)
            for space in profile.spaces { profile.pin(space, to: one) }
            try core.profiles.write(profile)
        }
        core.handle(.displaysChanged([left, right]))
        return core
    }

    private func model(
        _ core: KiwiCore,
        suggested: String?,
        close: @escaping () -> Void = {}
    ) -> NewScreenSetupModel {
        NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: suggested,
                fingerprints: core.liveFingerprints
            ),
            core: core,
            close: close
        )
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

    @Test("a pick moves the Space, captions it and offers Restore")
    func moveCaptionsAndRestores() throws {
        let model = model(try core(saving: ["Desk"]), suggested: "Desk")
        #expect(model.movesSpaces)
        #expect(!model.isEdited)
        let space = try moveOne(model)
        #expect(model.isEdited)
        #expect(model.screenNumber(of: space) == 2)
        let second = try #require(model.screens.first { $0.number == 2 })
        #expect(model.moved(onto: second).contains { $0.from == 1 })
        model.restoreSuggestion()
        #expect(!model.isEdited)
        #expect(model.screenNumber(of: space) == 1)
    }

    @Test("a move pins a Space following the main screen")
    func followingMainPinsOnMove() throws {
        let core = try core(saving: ["Desk"])
        var desk = try core.profiles.read(name: "Desk")
        let space = try #require(desk.spaces.first)
        desk.unpinAll(space)
        try core.profiles.write(desk)
        let model = model(core, suggested: "Desk")
        #expect(model.followingMain == [space])
        // A move pins it to the screen it lands on (#3805), and
        // Follows main screen unpins it again.
        model.move(space, toScreen: 2)
        #expect(model.isEdited)
        #expect(model.arrangement[space]?.number == 2)
        #expect(!model.followingMain.contains(space))
        model.followMain(space)
        #expect(model.arrangement[space] == nil)
        #expect(model.followingMain == [space])
    }

    @Test("picking another profile drops the edits silently")
    func pickDropsEdits() throws {
        let model = model(
            try core(saving: ["Desk", "Studio"]),
            suggested: "Desk"
        )
        _ = try moveOne(model)
        model.pick("Studio")
        #expect(model.picked == "Studio")
        #expect(!model.isEdited)
        #expect(model.failure == nil)
    }

    @Test("Use stores the arrangement the window shows")
    func useCarriesEdits() throws {
        let core = try core(saving: ["Desk"])
        let model = model(core, suggested: "Desk")
        let space = try moveOne(model)
        let key = try #require(model.order.key(number: 2))
        model.primary()
        #expect(model.failure == nil)
        let desk = try core.profiles.read(name: "Desk")
        #expect(
            model.order.view(of: desk.spaceMonitorMap)[space] == key
        )
    }

    /// The profile lost a Space while the window was open, so the
    /// shown arrangement names one it no longer has (#3992).
    @Test("a refused arrangement says why and can be answered again")
    func refusedArrangementRecovers() throws {
        LocalizationManager.shared.select("en")
        let core = try core(saving: ["Desk"])
        var closed = false
        let model = model(core, suggested: "Desk") { closed = true }
        _ = try moveOne(model)
        var desk = try core.profiles.read(name: "Desk")
        let gone = try #require(desk.spaces.last)
        try #require(desk.spaces.count > 1)
        desk.unpinAll(gone)
        desk.spaces.removeAll { $0 == gone }
        desk.spaceModes[gone] = nil
        try core.profiles.write(desk)

        model.primary()

        let failure = try #require(model.failure)
        #expect(failure.hasPrefix("The profile changed while"))
        #expect(!closed)
        #expect(!model.isEdited)
        #expect(model.arrangement[gone] == nil)

        model.primary()
        #expect(closed)
    }

    @Test("Copy… starts with the arrangement the window shows")
    func copyCarriesEdits() throws {
        let core = try core(saving: ["Desk"])
        let model = model(core, suggested: "Desk")
        let space = try moveOne(model)
        let key = try #require(model.order.key(number: 2))
        model.choose(.copy)
        #expect(model.isEdited)
        model.primary()
        model.newName = "Desk copy"
        model.confirmName()
        #expect(model.failure == nil)
        let copy = try core.profiles.read(name: "Desk copy")
        #expect(
            model.order.view(of: copy.spaceMonitorMap)[space] == key
        )
        let desk = try core.profiles.read(name: "Desk")
        #expect(model.order.view(of: desk.spaceMonitorMap)[space] != key)
    }

    @Test("Later runs the edits for the session and stores nothing")
    func laterRunsEdits() throws {
        let core = try core(saving: ["Desk"])
        var closed = false
        let model = model(core, suggested: "Desk") { closed = true }
        let space = try moveOne(model)
        let key = try #require(model.order.key(number: 2))
        model.later()
        #expect(closed)
        let desk = try core.profiles.read(name: "Desk")
        #expect(core.arrangement(of: desk, in: model.order)[space] == key)
        #expect(model.order.view(of: desk.spaceMonitorMap)[space] != key)
    }

    @Test("the Standard is a pick of its own, and New greys the chips")
    func standardAndNew() throws {
        LocalizationManager.shared.select("en")
        let core = try core(saving: ["Desk", "Studio"])
        let model = model(core, suggested: nil)
        #expect(model.picked == nil)
        #expect(model.choices == [.new])
        #expect(model.picksProfile)
        #expect(!model.movesSpaces)
        #expect(model.profiles == ["Desk", "Studio"])
        model.pick("Desk")
        #expect(model.choice == .use)
        #expect(model.movesSpaces)
        model.choose(.new)
        #expect(model.greysPicture)
        #expect(!model.movesSpaces)
        // The greyed pop-up may still pick; the model refuses it.
        model.pick("Studio")
        #expect(model.picked == "Desk")
        #expect(
            NewScreenSetupWords.standardLine(2)
                == "The Standard Spaces lay out automatically for "
                + "these screens."
        )
    }

    @Test("the main mark says where macOS sets it, and is spoken")
    func mainMark() {
        LocalizationManager.shared.select("en")
        #expect(
            ScreenCardHeader.spokenName("Studio", isMain: true)
                == "Studio, main screen"
        )
        #expect(
            ScreenCardHeader.spokenName("Studio", isMain: false)
                == "Studio"
        )
        #expect(
            ScreenCardHeader.mainHelp.hasPrefix(
                "The main screen in System Settings ▸ Displays"
            )
        )
    }

    /// Desk knows three screens; the third is gone, so its Spaces
    /// land on Screen 1 and are captioned there, by their old
    /// number, as the suggestion opens.
    @Test("a gone screen's Spaces are captioned where they land")
    func goneScreenIsCaptioned() throws {
        let core = try core(saving: [])
        let third = Display(
            id: DisplayID(7),
            name: "LG",
            frame: CGRect(x: 3360, y: 0, width: 1920, height: 1080)
        )
        core.handle(.displaysChanged([left, right, third]))
        core.execute("save_profile", args: [.string("Desk")])
        var desk = try core.profiles.read(name: "Desk")
        let moved = try #require(desk.spaces.last)
        desk.pin(moved, to: try #require(ScreenSlotKey(parsing: "3/3")))
        try core.profiles.write(desk)
        core.handle(.displaysChanged([left, right]))
        let model = model(core, suggested: "Desk")
        #expect(model.homes[moved] == .gone(3))
        #expect(model.change == ScreenOrder.Change(gone: [3]))
        LocalizationManager.shared.select("en")
        #expect(
            NewScreenSetupWords.status(model.ask, change: model.change)
                == "Desk hasn\u{2019}t been used with these screens "
                + "before. For now, Screen 3\u{2019}s Spaces show on "
                + "Screen 1."
        )
        let landing = try #require(
            model.screens.first { $0.spaces.contains(moved) }
        )
        #expect(
            model.moved(onto: landing).contains {
                $0.from == 3 && $0.spaces.contains(moved)
            }
        )
    }

    /// Later keeps the pick running whatever the radio says: the
    /// radio is the primary button's choice.
    @Test("Later under New runs the picked profile's edits")
    func laterUnderNewRunsThePick() throws {
        let core = try core(saving: ["Desk"])
        let model = model(core, suggested: "Desk")
        let space = try moveOne(model)
        let key = try #require(model.order.key(number: 2))
        model.choose(.new)
        model.later()
        let desk = try core.profiles.read(name: "Desk")
        #expect(core.arrangement(of: desk, in: model.order)[space] == key)
    }
}
