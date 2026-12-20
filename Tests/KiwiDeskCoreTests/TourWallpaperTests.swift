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
    func makeDesk() throws -> LookDrawingFixture {
        let desk = LookDrawingFixture(LookDrawingFixture.wide)
        _ = desk.core.execute("save_profile", args: [.string("Mine")])
        try #require(desk.core.profiles.currentName == "Mine")
        return desk
    }

    func stored(_ core: KiwiCore) throws -> TilingSettings {
        try core.profiles.read(name: "Mine").settings
    }

    /// Presses the button for bundled look `name`, answering what the
    /// step hears back.
    @discardableResult
    func press(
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

    func sunset(_ core: KiwiCore) throws -> ColorPalette {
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
        // Glass worn with Pill's drawing has none of its own.
        before.lookWallpaper = .drawn(look: "Pill", [1: "x.png"])
        #expect(!desk.glass.carriesOwnDrawing(in: before))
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

    /// Nothing was set, so the line may not read "on".
    @Test("a press with every screen in full screen is no success")
    func fullScreenAloneSetsNothing() async throws {
        let desk = try makeDesk()
        desk.core.desktopMemory.userSpaceVerdict = { _ in false }
        #expect(try await !press("Glass", on: desk))
        #expect(desk.sets.isEmpty)
        // One skipped beside one that took it is a success.
        let second = desk.connect(LookDrawingFixture.wide)
        desk.core.desktopMemory.userSpaceVerdict = { $0 == second }
        #expect(try await press("Glass", on: desk))
        #expect(desk.sets == [second])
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
}
