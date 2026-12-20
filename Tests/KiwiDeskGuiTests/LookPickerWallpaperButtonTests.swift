import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "Wear with Wallpaper" on a shipped look's card (#3977 ▸ Ruling
/// 2026-12-18): ⌥↩ draws the look's own wallpaper and wears the look
/// with it, saving no copy, while ↩ leaves the wallpaper alone.
@Suite("Look picker's wallpaper button (#3977)", .serialized)
@MainActor
struct LookPickerWallpaperButtonTests {
    /// A core with one screen, whose drawings are counted, and the
    /// picker's controller over it.
    @MainActor private final class Desk {
        let core = makeTestCore()
        var draws = 0
        var fails = false
        /// What macOS names as the screen's wallpaper.
        var shown: URL?

        init() {
            core.state.workspaces.upsertDisplay(
                Display(
                    id: DisplayID(1),
                    name: "S",
                    frame: CGRect(x: 0, y: 0, width: 160, height: 100)
                )
            )
            let seams = core.lookWallpaperSeams
            core.desktopMemory.userSpaceVerdict = { _ in true }
            seams.desk = WallpaperDesk(
                current: { [unowned self] _ in shown },
                set: { _, _ in true }
            )
            seams.canvas = { _ in
                ScreenCanvas(points: CGSize(width: 160, height: 100), scale: 1)
            }
            seams.draw = { [unowned self] _, _, _ in
                draws += 1
                return fails
                    ? nil
                    : LookWallpaperDrawing.bitmap(
                        ScreenCanvas(
                            points: CGSize(width: 160, height: 100),
                            scale: 1
                        ),
                        bits: 8
                    )?.makeImage()
            }
        }
    }

    private func model(_ core: KiwiCore) -> LookPickerModel {
        let (cards, worn) = LookPickerController(core: core).cards()
        return LookPickerModel(
            cards: cards,
            worn: worn,
            settings: core.tiler.settings,
            spaceLabels: []
        )
    }

    private func line(_ model: LookPickerModel) -> String? {
        model.selected?.ownWallpaper.map {
            LookPickerText.ownWallpaper($0, failure: nil)
        }
    }

