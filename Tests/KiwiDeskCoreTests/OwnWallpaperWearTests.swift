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
        // Pill styling under another look's drawing is not its own.
        let glassDrawing = try #require(
            await desk.core.lookWithOwnWallpaper(desk.glass)
        ).wallpaper
        desk.core.tiler.settings.lookWallpaper = glassDrawing
        #expect(desk.core.wears(pill, in: desk.core.tiler.settings))
        #expect(!desk.core.wearsOwnWallpaper(pill))
        desk.core.tiler.settings.lookWallpaper = drawing
        // Plain Pill by ↩ leaves the picture on screen, but it is no
        // longer Pill's own as recorded.
        desk.glass.pick(into: &desk.core.tiler.settings)
        #expect(!desk.core.wearsOwnWallpaper(pill))
    }

    /// Pill worn with its drawing on two screens, the sets long landed.
    private func landed() async throws -> (LookDrawingFixture, ShelfLook) {
        let desk = LookDrawingFixture(
            LookDrawingFixture.wide,
            LookDrawingFixture.wide
        )
        let pill = desk.bundled("Pill")
        _ = try await wear(pill, on: desk)
        let later = desk.core.wallClock().addingTimeInterval(60)
        desk.core.wallClock = { later }
        return (desk, pill)
    }

    @Test("a wallpaper changed by hand on one screen is seen (#4125)")
    func handChangeIsSeen() async throws {
        let (desk, pill) = try await landed()
        #expect(desk.core.showsOwnWallpaper(pill))
        #expect(!desk.core.showsOwnWallpaper(desk.glass))
        desk.shown[DisplayID(2)] = URL(fileURLWithPath: "/tmp/mine.heic")
        #expect(!desk.core.showsOwnWallpaper(pill))
        #expect(desk.core.wearsOwnWallpaper(pill), "still the record")
        // What macOS names no file for was not set by KiwiDesk.
        desk.shown[DisplayID(2)] = nil
        #expect(!desk.core.showsOwnWallpaper(pill))
    }

    @Test("a full-screen screen is skipped, and alone claims nothing")
    func fullScreenIsSkipped() async throws {
        let (desk, pill) = try await landed()
        desk.shown[DisplayID(2)] = nil
        desk.core.desktopMemory.userSpaceVerdict = { $0 == DisplayID(1) }
        #expect(desk.core.showsOwnWallpaper(pill))
        desk.core.desktopMemory.userSpaceVerdict = { _ in false }
        #expect(!desk.core.showsOwnWallpaper(pill))
    }

    /// macOS names the old picture until a set lands (#3478).
    @Test("a set still landing counts, until its time is up")
    func landingCounts() async throws {
        let desk = desk()
        let now = desk.core.wallClock()
        desk.core.wallClock = { now }
        let pill = desk.bundled("Pill")
        _ = try await wear(pill, on: desk)
        desk.shown = [:]
        #expect(desk.core.showsOwnWallpaper(pill))
        desk.core.wallClock = { now.addingTimeInterval(60) }
        #expect(!desk.core.showsOwnWallpaper(pill))
    }

    /// The sweep spares a drawing no home names while a screen shows
    /// it, though the press was long ago (#3977): a plain wear after
    /// ⌥↩ leaves the picture on the desk.
    @Test("the sweep keeps a drawing a screen shows")
    func sweepKeepsWhatShows() async throws {
        let desk = desk()
        let drawing = try await wear(desk.bundled("Pill"), on: desk)
        desk.core.wearPickedLook(desk.glass) {}
        #expect(desk.live == nil)
        Self.age(desk.core)
        desk.core.sweepWallpapers()
        let kept = Set(desk.core.wallpaperLibrary.names())
        #expect(drawing.names.isSubset(of: kept))
        // Control: once no screen shows it, the aged drawing goes.
        desk.shown = [:]
        desk.core.sweepWallpapers()
        let left = Set(desk.core.wallpaperLibrary.names())
        #expect(left.isDisjoint(with: drawing.names))
    }

    /// The same look drawn again keeps its file name, so the press
    /// restarts the sweep's grace rather than keeping the first draw's.
    @Test("a press restarts the drawing's grace")
    func pressRefreshesTheDate() async throws {
        let desk = LookDrawingFixture(LookDrawingFixture.wide)
        let pill = desk.bundled("Pill")
        let first = try await wear(pill, on: desk)
        Self.age(desk.core)
        let again = try await wear(pill, on: desk)
        #expect(again == first)
        desk.shown = [:]
        desk.core.wearPickedLook(desk.glass) {}
        desk.core.sweepWallpapers()
        #expect(
            first.names.isSubset(of: Set(desk.core.wallpaperLibrary.names()))
        )
    }

    /// A Settings copy carrying the same drawing holds the picture, so
    /// it is the look worn (#3925), and the shipped card's line says
    /// the press would replace it.
    @Test("a saved copy of the same drawing is the look worn")
    func copyHoldsTheSameDrawing() async throws {
        let desk = LookDrawingFixture(LookDrawingFixture.wide)
        let pill = desk.bundled("Pill")
        let copy = try #require(
            try await desk.core.copyLookWithOwnWallpaper(pill)
        )
        let drawing = try await wear(pill, on: desk)
        #expect(drawing == copy.wallpaper)
        #expect(desk.core.wornLibraryLook?.name == copy.name)
        #expect(!desk.core.wearsOwnWallpaper(pill))
    }

    @Test("a drawing a saved look names is kept")
    func savedDrawingIsKept() async throws {
        let desk = desk()
        let copy = try #require(
            try await desk.core.copyLookWithOwnWallpaper(desk.glass)
        )
        let named = try #require(copy.wallpaper)
        _ = try await wear(desk.bundled("Pill"), on: desk)
        desk.shown = [:]
        Self.age(desk.core)
        desk.core.sweepWallpapers()
        #expect(
            named.names.isSubset(of: Set(desk.core.wallpaperLibrary.names()))
        )
    }

    @Test("a cancelled press wears nothing")
    func cancelledWearsNothing() async throws {
        let desk = desk()
        let pill = desk.bundled("Pill")
        let task = Task { await desk.core.lookWithOwnWallpaper(pill) }
        task.cancel()
        #expect(await task.value == nil)
        #expect(desk.live == nil)
    }

    /// Moves `core`'s clock past the sweep's grace: a file's arrival
    /// is its latest change, so dating the file back is undone by
    /// the attribute change it makes.
    private static func age(_ core: KiwiCore) {
        let later = core.wallClock().addingTimeInterval(30 * 24 * 3600)
        core.wallClock = { later }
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
