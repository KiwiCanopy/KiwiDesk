import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `look.set_wallpaper` (#4368): each source goes through the door a
/// look's wallpaper menu takes, and the reply waits for the picture.
@Suite("look.set_wallpaper (#4368)")
@MainActor
struct LookWallpaperCommandTests {
    typealias Fixture = LookDrawingFixture

    /// The reply a caller on the socket gets, late or at once.
    private func answer(
        _ core: KiwiCore,
        _ args: String...
    ) async -> CommandResponse {
        await answer(core, args)
    }

    private func answer(
        _ core: KiwiCore,
        _ args: [String]
    ) async -> CommandResponse {
        let request = CommandRequest(
            command: KiwiCore.setLookWallpaperCommand,
            args: args.map { .string($0) }
        )
        switch core.socketAnswer(request) {
        case .later(let work): return await work.value
        case .now(let response): return response
        case .nowThen(let response, _): return response
        }
    }

    private func picture(_ size: Int = 8) throws -> URL {
        let url =
            testTemporaryDirectory
            .appendingPathComponent("wall-\(UUID().uuidString).png")
        try WallpaperLibraryTests.png(size).write(to: url)
        return url
    }

    @Test("a file goes onto a saved look, and off it again")
    func fileOnSaved() async throws {
        let desk = Fixture(Fixture.wide)
        _ = try desk.core.saveLook(named: "Mine", from: TilingSettings())
        let url = try picture()
        let bytes = try Data(contentsOf: url).count
        let reply = await answer(desk.core, "Mine", "file", url.path)
        #expect(
            reply.data
                == .object([
                    "look": .string("Mine"), "copied": .bool(false),
                    "bytes": .number(Double(bytes)),
                ])
        )
        #expect(desk.saved("Mine")?.wallpaper != nil)
        let off = await answer(desk.core, "Mine", "none")
        #expect(off.data?.objectValue?["copied"] == .bool(false))
        #expect(desk.saved("Mine")?.wallpaper == nil)
    }

    @Test("a bundled look gets a copy, worn where the look is worn")
    func fileOnBundled() async throws {
        let desk = Fixture(Fixture.wide)
        let shipped = desk.glass
        let reply = await answer(
            desk.core,
            "Glass",
            "file",
            try picture().path
        )
        #expect(reply.data?.objectValue?["look"] == .string("Glass 2"))
        #expect(reply.data?.objectValue?["copied"] == .bool(true))
        #expect(desk.glass == shipped)
        #expect(desk.live == desk.saved("Glass 2")?.wallpaper)
        #expect(desk.live != nil)
    }

    /// Glass worn on a profile that follows the shared look.
    private func following() throws -> Fixture {
        let desk = Fixture(Fixture.wide)
        let core = desk.core
        try core.guiConfigStore.save(GuiConfig())
        _ = core.execute("save_profile", args: [.string("Work")])
        core.prepareSharedLook()
        _ = core.execute("load_profile", args: [.string("Work")])
        let work = try core.profiles.read(name: "Work")
        try #require(core.followsSharedLook(work))
        return desk
    }

    /// A look put on live only has no file to store its picture in.
    @Test("a worn look's picture says whether the profile stored it")
    func unkeptIsSaid() async throws {
        let desk = try following()
        let path = try picture().path
        let stored = await answer(desk.core, "Glass", "file", path)
        #expect(stored.data?.objectValue?["kept"] == .bool(true))
        let pill = desk.bundled("Pill")
        pill.pick(into: &desk.core.tiler.settings)
        let other = try picture(9).path
        let live = await answer(desk.core, "Pill", "file", other)
        #expect(live.data?.objectValue?["copied"] == .bool(true))
        #expect(live.data?.objectValue?["kept"] == .bool(false))
        let unworn = await answer(desk.core, "Glass", "file", path)
        #expect(unworn.isSuccess)
        #expect(unworn.data?.objectValue?["kept"] == nil)
    }

    /// The shared look is written, and must not be painted back over
    /// live changes the files do not hold.
    @Test("a live change not kept yet survives a new picture")
    func unkeptChangeSurvives() async throws {
        let desk = try following()
        let core = desk.core
        core.tiler.settings.animations.onWindowSwap.toggle()
        var before = core.tiler.settings
        let reply = await answer(core, "Glass", "file", try picture().path)
        #expect(reply.isSuccess)
        before.lookWallpaper = desk.live
        #expect(desk.live != nil)
        #expect(core.sharedLook?.wallpaper == desk.live)
        #expect(core.tiler.settings == before)
    }

    @Test("only a picture past 32 MB is large")
    func largePictures() {
        #expect(!WallpaperLibrary.isLarge(WallpaperLibrary.largeBytes))
        #expect(WallpaperLibrary.isLarge(WallpaperLibrary.largeBytes + 1))
    }

    @Test("a bundled look's own background is drawn onto the copy")
    func ownOnBundled() async throws {
        let desk = Fixture(Fixture.wide)
        await desk.report()
        let reply = await answer(desk.core, "Pill", "own")
        #expect(reply.data?.objectValue?["look"] == .string("Pill 2"))
        guard case .drawn("Pill", _)? = desk.saved("Pill 2")?.wallpaper
        else {
            Issue.record("no drawing on the copy")
            return
        }
    }

    @Test("the current pictures are stored, each screen answered")
    func current() async throws {
        let desk = Fixture(Fixture.wide, Fixture.tall)
        _ = try desk.core.saveLook(named: "Mine", from: TilingSettings())
        desk.shown[DisplayID(1)] = try picture()
        let reply = await answer(desk.core, "Mine", "current")
        #expect(
            reply.data?.objectValue?["wallpaper_screens"]
                == .object([
                    "1": .string("stored"),
                    "2": .string("not_picture_file"),
                ])
        )
        #expect(desk.saved("Mine")?.wallpaper != nil)
    }

    @Test("no readable screen fails and changes no look")
    func currentWithNone() async throws {
        let desk = Fixture(Fixture.wide)
        let reply = await answer(desk.core, "Glass", "current")
        #expect(
            reply.error == "screen 1: the wallpaper is no picture file"
        )
        #expect(desk.core.userLooks.isEmpty)
    }

    @Test("what cannot be set is refused, and nothing is saved")
    func refusals() async throws {
        let desk = Fixture(Fixture.wide)
        _ = try desk.core.saveLook(named: "Mine", from: TilingSettings())
        let text =
            testTemporaryDirectory
            .appendingPathComponent("no-\(UUID().uuidString).png")
        try Data("no".utf8).write(to: text)
        let cases: [([String], String)] = [
            (["Gone", "none"], "unknown look: Gone"),
            (["Mine", "sky"], "expected file|current|own|none"),
            (["Mine", "file"], "expected a file path"),
            (["Mine", "none", "/a.png"], "none takes no path"),
            (
                ["Mine", "file", "a.png"],
                "expected an absolute path: a.png"
            ),
            (
                ["Mine", "own"],
                "only a bundled look has a wallpaper of its own"
            ),
            (["Glass", "none"], "a bundled look carries no wallpaper"),
            (
                ["Mine", "file", text.path],
                "the wallpaper is no picture file"
            ),
            (
                ["Mine", "file", text.path + ".gone"],
                "no file is at that path"
            ),
        ]
        for (args, words) in cases {
            let reply = await answer(desk.core, args)
            #expect(reply.error == words, "\(args)")
        }
        #expect(desk.core.userLooks.map(\.name) == ["Mine"])
        #expect(desk.saved("Mine")?.wallpaper == nil)
    }
}