    @Test("every shipped card offers it, and says when its picture is on")
    func linesSayWhatIsOn() async throws {
        let desk = Desk()
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        let pill = try #require(
            desk.core.bundledLooks.first { $0.name == "Pill" }
        )
        pill.pick(into: &desk.core.tiler.settings)
        var model = model(desk.core)
        #expect(
            model.cards.allSatisfy {
                ($0.kind == .bundled) == ($0.ownWallpaper != nil)
            }
        )
        #expect(model.selected?.look.name == "Pill")
        #expect(line(model) == "Replaces your wallpaper")
        let drawn = try #require(await desk.core.lookWithOwnWallpaper(pill))
        drawn.pick(into: &desk.core.tiler.settings)
        let name = try #require(drawn.wallpaper?.names.first)
        desk.shown = desk.core.wallpaperCopies.url(of: name)
        model = self.model(desk.core)
        #expect(model.selected?.look.name == "Pill")
        // After an await another suite may own the locale, so the
        // state is read, not its English words.
        #expect(model.selected?.ownWallpaper == .on)
        #expect(desk.core.userLooks.isEmpty)
        // Changed by hand since: the next opening sees it (#4125).
        let own = desk.shown
        desk.shown = URL(fileURLWithPath: "/tmp/mine.heic")
        #expect(self.model(desk.core).selected?.ownWallpaper == .replaces)
        desk.shown = own
        // The others still replace it, and ↩ closes on the worn card.
        let others = model.cards.filter {
            $0.kind == .bundled && $0.look.name != "Pill"
        }
        #expect(others.allSatisfy { $0.ownWallpaper == .replaces })
        var closed = 0
        model.onClose = { closed += 1 }
        model.handle(.wear, repeated: false)
        #expect(closed == 1)
    }

    @Test("⌥↩ is the button's key, and no rename's")
    func key() {
        func key(_ code: UInt16, _ naming: Bool) -> LookPickerKey? {
            LookPickerPanel.key(
                keyCode: code,
                character: nil,
                modifiers: .option,
                naming: naming
            )
        }
        #expect(key(36, false) == .wearWithWallpaper)
        #expect(key(76, false) == .wearWithWallpaper)
        #expect(key(36, true) == nil)
        #expect(key(53, false) == nil)
    }

    @Test("a press draws; only Esc acts until it is done")
    func modelFlow() throws {
        let desk = Desk()
        desk.core.bundledLooks[0].pick(into: &desk.core.tiler.settings)
        let model = model(desk.core)
        var (asked, worn, closed, beeps) = (0, [String](), 0, 0)
        model.onWearWithWallpaper = { _ in asked += 1 }
        model.onWear = { worn.append($0.look.name) }
        model.onClose = { closed += 1 }
        model.onDeadKey = { beeps += 1 }
        // On the worn look too: it sets the picture again.
        #expect(model.selection == model.wornIndex)
        model.handle(.wearWithWallpaper, repeated: false)
        model.handle(.wearWithWallpaper, repeated: false)
        model.handle(.step(1), repeated: false)
        model.handle(.wear, repeated: false)
        #expect(asked == 1 && model.phase == .drawing)
        #expect(model.selection == model.wornIndex && worn.isEmpty)
        model.handle(.escape, repeated: false)
        #expect(closed == 1)
        // The button's press while it draws does nothing, no beep.
        model.wearWithWallpaper()
        #expect(asked == 1 && beeps == 0)
        model.failDrawing("why")
        #expect(model.phase == .browsing && model.drawingFailure == "why")
        #expect(beeps == 1 && !model.drawingShown)
        model.handle(.step(1), repeated: false)
        #expect(model.drawingFailure == nil)
        model.handle(.wearWithWallpaper, repeated: false)
        var drawn = desk.core.bundledLooks[1]
        drawn.wallpaper = .drawn(look: drawn.name, [1: "x.png"])
        model.wearDrawn(drawn)
        #expect(worn == [drawn.name] && model.phase == .wearing)
    }

    /// A quick drawing shows nothing; a long one dims the button and
    /// says so, once, and ends with the drawing. The wait is held, so
    /// "not yet" is read before it ends, not after a guessed sleep.
    @Test("the button says it draws only past its patience")
    func drawingShowsLate() async throws {
        let desk = Desk()
        let model = model(desk.core)
        let hold = Hold()
        model.patience = { await hold.wait() }
        model.select(
            try #require(model.cards.firstIndex { $0.kind == .bundled })
        )
        // Compared in the turn that speaks: another suite may switch
        // the language across an await.
        var cues = [Bool]()
        model.onAnnounce = {
            cues.append($0 == LookWallpaperDrawingCue.label)
        }
        model.handle(.wearWithWallpaper, repeated: false)
        for _ in 0..<20 { await Task.yield() }
        #expect(model.phase == .drawing && !model.drawingShown)
        hold.release()
        for _ in 0..<20 where !model.drawingShown { await Task.yield() }
        #expect(model.drawingShown)
        #expect(cues == [true])
        model.failDrawing("why")
        #expect(!model.drawingShown)
        // A quick one: done before its patience, nothing shown.
        model.handle(.wearWithWallpaper, repeated: false)
        model.failDrawing("why")
        hold.release()
        for _ in 0..<20 { await Task.yield() }
        #expect(!model.drawingShown)
        #expect(cues.filter { $0 }.count == 1)
    }

    @Test("a look without an own drawing answers ⌥↩ with a beep")
    func ownLooksHaveNone() {
        let look = LookPickerGroundTests.shipped[0]
        let model = LookPickerModel(
            cards: [LookPickerEntry(look: look, kind: .saved)],
            worn: nil,
            settings: TilingSettings(),
            spaceLabels: []
        )
        var (asked, beeps) = (0, 0)
        model.onWearWithWallpaper = { _ in asked += 1 }
        model.onDeadKey = { beeps += 1 }
        model.handle(.wearWithWallpaper, repeated: false)
        #expect((asked, beeps) == (0, 1))
        #expect(model.phase == .browsing)
    }

    /// The whole way: each press draws afresh, wears the look with its
    /// picture, and saves nothing.
    @Test("the picker wears the drawing and saves no look")
    func wearsWithoutSaving() async throws {
        let desk = Desk()
        desk.core.bundledLooks[0].pick(into: &desk.core.tiler.settings)
        for press in 1...2 {
            let controller = try open(desk)
            controller.model?.handle(.wearWithWallpaper, repeated: false)
            await controller.ownWallpaper?.value
            #expect(controller.model?.phase == .wearing)
            controller.close()
            #expect(desk.draws == press)
            #expect(desk.core.userLooks.isEmpty)
            let look = try #require(desk.core.wornLibraryLook)
            #expect(desk.core.wearsOwnWallpaper(look))
        }
    }

    @Test("closing while it draws wears nothing; a failure says so")
    func closeAndFailure() async throws {
        let desk = Desk()
        let closing = try open(desk)
        closing.model?.handle(.wearWithWallpaper, repeated: false)
        let running = closing.ownWallpaper
        let before = desk.core.tiler.settings.lookWallpaper
        closing.close()
        await running?.value
        #expect(desk.core.tiler.settings.lookWallpaper == before)
        desk.fails = true
        let controller = try open(desk)
        defer { controller.close() }
        let model = try #require(controller.model)
        model.select(
            try #require(model.cards.firstIndex { $0.kind == .bundled })
        )
        model.handle(.wearWithWallpaper, repeated: false)
        await controller.ownWallpaper?.value
        #expect(model.phase == .browsing)
        // Another suite may have picked the language the failure was
        // worded in, so any language's sentence will do.
        let worded = try #require(model.drawingFailure)
        let manager = LocalizationManager.shared
        defer { manager.select(nil) }
        #expect(
            (manager.available + ["en"]).contains {
                manager.select($0)
                return LookFailures.drawing == worded
            }
        )
        #expect(desk.core.tiler.settings.lookWallpaper == nil)
    }

    /// The patience a test ends by hand.
    @MainActor private final class Hold {
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func wait() async {
            await withCheckedContinuation { waiting.append($0) }
        }

        func release() {
            waiting.forEach { $0.resume() }
            waiting = []
        }
    }

    /// A controller whose panel orders in, its later steps held.
    private func open(_ desk: Desk) throws -> LookPickerController {
        let controller = LookPickerController(core: desk.core)
        controller.after = { _, _ in }
        controller.reduceMotion = { true }
        controller.handBack.nextTurn = { $0() }
        controller.handBack.orderFrontKey = { $0.orderFrontRegardless() }
        controller.show()
        let model = try #require(controller.model)
        model.select(
            try #require(model.cards.firstIndex { $0.kind == .bundled })
        )
        return controller
    }
}
