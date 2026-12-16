import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A picture on a shipped look saves a copy (#3925): under the next
/// free name, together with its picture or not at all, and worn only
/// where the shipped look itself is.
@Suite("Look copy with a wallpaper")
@MainActor
struct LookCopyTests {
    typealias Fixture = LookDrawingFixture

    @Test("each picture is a copy of its own, the shipped look unchanged")
    func copiesAreNumbered() throws {
        let desk = Fixture(Fixture.wide)
        let shipped = desk.glass
        let first = try desk.core.copyLook(
            shipped,
            choosing: WallpaperLibraryTests.png(8)
        )
        let second = try desk.core.copyLook(
            shipped,
            choosing: WallpaperLibraryTests.png(9)
        )
        #expect([first.name, second.name] == ["Glass 2", "Glass 3"])
        #expect(desk.core.userLooks == [first, second])
        #expect(first.wallpaper != second.wallpaper)
        #expect(desk.glass == shipped)
        #expect(first.style == shipped.style)
        #expect(first.colors == shipped.colors)
    }

    @Test("the copy is worn where the shipped look is worn")
    func wornWhereShippedIs() throws {
        let desk = Fixture(Fixture.wide)
        let copy = try desk.core.copyLook(
            desk.glass,
            choosing: WallpaperLibraryTests.png()
        )
        #expect(desk.live == copy.wallpaper)
        #expect(desk.sets == [DisplayID(1)])
        #expect(desk.core.wornLibraryLook?.name == "Glass 2")
    }

    @Test("a copy of a look not worn is only saved")
    func elsewhereOnlySaved() throws {
        let desk = Fixture(Fixture.wide)
        _ = try desk.core.copyLook(
            desk.bundled("Pill"),
            choosing: WallpaperLibraryTests.png()
        )
        #expect(desk.saved("Pill 2")?.wallpaper != nil)
        #expect(desk.live == nil)
        #expect(desk.sets.isEmpty)
    }

    /// Copies share the shipped look's paint, so the picture says
    /// which one is worn.
    @Test("with a copy worn, a picture on its twin changes no screen")
    func twinIsNotWorn() throws {
        let desk = Fixture(Fixture.wide)
        let worn = try desk.core.copyLook(
            desk.glass,
            choosing: WallpaperLibraryTests.png(8)
        )
        #expect(!desk.core.wears(desk.glass, in: desk.core.tiler.settings))
        _ = try desk.core.copyLook(
            desk.glass,
            choosing: WallpaperLibraryTests.png(9)
        )
        try desk.core.chooseLookWallpaper(
            WallpaperLibraryTests.png(10),
            for: "Glass 3"
        )
        #expect(desk.live == worn.wallpaper)
        #expect(desk.sets.count == 1)
    }

    @Test("a refused file saves no copy")
    func refusedLeavesNone() {
        let desk = Fixture(Fixture.wide)
        #expect(throws: WallpaperLibrary.Refusal.notAPicture) {
            try desk.core.copyLook(desk.glass, choosing: Data("no".utf8))
        }
        #expect(desk.core.userLooks.isEmpty)
        #expect(desk.live == nil)
    }

    @Test("a refused save leaves no picture behind")
    func refusedSaveCleansUp() throws {
        let desk = Fixture(Fixture.wide)
        try FileManager.default.createDirectory(
            at: desk.core.lookLibrary.url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        // A newer build's library, which no save may replace.
        try Data(#"{"format": 999, "looks": []}"#.utf8)
            .write(to: desk.core.lookLibrary.url)
        #expect(throws: (any Error).self) {
            try desk.core.copyLook(
                desk.glass,
                choosing: WallpaperLibraryTests.png()
            )
        }
        #expect(desk.core.wallpaperLibrary.names().isEmpty)
        #expect(desk.live == nil)
    }

    @Test("no readable screen saves no copy")
    func unreadableLeavesNone() async throws {
        let desk = Fixture(Fixture.wide)
        let (copy, outcomes) =
            try await desk.core.copyLookWithCurrentWallpaper(desk.glass)
        #expect(copy == nil)
        #expect(outcomes == [1: .notPictureFile])
        #expect(desk.core.userLooks.isEmpty)
    }

    @Test("Use Current Wallpaper stores the screens' pictures on a copy")
    func currentGoesOnACopy() async throws {
        let desk = Fixture(Fixture.wide)
        let file =
            testTemporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".png")
        try WallpaperLibraryTests.png().write(to: file)
        desk.shown[DisplayID(1)] = file
        let (copy, outcomes) =
            try await desk.core.copyLookWithCurrentWallpaper(desk.glass)
        #expect(outcomes == [1: .stored])
        #expect(copy?.name == "Glass 2")
        #expect(copy?.wallpaper?.names.count == 1)
        #expect(desk.saved("Glass 2") == copy)
    }

    @Test("the look's own wallpaper is drawn once per screen shape")
    func ownIsPerShape() async throws {
        let desk = Fixture(Fixture.wide, Fixture.tall, Fixture.wide)
        let pill = desk.bundled("Pill")
        let copy = try #require(
            try await desk.core.copyLookWithOwnWallpaper(pill)
        )
        #expect(desk.draws.map(\.size) == [Fixture.wide, Fixture.tall])
        #expect(desk.draws.allSatisfy { $0.look == "Pill" })
        // The look's own colours, not the ones Glass has on now.
        var colours = TilingSettings()
        pill.admitted.apply(to: &colours)
        #expect(desk.draws.first?.accent == colours.borderStyle.focusedColor)
        guard case .drawn("Pill", let map)? = copy.wallpaper else {
            Issue.record("no drawing: \(String(describing: copy.wallpaper))")
            return
        }
        #expect(Set(map.keys) == [1, 2, 3])
        #expect(map[1] == map[3] && map[1] != map[2])
    }

    @Test("a look the app cannot draw saves no copy")
    func undrawableLeavesNone() async throws {
        let desk = Fixture(Fixture.wide)
        desk.core.lookWallpaperSeams.draw = { _, _, _ in nil }
        let copy = try await desk.core.copyLookWithOwnWallpaper(desk.glass)
        #expect(copy == nil)
        #expect(desk.core.userLooks.isEmpty)
    }
}
