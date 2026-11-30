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
        core.handle(.displaysChanged([left, right]))
        for name in names {
            core.execute("save_profile", args: [.string(name)])
        }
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

    @Test("a Space following the main screen does not move")
    func followingMainStays() throws {
        let core = try core(saving: ["Desk"])
        var desk = try core.profiles.read(name: "Desk")
        let space = try #require(desk.spaces.first)
        desk.mainSpaces = [space]
        try core.profiles.write(desk)
        let model = model(core, suggested: "Desk")
        #expect(model.followingMain == [space])
        // Off its stored number, so the move would write a key if
        // nothing refused it, whichever screen the host calls main.
        let stored = model.arrangement[space]?.number
        model.move(space, toScreen: stored == 1 ? 2 : 1)
        #expect(!model.isEdited)
        #expect(model.arrangement[space]?.number == stored)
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
                == "The Standard setup lays out its Spaces "
                + "automatically for these screens."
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
        desk.mainSpaces = []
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

    /// A move's caption adds a line; the window grows to its
    /// tallest choice and never shrinks back.
    @Test("the window grows with a caption and never shrinks")
    func windowGrows() throws {
        LocalizationManager.shared.select("en")
        let model = model(try core(saving: ["Desk"]), suggested: "Desk")
        let window = NewScreenSetupWindow.makeWindow(model: model)
        func height() -> CGFloat {
            window.contentRect(forFrameRect: window.frame).height
        }
        let watch = NewScreenSetupWindow.watchGrowth(of: window, for: model)
        defer { watch.cancel() }
        let before = height()
        _ = try moveOne(model)
        // The sink runs on the main run loop's next turn.
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        let grown = height()
        #expect(grown > before)
        #expect(
            grown + 0.5
                >= NewScreenSetupWindow.tallest(model)
                + UpdateWindowMetrics.titleBar
        )
        model.restoreSuggestion()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        #expect(height() == grown)
    }
}
