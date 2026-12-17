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

    @Test("look.list marks the copy alone, not its twin in paint")
    func listMarksTheCopyAlone() throws {
        let desk = Fixture(Fixture.wide)
        _ = try desk.core.copyLook(
            desk.glass,
            choosing: WallpaperLibraryTests.png()
        )
        let reply = desk.core.execute("look.list")
        guard case .object(let fields)? = reply.data,
            case .array(let rows)? = fields["looks"]
        else {
            Issue.record("no look list")
            return
        }
        let worn = rows.compactMap { row -> JSONValue? in
            guard case .object(let look) = row, look["worn"] != nil
            else { return nil }
            return look["name"]
        }
        #expect(worn == [.string("Glass 2")])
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

    /// A newer build's library may name the very picture, so a refused
    /// save trashes nothing.
    @Test("a library that cannot be read keeps every picture")
    func unreadableLibraryKeepsPictures() throws {
        let desk = Fixture(Fixture.wide)
        let held = try desk.core.wallpaperLibrary.add(
            WallpaperLibraryTests.png()
        )
        try Data(#"{"format": 999, "looks": []}"#.utf8)
            .write(to: desk.core.lookLibrary.url)
        #expect(throws: (any Error).self) {
            try desk.core.copyLook(
                desk.glass,
                choosing: WallpaperLibraryTests.png()
            )
        }
        #expect(desk.core.wallpaperLibrary.has(held))
        #expect(desk.live == nil)
    }

    @Test("a refused save leaves no picture behind")
    func refusedSaveCleansUp() throws {
        let desk = Fixture(Fixture.wide)
        var trashed: [String] = []
        desk.core.lookWallpaperSeams.trash = {
            trashed.append($0.lastPathComponent)
        }
        let kept = try desk.core.wallpaperLibrary.add(
            WallpaperLibraryTests.png(9)
        )
        let folder = desk.core.lookLibrary.url.deletingLastPathComponent()
        let manager = FileManager.default
        try manager.setAttributes(
            [.posixPermissions: 0o555],
            ofItemAtPath: folder.path
        )
        defer {
            try? manager.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: folder.path
            )
        }
        #expect(throws: (any Error).self) {
            try desk.core.copyLook(
                desk.glass,
                choosing: WallpaperLibraryTests.png(8)
            )
        }
        #expect(trashed.count == 1)
        #expect(!trashed.contains(kept))
        #expect(desk.live == nil)
    }

    /// The screen still shows a deleted look's picture from this
    /// Mac's copy, whose library file is gone.
    @Test("Use Current Wallpaper brings a trashed picture back")
    func currentRestoresATrashedPicture() async throws {
        let desk = Fixture(Fixture.wide)
        let first = try desk.core.copyLook(
            desk.glass,
            choosing: WallpaperLibraryTests.png()
        )
        let name = try #require(first.wallpaper?.names.first)
        try FileManager.default.removeItem(
            at: desk.core.wallpaperLibrary.url(of: name)
        )
        let (copy, _) = try await desk.core.copyLookWithCurrentWallpaper(
            desk.bundled("Pill")
        )
        #expect(copy?.wallpaper?.names == [name])
        #expect(desk.core.wallpaperLibrary.has(name))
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
        let desk = Fixture(Fixture.tall, Fixture.wide, Fixture.wide)
        let pill = desk.bundled("Pill")
        let copy = try #require(
            try await desk.core.lookWithOwnWallpaper(pill)?.look
        )
        #expect(desk.draws.map(\.size) == [Fixture.tall, Fixture.wide])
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
        #expect(map[2] == map[3] && map[1] != map[2])
    }

    @Test("a look the app cannot draw saves no copy")
    func undrawableLeavesNone() async throws {
        let desk = Fixture(Fixture.wide)
        desk.core.lookWallpaperSeams.draw = { _, _, _ in nil }
        let copy = try await desk.core.lookWithOwnWallpaper(desk.glass)?.look
        #expect(copy == nil)
        #expect(desk.core.userLooks.isEmpty)
    }
}
