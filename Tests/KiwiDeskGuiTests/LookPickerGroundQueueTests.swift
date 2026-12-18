import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Which smooth backdrops the look picker draws, and when (#3965): the
/// ones near the selection ahead of a step, one at a time, no others
/// kept and none under a wear.
@Suite("Look picker ground queue (#3965)")
@MainActor
struct LookPickerGroundQueueTests {
    private static var shipped: [ShelfLook] { LookPickerGroundTests.shipped }

    private final class Drawn { var names: [String] = [] }

    private func model(
        _ looks: [ShelfLook],
        worn: Int,
        library: WallpaperLibrary? = nil
    ) throws -> (LookPickerModel, Drawn) {
        let drawn = Drawn()
        let pixel = try #require(
            LookPickerGroundTests.halves(CGColorSpace.extendedSRGB)
        )
        let model = LookPickerModel(
            cards: looks.map { LookPickerEntry(look: $0, kind: .bundled) },
            worn: worn,
            settings: TilingSettings(),
            spaceLabels: [],
            pictures: LookPickerPictures(library: library, maxPixels: 8) {
                $0.name(forScreen: 1)
            },
            grounds: LookPickerGrounds(pause: {}) { entry, _, _ in
                drawn.names.append(entry.look.name)
                return pixel
            }
        )
        return (model, drawn)
    }

    private func ready(_ model: LookPickerModel) -> [String] {
        model.cards.filter {
            model.grounds.image(of: $0, over: model.settings) != nil
        }
        .map(\.look.name)
    }

    @Test("the selection and its neighbours are drawn, no others kept")
    func neighboursAreReady() async throws {
        let (model, drawn) = try model(Self.shipped, worn: 0)
        await model.grounds.work?.value
        #expect(drawn.names == ["Glass", "Kiwi 11", "Sakura"])
        #expect(ready(model) == ["Glass", "Kiwi 11", "Sakura"])
        model.handle(.step(1), repeated: false)
        await model.grounds.work?.value
        // Only the new neighbour is drawn; Sakura is let go.
        #expect(drawn.names == ["Glass", "Kiwi 11", "Sakura", "KiwiOS 09"])
        #expect(ready(model) == ["Glass", "Kiwi 11", "KiwiOS 09"])
        // A jump keeps the one it left, still under the wipe.
        model.select(4)
        #expect(ready(model) == ["Kiwi 11"])
        await model.grounds.work?.value
        #expect(ready(model) == ["Kiwi 11", "Tiler", "Pill", "Sakura"])
    }

    /// The Current card wears the live settings, so a change there
    /// repaints it; another setting leaves its picture as it is.
    @Test("a repaint draws the backdrop again, and nothing else does")
    func repaintDrawsAgain() async throws {
        let pixel = try #require(
            LookPickerGroundTests.halves(CGColorSpace.extendedSRGB)
        )
        var draws = 0
        let model = LookPickerModel(
            cards: [LookPickerEntry(look: Self.shipped[0], kind: .current)],
            worn: 0,
            settings: TilingSettings(),
            spaceLabels: [],
            grounds: LookPickerGrounds(pause: {}) { _, _, _ in
                draws += 1
                return pixel
            }
        )
        await model.grounds.work?.value
        #expect(draws == 1)
        model.settings.borderStyle.width += 1
        await model.grounds.work?.value
        #expect(draws == 1)
        model.settings.borderStyle.focusedColor = "#B030C0"
        #expect(ready(model).isEmpty)
        await model.grounds.work?.value
        #expect(draws == 2)
        #expect(ready(model) == ["Glass"])
    }

    /// A picture on its way over sync shows nothing yet, so its look
    /// still takes the drawn backdrop.
    @Test("only a look whose wallpaper is there takes no drawn backdrop")
    func wallpaperTakesNone() async throws {
        let core = makeTestCore()
        let file = try core.wallpaperLibrary.add(Self.png())
        let missing = String(repeating: "a", count: 64) + ".png"
        for (name, names) in [
            (file, ["Kiwi 11", "Sakura"]),
            (missing, ["Glass", "Kiwi 11", "Sakura"]),
        ] {
            var looks = Self.shipped
            looks[0].wallpaper = .all(name)
            let (model, drawn) = try model(
                looks,
                worn: 0,
                library: core.wallpaperLibrary
            )
            await model.grounds.work?.value
            #expect(drawn.names == names)
        }
    }

    private static func png() throws -> Data {
        let image = try #require(
            LookPickerGroundTests.halves(CGColorSpace.extendedSRGB)
        )
        let eight = try #require(LookPickerGroundDrawing.dithered(image))
        return try #require(
            NSBitmapImageRep(cgImage: eight)
                .representation(using: .png, properties: [:])
        )
    }

    /// A draw that waits until it is let go, so a step can land on it.
    private final class Held {
        private(set) var names: [String] = []
        /// The most drawings seen at once.
        private(set) var most = 0
        private var now = 0
        private var opened = false
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func draw(_ name: String) async {
            names.append(name)
            now += 1
            most = max(most, now)
            if !opened {
                await withCheckedContinuation { waiting.append($0) }
            }
            now -= 1
        }

        /// Waits until drawing number `count` has begun.
        func begins(_ count: Int) async {
            let deadline = Date().addingTimeInterval(
                LookPickerGroundQueueTests.hangGuard
            )
            while names.count < count || waiting.isEmpty {
                guard Date() < deadline else {
                    Issue.record("only \(names) began")
                    return
                }
                await Task.yield()
            }
        }

        func release() {
            guard !waiting.isEmpty else { return }
            waiting.removeFirst().resume()
        }

        /// Lets every drawing through, later ones too, so one that
        /// should not have begun fails its test rather than hangs it.
        func open() {
            opened = true
            while !waiting.isEmpty { release() }
        }
    }

    /// Bounds a hang only; a passing run never waits for it.
    private nonisolated static let hangGuard: TimeInterval = 30

    /// A model whose drawings wait to be let go, after `pause`.
    private func held(
        pause: @escaping @MainActor () async -> Void = {}
    ) throws -> (LookPickerModel, Held) {
        let held = Held()
        let pixel = try #require(
            LookPickerGroundTests.halves(CGColorSpace.extendedSRGB)
        )
        let model = LookPickerModel(
            cards: Self.shipped.map {
                LookPickerEntry(look: $0, kind: .bundled)
            },
            worn: 0,
            settings: TilingSettings(),
            spaceLabels: [],
            grounds: LookPickerGrounds(pause: pause) { entry, _, _ in
                await held.draw(entry.look.name)
                return pixel
            }
        )
        return (model, held)
    }

    @Test("a step keeps the drawing in flight and starts no second one")
    func stepKeepsTheDrawing() async throws {
        let (model, held) = try held()
        await held.begins(1)
        held.release()
        // Kiwi 11 is being drawn as the step lands on it.
        await held.begins(2)
        model.handle(.step(1), repeated: false)
        held.release()
        await held.begins(3)
        #expect(ready(model) == ["Glass", "Kiwi 11"])
        held.open()
        await model.grounds.work?.value
        #expect(held.names == ["Glass", "Kiwi 11", "KiwiOS 09"])
        #expect(held.most == 1)
        #expect(ready(model) == ["Glass", "Kiwi 11", "KiwiOS 09"])
    }

    @Test("a drawing a jump left behind is dropped, the next ones drawn")
    func jumpDropsTheDrawing() async throws {
        let (model, held) = try held()
        await held.begins(1)
        held.release()
        await held.begins(2)
        model.select(3)
        held.open()
        await model.grounds.work?.value
        #expect(
            held.names == ["Glass", "Kiwi 11", "Tiler", "Pill", "KiwiOS 09"]
        )
        #expect(held.most == 1)
        #expect(ready(model) == ["Glass", "KiwiOS 09", "Tiler", "Pill"])
    }

    @Test("a wear stops the drawings")
    func wearStops() async throws {
        let (model, held) = try held()
        model.select(1)
        await held.begins(1)
        model.handle(.wear, repeated: false)
        #expect(model.phase == .wearing)
        held.open()
        await model.grounds.work?.value
        #expect(held.names == ["Kiwi 11"])
        #expect(ready(model).isEmpty)
    }

    @Test("no backdrop is drawn until the steps have paused")
    func stepsHoldTheDrawings() async throws {
        let pauses = Held()
        let (model, draws) = try held { await pauses.draw("pause") }
        await pauses.begins(1)
        model.handle(.step(1), repeated: false)
        pauses.release()
        // The step came during the pause, so it waits once more.
        await pauses.begins(2)
        #expect(draws.names.isEmpty)
        pauses.release()
        await draws.begins(1)
        // A step during a drawing holds the next one back as well.
        model.handle(.step(1), repeated: false)
        draws.release()
        await pauses.begins(3)
        #expect(draws.names == ["Kiwi 11"])
        pauses.open()
        draws.open()
        await model.grounds.work?.value
        #expect(pauses.names.count == 3)
        #expect(draws.names == ["Kiwi 11", "KiwiOS 09", "Tiler"])
    }

    @Test("two cards of one paint are drawn once")
    func samePaintDrawsOnce() async throws {
        var copy = Self.shipped[0]
        copy.name = "Glass 2"
        var other = copy
        other.name = "Glass 3"
        let pixel = try #require(
            LookPickerGroundTests.halves(CGColorSpace.extendedSRGB)
        )
        var draws = 0
        let model = LookPickerModel(
            cards: [copy, other].map {
                LookPickerEntry(look: $0, kind: .saved)
            },
            worn: 0,
            settings: TilingSettings(),
            spaceLabels: [],
            grounds: LookPickerGrounds(pause: {}) { _, _, _ in
                draws += 1
                return pixel
            }
        )
        await model.grounds.work?.value
        #expect(draws == 1)
        #expect(ready(model) == ["Glass 2", "Glass 3"])
    }

    @Test("a quick-saved card takes its drawn backdrop")
    func quickSaveDraws() async throws {
        let core = makeTestCore()
        let file = try core.wallpaperLibrary.add(Self.png())
        var settings = TilingSettings()
        settings.lookWallpaper = .all(file)
        let pixel = try #require(
            LookPickerGroundTests.halves(CGColorSpace.extendedSRGB)
        )
        var draws = 0
        let model = LookPickerModel(
            cards: [LookPickerEntry(look: Self.shipped[0], kind: .current)],
            worn: 0,
            settings: settings,
            spaceLabels: [],
            pictures: LookPickerPictures(
                library: core.wallpaperLibrary,
                maxPixels: 8
            ) { $0.name(forScreen: 1) },
            grounds: LookPickerGrounds(pause: {}) { _, _, _ in
                draws += 1
                return pixel
            }
        )
        await model.grounds.work?.value
        #expect(draws == 0)
        model.onQuickSave = { Self.shipped[0] }
        model.handle(.save, repeated: false)
        await model.grounds.work?.value
        #expect(draws == 1)
    }
}
