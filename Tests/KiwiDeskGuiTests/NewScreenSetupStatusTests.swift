import AppKit
import Combine
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The New Screen Setup window's status line, its captions' edges
/// and its growth (#3644 ▸ previews items 1 and 7): what the
/// suggestion changed, a gone screen whose number the receiving
/// screen holds, the guards a move and the change read, and the
/// wiring `show` opens the window through. Built, never shown.
@MainActor
@Suite("New Screen Setup status and growth (#3644)", .serialized)
struct NewScreenSetupStatusTests {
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
    private let third = Display(
        id: DisplayID(7),
        name: "LG",
        frame: CGRect(x: 3360, y: 0, width: 1920, height: 1080)
    )

    private func core(screens: [Display]) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-l6s-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged(screens))
        return core
    }

    private func model(
        _ core: KiwiCore,
        suggested: String?
    ) -> NewScreenSetupModel {
        NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: core.liveFingerprints.count,
                suggested: suggested,
                fingerprints: core.liveFingerprints
            ),
            core: core,
            close: {}
        )
    }

    private func key(_ raw: String) throws -> ScreenSlotKey {
        try #require(ScreenSlotKey(parsing: raw))
    }

    /// Desk saved on DELL, LAPTOP and LG (Screens 1–3): the first
    /// Space on Screen 1, the last on Screen 3, the rest on 2. DELL
    /// leaves, so LAPTOP and LG are Screens 1 and 2 now, and Screen
    /// 1 holds the gone DELL's Space as well as its own.
    private func goneDellDesk() throws -> (KiwiCore, [SpaceID]) {
        let core = try core(screens: [left, right, third])
        core.execute("save_profile", args: [.string("Desk")])
        var desk = try core.profiles.read(name: "Desk")
        let spaces = desk.spaces
        for (index, space) in spaces.enumerated() {
            let number =
                index == 0 ? 1 : index == spaces.count - 1 ? 3 : 2
            desk.pin(space, to: try key("3/\(number)"))
        }
        try core.profiles.write(desk)
        core.handle(.displaysChanged([right, third]))
        return (core, spaces)
    }

    @Test("a gone screen is captioned where its number lands")
    func goneNumberEqualsTheLanding() throws {
        let (core, spaces) = try goneDellDesk()
        let model = model(core, suggested: "Desk")
        let gone = try #require(spaces.first)
        #expect(model.homes[gone] == .gone(1))
        let first = try #require(model.screens.first { $0.number == 1 })
        #expect(first.spaces.contains(gone))
        #expect(
            model.moved(onto: first).contains {
                $0.from == 1 && $0.spaces == [gone]
            }
        )
        // Screen 2 shows only its own Spaces: no caption.
        let second = try #require(model.screens.first { $0.number == 2 })
        #expect(!second.spaces.isEmpty)
        #expect(model.moved(onto: second).isEmpty)
    }

    @Test("a move under New or the Standard is refused")
    func noMoveWhereChipsAreStill() throws {
        let (core, spaces) = try goneDellDesk()
        let model = model(core, suggested: "Desk")
        let space = try #require(spaces.last)
        model.choose(.new)
        model.move(space, toScreen: 1)
        #expect(!model.isEdited)
        model.choose(.use)
        model.pick(nil)
        model.move(space, toScreen: 1)
        #expect(model.arrangement.isEmpty)
    }

    @Test("the change is named only for a suggestion that runs")
    func changeGuards() throws {
        let known = try core(screens: [left, right])
        known.execute("save_profile", args: [.string("Desk")])
        #expect(
            known.newScreenSetupChange(
                for: "Desk",
                in: known.newScreenSetupOrder(for: "Desk")
            ) == nil
        )
        let (core, spaces) = try goneDellDesk()
        let model = model(core, suggested: "Desk")
        #expect(model.change == ScreenOrder.Change(gone: [1]))
        let space = try #require(spaces.last)
        model.move(space, toScreen: 1)
        model.later()
        #expect(
            core.newScreenSetupChange(for: "Desk", in: model.order) == nil
        )
        // Use adds two screens to Desk, which also knows three: the
        // three-screen setup is still a source, so only the count
        // guard says nothing is suggested here.
        let again = self.model(core, suggested: "Desk")
        again.primary()
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [2, 3])
        #expect(
            core.newScreenSetupChange(for: "Desk", in: again.order) == nil
        )
    }

    @Test("a gone screen outranks a new one; new screens take forms")
    func statusWords() {
        LocalizationManager.shared.select("en")
        let ask = NewScreenSetup(
            screenCount: 3,
            suggested: "Desk",
            fingerprints: []
        )
        func status(_ change: ScreenOrder.Change) -> String {
            NewScreenSetupWords.status(ask, change: change)
        }
        #expect(
            status(ScreenOrder.Change(gone: [2], added: [2, 3]))
                .hasSuffix("Screen 2\u{2019}s Spaces show on Screen 1.")
        )
        #expect(
            status(ScreenOrder.Change(added: [3]))
                .hasSuffix(
                    "the new screen takes Screen 3 with one temporary Space."
                )
        )
        #expect(
            status(ScreenOrder.Change(added: [2, 3]))
                .hasSuffix(
                    "the new screens take Screens 2 and 3, with one "
                        + "temporary Space each."
                )
        )
    }

    /// A move's caption adds a line; the window `show` opens grows
    /// to its tallest choice and never shrinks back.
    @Test("the opened window grows with a caption and never shrinks")
    func windowGrows() throws {
        LocalizationManager.shared.select("en")
        // Desk meets two screens for the first time, so its Spaces
        // move (#3644 ▸ ruling 2026-12-03).
        let core = try core(screens: [right])
        core.execute("save_profile", args: [.string("Desk")])
        // Pinned to that screen, so a move off it is narrated
        // (#3805: an unpinned Space follows the main screen).
        let one = try #require(ScreenSlotKey(parsing: "1/1"))
        var desk = try core.profiles.read(name: "Desk")
        for space in desk.spaces { desk.pin(space, to: one) }
        try core.profiles.write(desk)
        core.handle(.displaysChanged([left, right]))
        // Unledgered, the heal's seed draws no chip and no
        // temporary caption (#3802), as before seeds were drawn.
        core.healedSpaces = [:]
        let model = model(core, suggested: "Desk")
        let (window, growth) = NewScreenSetupWindow.open(model: model)
        defer { growth.cancel() }
        func height() -> CGFloat {
            window.contentRect(forFrameRect: window.frame).height
        }
        let before = height()
        let first = try #require(model.screens.first { $0.number == 1 })
        let space = try #require(first.spaces.first)
        model.move(space, toScreen: 2)
        // The sink runs on a later turn of the main run loop; a hang
        // guard, never a deadline (tests.md).
        let guardEnd = Date().addingTimeInterval(30)
        while height() <= before, Date() < guardEnd {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        let grown = height()
        #expect(grown > before)
        #expect(
            grown + 0.5
                >= NewScreenSetupWindow.tallest(model)
                + UpdateWindowMetrics.titleBar
        )
        model.restoreSuggestion()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        #expect(height() == grown)
    }

    /// `tallest` redraws under each choice; a growth that heard
    /// those redraws measured again on every turn, spinning the
    /// main thread (device, 2026-12-03).
    @Test("growth stops once the window has grown")
    func growthSettles() throws {
        let core = try core(screens: [right])
        core.execute("save_profile", args: [.string("Desk")])
        core.handle(.displaysChanged([left, right]))
        let model = model(core, suggested: "Desk")
        let (_, growth) = NewScreenSetupWindow.open(model: model)
        defer { growth.cancel() }
        var published = 0
        let count = model.$screens.sink { _ in published += 1 }
        defer { count.cancel() }
        model.setNumber(2, forScreenNumbered: 1)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let settled = published
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        #expect(published == settled)
    }

    /// New Profile… as the only choice is one sentence naming the
    /// button, never a title over a caption.
    @Test("New alone names the button it takes")
    func newAloneNamesItsButton() {
        LocalizationManager.shared.select("en")
        #expect(
            NewScreenSetupWords.newOnly(2)
                == "New Profile\u{2026} creates a new profile with the "
                + "Standard Spaces, laid out for these screens."
        )
    }
}
