import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The tour's Set Look's Wallpaper (#4115): the picked look's drawing
/// alone, live and in the profile, and what Revert does to it.
@Suite("The tour sets a look's wallpaper alone (#4115)")
@MainActor
struct TourWallpaperTests {
    /// Glass live in profile "Mine" on one wide screen.
    private func makeDesk() throws -> LookDrawingFixture {
        let desk = LookDrawingFixture(LookDrawingFixture.wide)
        _ = desk.core.execute("save_profile", args: [.string("Mine")])
        try #require(desk.core.profiles.currentName == "Mine")
        return desk
    }

    private func stored(_ core: KiwiCore) throws -> TilingSettings {
        try core.profiles.read(name: "Mine").settings
    }

    /// Presses the button for bundled look `name`, answering what the
    /// step hears back.
    @discardableResult
    private func press(
        _ name: String,
        on desk: LookDrawingFixture
    ) async throws -> Bool {
        let drawn = try #require(
            await desk.core.lookWithOwnWallpaper(desk.bundled(name))
        )
        return await withCheckedContinuation { done in
            desk.core.setTourWallpaper(drawn) { done.resume(returning: $0) }
        }
    }

    private func sunset(_ core: KiwiCore) throws -> ColorPalette {
        try #require(core.allPalettes.first { $0.name == "Sunset" })
    }

    @Test("the press keeps the palette, saves no look, writes both halves")
    func pictureAlone() async throws {
        let desk = try makeDesk()
        let core = desk.core
        core.paintShelf(look: nil, palette: try sunset(core))
        var before = core.tiler.settings

        #expect(try await press("Glass", on: desk))

        let picture = try #require(desk.live)
        before.lookWallpaper = picture
        #expect(core.tiler.settings == before)
        #expect(try stored(core) == before)
        #expect(core.userLooks.isEmpty)
        #expect(desk.sets == [DisplayID(1)])
        // Under other colours the picture is still the look's own.
        #expect(!core.wearsOwnWallpaper(desk.glass))
        #expect(desk.glass.carriesOwnDrawing(in: core.tiler.settings))
        let pill = desk.bundled("Pill")
        #expect(!pill.carriesOwnDrawing(in: core.tiler.settings))
    }

    @Test("a paint never sets a wallpaper")
    func paintSetsNone() throws {
        let desk = try makeDesk()
        desk.core.paintShelf(look: desk.bundled("Pill"), palette: nil)
        desk.core.paintShelf(look: nil, palette: try sunset(desk.core))
        #expect(desk.sets.isEmpty)
        #expect(desk.live == nil)
    }

    @Test("a look no longer worn takes no picture")
    func anotherLookTakesNone() async throws {
        let desk = try makeDesk()
        #expect(try await !press("Pill", on: desk))
        #expect(desk.live == nil)
        #expect(desk.sets.isEmpty)
    }

    /// The live profile's file may wear another look than the desk.
    @Test("a file wearing another look keeps its own picture")
    func fileOfAnotherLookIsKept() async throws {
        let desk = try makeDesk()
        desk.bundled("Pill").pick(into: &desk.core.tiler.settings)
        #expect(try await press("Pill", on: desk))
        #expect(desk.live != nil)
        #expect(try stored(desk.core).lookWallpaper == nil)
    }

    @Test("a refused set is reported")
    func refusedSetIsReported() async throws {
        let desk = try makeDesk()
        desk.core.lookWallpaperSeams.desk = WallpaperDesk(
            current: { _ in nil },
            set: { _, _ in false }
        )
        #expect(try await !press("Glass", on: desk))
    }

    @Test("with no picture before, Revert clears the field alone")
    func revertClears() async throws {
        let desk = try makeDesk()
        let core = desk.core
        let baseline = core.tourBaseline()
        #expect(!core.revertReturnsWallpaper(baseline))
        try await press("Glass", on: desk)
        #expect(!core.hasReplacedWallpaper(of: baseline))
        core.paintShelf(look: desk.bundled("Pill"), palette: nil)
        try await press("Pill", on: desk)
        desk.sets = []

        #expect(core.restoreShelf(baseline))

        #expect(desk.live == nil)
        #expect(try stored(core).lookWallpaper == nil)
        #expect(desk.glass.isApplied(to: core.tiler.settings))
        #expect(desk.sets.isEmpty, "the screen keeps its picture")
    }

    /// A desk whose look starts with its own drawing on screen, and the
    /// baseline of it.
    private func pictured() async throws -> (
        LookDrawingFixture, KiwiCore.TourBaseline, LookWallpaper
    ) {
        let desk = try makeDesk()
        var shade: CGFloat = 0
        desk.core.lookWallpaperSeams.draw = { _, _, canvas in
            shade += 0.2
            return Self.image(canvas.pixels, shade: shade)
        }
        try await press("Glass", on: desk)
        return (
            desk, desk.core.tourBaseline(), try #require(desk.live)
        )
    }

    @Test("a picture the look started with comes back with it")
    func revertReturnsThePicture() async throws {
        let (desk, baseline, own) = try await pictured()
        let core = desk.core
        #expect(core.revertReturnsWallpaper(nil))
        #expect(core.revertReturnsWallpaper(baseline))
        #expect(!core.hasReplacedWallpaper(of: baseline))
        core.paintShelf(look: desk.bundled("Pill"), palette: nil)
        try await press("Pill", on: desk)
        #expect(desk.live != own)
        #expect(core.hasReplacedWallpaper(of: baseline))

        #expect(core.restoreShelf(baseline))

        #expect(desk.live == own)
        #expect(try stored(core).lookWallpaper == own)
        #expect(core.wallpaperShown(own))
    }

    /// Reverting colours alone sends nothing: a wallpaper changed by
    /// hand since stays.
    @Test("a Revert of a palette sets no picture")
    func paletteRevertSetsNothing() async throws {
        let (desk, baseline, own) = try await pictured()
        desk.core.paintShelf(look: nil, palette: try sunset(desk.core))
        desk.shown = [:]
        let pending = Pending(desk)
        #expect(desk.core.restoreShelf(baseline))
        pending.poll()
        #expect(desk.live == own)
        #expect(pending.waiting.isEmpty)
    }

    /// The file stays named, since sync may still bring it; nothing is
    /// sent to a screen, and the step promises no return.
    @Test("a starting picture whose file is missing keeps its name")
    func missingPictureKeepsItsName() async throws {
        let (desk, baseline, own) = try await pictured()
        let core = desk.core
        core.paintShelf(look: desk.bundled("Pill"), palette: nil)
        try await press("Pill", on: desk)
        for name in own.names {
            try FileManager.default.removeItem(
                at: core.wallpaperLibrary.url(of: name)
            )
        }
        desk.sets = []
        #expect(!core.revertReturnsWallpaper(baseline))
        #expect(!core.hasReplacedWallpaper(of: baseline))
        #expect(core.restoreShelf(baseline))
        #expect(desk.live == own)
        #expect(desk.sets.isEmpty)
    }

    /// macOS reports the old picture until a set lands (#3478), so the
    /// restore's own set finds it "already shown".
    @Test("a Revert during a pending set ends on the old picture")
    func revertDuringAPendingSet() async throws {
        let (desk, baseline, own) = try await pictured()
        let core = desk.core
        let pending = Pending(desk)
        let drawn = try #require(
            await core.lookWithOwnWallpaper(desk.glass)
        )
        core.setTourWallpaper(drawn) { _ in }
        #expect(pending.waiting.count == 1)

        #expect(core.restoreShelf(baseline))
        #expect(desk.live == own)
        #expect(pending.waiting.count == 1, "the old one still reads")
        pending.land()
        #expect(!core.wallpaperShown(own), "the tour's picture landed")

        pending.poll()
        #expect(pending.waiting.count == 1, "the old one, sent again")
        pending.land()
        #expect(core.wallpaperShown(own))
    }

    /// The look picked in between leaves no picture in the settings to
    /// wait for; the one macOS is still working on counts.
    @Test("a look picked before the Revert does not hide the pending set")
    func pendingSetOutlivesAPick() async throws {
        let (desk, baseline, own) = try await pictured()
        let core = desk.core
        let pending = Pending(desk)
        let drawn = try #require(
            await core.lookWithOwnWallpaper(desk.glass)
        )
        core.setTourWallpaper(drawn) { _ in }
        core.paintShelf(look: desk.bundled("Pill"), palette: nil)
        #expect(desk.live == nil)

        #expect(core.restoreShelf(baseline))
        pending.land()
        #expect(!core.wallpaperShown(own), "the tour's picture landed")
        pending.poll()
        #expect(pending.waiting.count == 1, "the old one, sent again")
        pending.land()
        #expect(core.wallpaperShown(own))
    }

    /// The poll gives up at about the slowest set measured (#3478); a
    /// slower one macOS took is no failure.
    @Test("a set macOS took but shows late is not a failure")
    func slowSetIsNoFailure() async throws {
        let desk = try makeDesk()
        let drawn = try #require(
            await desk.core.lookWithOwnWallpaper(desk.glass)
        )
        let pending = Pending(desk)
        var heard: [Bool] = []
        desk.core.setTourWallpaper(drawn) { heard.append($0) }
        #expect(heard.isEmpty)
        pending.poll()
        #expect(heard == [true])
        #expect(pending.waiting.count == 1, "never landed")
    }

    /// A profile following the shared look lands the write there, which
    /// must not paint the stored colours over the live ones.
    @Test("colours not kept yet survive the press on a shared look")
    func unkeptColoursSurvive() async throws {
        let desk = LookDrawingFixture(LookDrawingFixture.wide)
        let core = desk.core
        try core.guiConfigStore.save(GuiConfig())
        _ = core.execute("save_profile", args: [.string("Mine")])
        core.prepareSharedLook()
        _ = core.execute("load_profile", args: [.string("Mine")])
        let mine = try core.profiles.read(name: "Mine")
        try #require(core.followsSharedLook(mine))
        try sunset(core).apply(to: &core.tiler.settings)
        var before = core.tiler.settings

        #expect(try await press("Glass", on: desk))

        before.lookWallpaper = desk.live
        #expect(desk.live != nil)
        #expect(core.tiler.settings == before)
        #expect(try stored(core).lookWallpaper == desk.live)
        #expect(core.sharedLook?.wallpaper == desk.live)
    }

    /// The late set is the Revert's alone: a look picked meanwhile
    /// keeps what it did to the wallpaper.
    @Test("a look picked after the Revert drops its late set")
    func laterPickDropsTheLateSet() async throws {
        let (desk, baseline, _) = try await pictured()
        let core = desk.core
        let pending = Pending(desk)
        let drawn = try #require(
            await core.lookWithOwnWallpaper(desk.glass)
        )
        core.setTourWallpaper(drawn) { _ in }
        #expect(core.restoreShelf(baseline))
        core.paintShelf(look: desk.bundled("Pill"), palette: nil)
        pending.land()
        pending.poll()
        #expect(pending.waiting.isEmpty)
    }

    /// Sets that macOS takes but does not show until `land()`, with the
    /// read-back poll run by hand.
    @MainActor
    private final class Pending {
        private(set) var waiting: [(DisplayID, URL)] = []
        private var steps: [@MainActor () -> Void] = []
        private let desk: LookDrawingFixture

        init(_ desk: LookDrawingFixture) {
            self.desk = desk
            desk.core.lookWallpaperSeams.desk = WallpaperDesk(
                current: { desk.shown[$0] },
                set: { [unowned self] url, display in
                    waiting.append((display, url))
                    return true
                }
            )
            desk.core.lookWallpaperSeams.later = { [unowned self] in
                steps.append($0)
            }
        }

        /// Runs the poll to its end.
        func poll() {
            while !steps.isEmpty { steps.removeFirst()() }
        }

        func land() {
            for (display, url) in waiting { desk.shown[display] = url }
            waiting = []
        }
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
