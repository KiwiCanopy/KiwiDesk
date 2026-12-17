import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The look picker's "Wear with Wallpaper" (#3977 ▸ Ruling 2026-12-18):
/// a shipped look worn with a fresh drawing of itself, saved on no look.
@Suite("Wearing a shipped look with its own wallpaper (#3977)")
@MainActor
struct OwnWallpaperWearTests {
    /// The fixture, each drawing a different picture, so each press
    /// keeps files of its own.
    private func desk() -> LookDrawingFixture {
        let desk = LookDrawingFixture(LookDrawingFixture.wide)
        var shade: CGFloat = 0
        desk.core.lookWallpaperSeams.draw = { _, _, canvas in
            shade += 0.1
            return Self.image(canvas.pixels, shade: shade)
        }
        return desk
    }

    private func wear(
        _ look: ShelfLook,
        on desk: LookDrawingFixture
    ) async throws -> LookWallpaper {
        let drawn = try #require(
            await desk.core.lookWithOwnWallpaper(look)
        )
        desk.core.wearPickedLook(drawn) {}
        return try #require(drawn.wallpaper)
    }

    @Test("a press wears the shipped look with its drawing, saving none")
    func wearsWithoutACopy() async throws {
        let desk = desk()
        let pill = desk.bundled("Pill")
        #expect(!desk.core.wearsOwnWallpaper(pill))
        let drawing = try await wear(pill, on: desk)
        guard case .drawn(let name, _) = drawing else {
            Issue.record("\(drawing)")
            return
        }
        #expect(name == "Pill")
        #expect(desk.live == drawing)
        #expect(desk.core.userLooks.isEmpty)
        #expect(desk.core.wornLibraryLook?.name == "Pill")
        #expect(desk.core.wearsOwnWallpaper(pill))
        #expect(!desk.core.wearsOwnWallpaper(desk.glass))
        // Plain Pill by ↩ leaves the picture on screen, but it is no
        // longer Pill's own as recorded.
        desk.glass.pick(into: &desk.core.tiler.settings)
        #expect(!desk.core.wearsOwnWallpaper(pill))
    }

    @Test("a second press replaces the first drawing's files")
    func replacesTheLastDrawing() async throws {
        let desk = desk()
        let library = desk.core.wallpaperLibrary
        let first = try await wear(desk.bundled("Pill"), on: desk)
        #expect(first.names.isSubset(of: Set(library.names())))
        let second = try await wear(desk.bundled("Pill"), on: desk)
        #expect(second.names.isDisjoint(with: first.names))
        let kept = Set(library.names())
        #expect(second.names.isSubset(of: kept))
        #expect(kept.isDisjoint(with: first.names))
    }

    @Test("a look with no picture keeps the drawing still on screen")
    func plainWearKeepsTheFile() async throws {
        let desk = desk()
        let drawing = try await wear(desk.bundled("Pill"), on: desk)
        desk.core.wearPickedLook(desk.glass) {}
        #expect(
            drawing.names.isSubset(of: Set(desk.core.wallpaperLibrary.names()))
        )
    }

    @Test("a drawing a saved look names is kept")
    func savedDrawingIsKept() async throws {
        let desk = desk()
        let copy = try #require(
            try await desk.core.copyLookWithOwnWallpaper(desk.glass)
        )
        let named = try #require(copy.wallpaper)
        _ = try await wear(desk.bundled("Pill"), on: desk)
        #expect(
            named.names.isSubset(of: Set(desk.core.wallpaperLibrary.names()))
        )
    }

    @Test("a cancelled press keeps no picture")
    func cancelledKeepsNothing() async throws {
        let desk = desk()
        let pill = desk.bundled("Pill")
        let task = Task { await desk.core.lookWithOwnWallpaper(pill) }
        task.cancel()
        #expect(await task.value == nil)
        #expect(desk.core.wallpaperLibrary.names().isEmpty)
    }

    private static func image(_ size: CGSize, shade: CGFloat) -> CGImage? {
        let context = CGContext(
            data: nil,
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        context?.setFillColor(red: shade, green: 0.2, blue: 0.4, alpha: 1)
        context?.fill(CGRect(origin: .zero, size: size))
        return context?.makeImage()
    }
}
