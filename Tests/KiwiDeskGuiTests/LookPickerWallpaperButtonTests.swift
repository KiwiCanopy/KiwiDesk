import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "Wear with Wallpaper" on a shipped look's card (#3977): ⌥↩ saves or
/// finds the copy that carries the look's own drawing and wears it,
/// while ↩ leaves the wallpaper alone; one card stands for both.
@Suite("Look picker's wallpaper button (#3977)", .serialized)
@MainActor
struct LookPickerWallpaperButtonTests {
    /// A core with one screen, whose drawings are counted, and the
    /// picker's controller over it.
    @MainActor private final class Desk {
        let core = makeTestCore()
        var draws = 0
        var fails = false

        init() {
            core.state.workspaces.upsertDisplay(
                Display(
                    id: DisplayID(1),
                    name: "S",
                    frame: CGRect(x: 0, y: 0, width: 160, height: 100)
                )
            )
            let seams = core.lookWallpaperSeams
            seams.desk = WallpaperDesk(
                current: { _ in nil },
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

        func copy(of name: String) async throws -> ShelfLook {
            let look = try #require(
                core.bundledLooks.first { $0.name == name }
            )
            return try #require(
                try await core.lookWithOwnWallpaper(look)?.look
            )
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

    @Test("an unchanged copy shares its shipped look's card")
    func oneCardForBoth() async throws {
        let desk = Desk()
        let shipped = desk.core.bundledLooks.map(\.name)
        let copy = try await desk.copy(of: "Pill")
        var (cards, worn) = LookPickerController(core: desk.core).cards()
        #expect(
            cards.filter { $0.kind != .current }.map(\.look.name) == shipped
        )
        // While the copy is on, the picker opens on the shared card.
        copy.pick(into: &desk.core.tiler.settings)
        (cards, worn) = LookPickerController(core: desk.core).cards()
        let open = try #require(worn)
        #expect(
            cards[open].kind == .bundled && cards[open].look.name == "Pill"
        )
        #expect(cards[open].ownWallpaper == .worn(copy))
        // Renamed, it is the user's own look again.
        _ = try desk.core.renameLook(from: copy.name, to: "Evening")
        (cards, worn) = LookPickerController(core: desk.core).cards()
        #expect(cards.first?.look.name == "Evening" && worn == 0)
        #expect(cards.first?.ownWallpaper == nil)
        let pill = try #require(cards.first { $0.look.name == "Pill" })
        guard case .wears(let found)? = pill.ownWallpaper else {
            Issue.record("\(String(describing: pill.ownWallpaper))")
            return
        }
        #expect(found.name == "Evening")
    }

    /// ↩ there would take the copy off for the plain look and change
    /// nothing on screen, so it closes, as on any worn card.
    @Test("↩ on the shared card closes while the copy is worn")
    func returnClosesOnTheWornCopy() async throws {
        let desk = Desk()
        let copy = try await desk.copy(of: "Pill")
        // After the last await: another suite may select its own.
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        copy.pick(into: &desk.core.tiler.settings)
        let model = model(desk.core)
        var (worn, closed) = (0, 0)
        model.onWear = { _ in worn += 1 }
        model.onClose = { closed += 1 }
        model.handle(.wear, repeated: false)
        #expect((worn, closed) == (0, 1))
        let entry = try #require(model.selected)
        #expect(
            LookPickerText.subtitle(entry, worn: true).hasPrefix("Worn now")
        )
        let hint = LookPickerText.hint(entry, worn: true, naming: false)
        #expect(hint == "← → Browse · Esc Close")
        #expect(line(model) == "Worn as Pill 2")
        // Plain Pill is worn on this card too, its wallpaper is not.
        desk.core.bundledLooks.first { $0.name == "Pill" }?
            .pick(into: &desk.core.tiler.settings)
        let plain = self.model(desk.core)
        #expect(plain.selected?.look.name == "Pill")
        #expect(line(plain) == "Wears Pill 2")
    }

    private func line(_ model: LookPickerModel) -> String? {
        model.selected?.ownWallpaper.map {
            LookPickerText.ownWallpaper($0, drawing: false, failure: nil)
        }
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

    @Test("a press draws under its line; only Esc acts until it is done")
    func modelFlow() throws {
        let desk = Desk()
        desk.core.bundledLooks[0].pick(into: &desk.core.tiler.settings)
        let model = model(desk.core)
        var (asked, worn, closed, beeps) = (0, [String](), 0, 0)
        model.onWearWithWallpaper = { _ in asked += 1 }
        model.onWear = { worn.append($0.look.name) }
        model.onClose = { closed += 1 }
        model.onDeadKey = { beeps += 1 }
        // On the worn look too: it replaces the wallpaper alone.
        #expect(model.selection == model.wornIndex)
        model.handle(.wearWithWallpaper, repeated: false)
        model.handle(.wearWithWallpaper, repeated: false)
        model.handle(.step(1), repeated: false)
        model.handle(.wear, repeated: false)
        #expect(asked == 1 && model.phase == .drawing)
        #expect(model.selection == model.wornIndex && worn.isEmpty)
        model.handle(.escape, repeated: false)
        #expect(closed == 1)
        model.failDrawing("why")
        #expect(model.phase == .browsing && model.drawingFailure == "why")
        #expect(beeps == 1)
        model.handle(.step(1), repeated: false)
        #expect(model.drawingFailure == nil)
        model.handle(.wearWithWallpaper, repeated: false)
        var copy = desk.core.bundledLooks[1]
        copy.name = "Copy"
        model.wearCopy(copy)
        #expect(worn == ["Copy"] && model.phase == .wearing)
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

    /// The whole way: the picker's press saves Glass 2 and wears it, the
    /// next one draws and saves nothing.
    @Test("the picker saves one copy and wears it again")
    func savesOnceAndWears() async throws {
        let desk = Desk()
        desk.core.bundledLooks[0].pick(into: &desk.core.tiler.settings)
        for _ in 0..<2 {
            let controller = try open(desk)
            controller.model?.handle(.wearWithWallpaper, repeated: false)
            await controller.ownWallpaper?.value
            #expect(controller.model?.phase == .wearing)
            controller.close()
            #expect(desk.draws == 1)
            #expect(desk.core.userLooks.map(\.name) == ["Glass 2"])
            let live = desk.core.tiler.settings.lookWallpaper
            #expect(live == desk.core.userLooks.first?.wallpaper)
        }
    }

    @Test("closing while it draws saves nothing; a failure says so")
    func closeAndFailure() async throws {
        let desk = Desk()
        let closing = try open(desk)
        closing.model?.handle(.wearWithWallpaper, repeated: false)
        let running = closing.ownWallpaper
        closing.close()
        await running?.value
        #expect(desk.core.userLooks.isEmpty)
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
        #expect(desk.core.userLooks.isEmpty)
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
