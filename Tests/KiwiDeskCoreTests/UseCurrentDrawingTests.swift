import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Use Current Wallpaper keeps a shipped look's drawing (#4048): an
/// own look takes the drawing every screen shows, not a snapshot,
/// and draws a screen of a new shape in the shipped look's colours.
@Suite("Use Current Wallpaper keeps a look's drawing (#4048)")
@MainActor
struct UseCurrentDrawingTests {
    typealias Fixture = LookDrawingFixture

    /// The own look's accent, unlike any shipped look's.
    private static let ownAccent = "#123456"

    /// A desk on a wide and a tall screen wearing Pill with its own
    /// drawing (Wear with Wallpaper), and an own look "Mine" holding
    /// no picture, painted otherwise.
    private func desk() async throws -> Fixture {
        let desk = Fixture(Fixture.wide, Fixture.tall)
        await desk.report()
        let pill = try #require(
            await desk.core.lookWithOwnWallpaper(desk.bundled("Pill"))
        )
        desk.core.wearPickedLook(pill) {}
        var paint = TilingSettings()
        paint.borderStyle.focusedColor = Self.ownAccent
        _ = try desk.core.saveLook(named: "Mine", from: paint)
        desk.sets = []
        desk.draws = []
        return desk
    }

    /// The library names the screens show.
    private func shown(_ desk: Fixture) -> Set<String> {
        Set(desk.shown.values.map(\.lastPathComponent))
    }

    /// Read back from the look file, so the stored `.drawn` is the
    /// encoder's own output, decoded.
    private func mine(_ desk: Fixture) throws -> LookWallpaper? {
        try desk.core.lookLibrary.libraryLooks().first {
            $0.name == "Mine"
        }?.wallpaper
    }

    @Test("every screen drawn stores the drawing, held only live")
    func allDrawnStoresTheDrawing() async throws {
        let desk = try await desk()
        let live = try #require(desk.live)
        #expect(desk.core.userLooks.map(\.name) == ["Mine"])
        let outcomes = await desk.core.useCurrentWallpaper(for: "Mine")
        #expect(outcomes == [1: .stored, 2: .stored])
        let held = try #require(try mine(desk))
        guard case .drawn(let look, _) = held else {
            Issue.record("expected the drawing, got \(held)")
            return
        }
        #expect(look == "Pill")
        #expect(held.names == live.names)
        #expect(shown(desk) == held.names)
    }

    @Test("a saved look's drawing is found when none is worn")
    func savedDrawingIsFound() async throws {
        let desk = try await desk()
        let copy = try #require(
            try await desk.core.copyLookWithOwnWallpaper(
                desk.bundled("Pill")
            )
        )
        desk.core.wearPickedLook(desk.glass) {}
        #expect(desk.live == nil)
        _ = await desk.core.useCurrentWallpaper(for: "Mine")
        let held = try #require(try mine(desk))
        #expect(held == copy.wallpaper)
    }

    @Test("a screen showing another picture keeps the snapshot")
    func mixedScreensArePerScreen() async throws {
        let desk = try await desk()
        let file =
            testTemporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".png")
        try WallpaperLibraryTests.png(9).write(to: file)
        desk.shown[DisplayID(2)] = file
        _ = await desk.core.useCurrentWallpaper(for: "Mine")
        let held = try #require(try mine(desk))
        guard case .perScreen(let map) = held else {
            Issue.record("expected a per-screen map, got \(held)")
            return
        }
        #expect(Set(map.keys) == [1, 2])
        #expect(map[1].map { desk.live?.names.contains($0) } == true)
        #expect(map[2].map { desk.live?.names.contains($0) } == false)
    }

    /// A screen with no picture file (an Aerial, a colour) is no
    /// screen showing the drawing either.
    @Test("a screen showing no picture file keeps the snapshot")
    func unreadScreenIsPerScreen() async throws {
        let desk = try await desk()
        desk.shown[DisplayID(2)] = nil
        let outcomes = await desk.core.useCurrentWallpaper(for: "Mine")
        #expect(outcomes == [1: .stored, 2: .notPictureFile])
        let held = try #require(try mine(desk))
        guard case .perScreen = held else {
            Issue.record("expected a per-screen map, got \(held)")
            return
        }
    }

    /// The whole path: Wear with Wallpaper, Use Current Wallpaper on
    /// an own look, wear that look, then a screen of a new shape.
    @Test("an own look redraws a new shape in the shipped colours")
    func newShapeTakesTheShippedColours() async throws {
        let desk = try await desk()
        var pillPaint = TilingSettings()
        desk.bundled("Pill").admitted.apply(to: &pillPaint)
        let pillAccent = pillPaint.borderStyle.focusedColor
        try #require(pillAccent != Self.ownAccent)
        _ = await desk.core.useCurrentWallpaper(for: "Mine")
        let mine = try #require(desk.saved("Mine"))
        desk.core.wearPickedLook(mine) {}
        #expect(
            desk.core.tiler.settings.borderStyle.focusedColor
                == Self.ownAccent
        )
        #expect(desk.live == mine.wallpaper)
        let square = desk.connect(CGSize(width: 120, height: 120))
        await desk.report()
        #expect(desk.draws.map(\.look) == ["Pill"])
        #expect(desk.draws.map(\.accent) == [pillAccent])
        let name = try #require(desk.shown[square]?.lastPathComponent)
        #expect(try self.mine(desk)?.names.contains(name) == true)
    }
}
